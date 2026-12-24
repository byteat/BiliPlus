import SwiftUI
import Foundation
import AVFoundation

/// 真实下载管理：
/// - 通过 playStream 解析 DASH 音视频分轨，按下载画质/音质设置选择轨道，下载后用 AVAssetExportSession 合流为可离线播放的 mp4；
/// - 按分 P（cid）独立建任务；
/// - 暂停时用 URLSessionDownloadTask 的 resumeData 真续传，进度不归零；
/// - 元数据持久化到 UserDefaults，重启后仍能看到已完成任务。
struct FinishedDownloadGroup: Identifiable {
    let id: String
    let title: String
    let tasks: [DownloadTask]
}

@MainActor
@Observable
final class DownloadManager {
    static let shared = DownloadManager()

    var tasks: [DownloadTask] = []

    private var jobs: [String: DownloadJob] = [:]
    private let storageKey = "biliplus.downloads.v1"
    /// 正在下载/暂停/失败的任务也要落盘，重开 App 后队列仍在
    private var persistThrottleTask: Task<Void, Never>?

    var activeDownloads: [DownloadTask] { tasks.filter { $0.state == .waiting || $0.state == .downloading || $0.state == .paused || $0.state == .failed } }
    var finishedTasks: [DownloadTask] { tasks.filter { $0.state == .finished } }

    /// 已完成按视频分组，同一视频的多个分 P 折成一行。
    /// 用带稳定 `id`（视频 id）的结构体而不是元组下标，删除/清除后 SwiftUI 重渲染不会按旧 index 越界。
    var groupedFinished: [FinishedDownloadGroup] {
        let grouped = Dictionary(grouping: finishedTasks) { $0.video.id }
        return grouped.map { key, value in
            FinishedDownloadGroup(id: key, title: value.first?.video.title ?? key, tasks: value)
        }.sorted { $0.title < $1.title }
    }

    private init() {
        loadPersisted()
    }

    // MARK: - 路径

    private var downloadsDirectory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return documents.appendingPathComponent("Downloads", isDirectory: true)
    }

    private func fileURL(for taskID: String) -> URL {
        let safeID = taskID.replacingOccurrences(of: "/", with: "_")
        return downloadsDirectory.appendingPathComponent("\(safeID).mp4")
    }

    private func danmakuFileURL(for taskID: String) -> URL {
        let safeID = taskID.replacingOccurrences(of: "/", with: "_")
        return downloadsDirectory.appendingPathComponent("\(safeID).danmaku.json")
    }

    /// 离线弹幕文件（按任务 id）
    func localDanmakuURL(for taskID: String) -> URL? {
        let url = danmakuFileURL(for: taskID)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// 离线弹幕文件（按视频与分 P，播放器优先查本地）
    func localDanmakuURL(for video: Video, cid: Int? = nil) -> URL? {
        guard let task = task(for: video, cid: cid), task.downloadDanmaku,
              let url = task.danmakuURL ?? localDanmakuURL(for: task.id),
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    /// 解码本地离线弹幕
    func danmakuItems(for video: Video, cid: Int? = nil) -> [DanmakuItem] {
        guard let url = localDanmakuURL(for: video, cid: cid),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([DanmakuItem].self, from: data)) ?? []
    }

    /// 把弹幕写入本地缓存（手动刷新或下载完成时调用）
    func saveDanmaku(_ items: [DanmakuItem], for taskID: String) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        let url = danmakuFileURL(for: taskID)
        try? data.write(to: url, options: .atomic)
        if let index = tasks.firstIndex(where: { $0.id == taskID }) {
            tasks[index].danmakuURL = url
            persist()
        }
    }

    /// 强制在线拉取并覆盖本地弹幕缓存，返回条数
    @discardableResult
    func refreshDanmaku(_ taskID: String) async -> Int {
        guard let task = tasks.first(where: { $0.id == taskID }) else { return 0 }
        let cid = task.pageCID ?? task.video.pages.first?.cid ?? task.video.cid
        let items = await BiliService.shared.danmaku(
            cid: cid,
            aid: task.video.aid,
            duration: task.video.duration
        )
        if !items.isEmpty { saveDanmaku(items, for: taskID) }
        return items.isEmpty ? (danmakuItems(for: task.video, cid: cid).count) : items.count
    }

    private func downloadDanmakuIfNeeded(for id: String) {
        guard let task = tasks.first(where: { $0.id == id }), task.downloadDanmaku else { return }
        let cid = task.pageCID ?? task.video.pages.first?.cid ?? task.video.cid
        Task { [weak self] in
            guard let self else { return }
            let items = await BiliService.shared.danmaku(
                cid: cid,
                aid: task.video.aid,
                duration: task.video.duration
            )
            await MainActor.run { self.saveDanmaku(items, for: id) }
        }
    }

    private func deleteDanmakuFile(for id: String) {
        if let url = tasks.first(where: { $0.id == id })?.danmakuURL {
            try? FileManager.default.removeItem(at: url)
        }
        try? FileManager.default.removeItem(at: danmakuFileURL(for: id))
    }

    /// 播放器优先使用本地文件；给定 cid 时优先匹配对应分 P。
    func localURL(for video: Video, cid: Int? = nil) -> URL? {
        if let cid, let task = tasks.first(where: { $0.video.id == video.id && $0.pageCID == cid && $0.state == .finished }),
           let url = task.localURL, FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        // 指定了分 P 但该分 P 没有下载时，不能拿同视频其它分 P 的本地文件顶替（会播错集）
        if let cid, cid > 0 { return nil }
        if let task = tasks.first(where: { $0.video.id == video.id && $0.state == .finished }),
           let url = task.localURL, FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        return nil
    }

    func isDownloaded(_ video: Video) -> Bool {
        tasks.contains { $0.video.id == video.id && $0.state == .finished }
    }

    func task(for video: Video, cid: Int? = nil) -> DownloadTask? {
        if let cid, let match = tasks.first(where: { $0.video.id == video.id && $0.pageCID == cid }) {
            return match
        }
        return tasks.first { $0.video.id == video.id }
    }

    // MARK: - 画质映射

    private func qn(for qualityLabel: String) -> Int {
        // 覆盖 PlayQuality.qualityLabel(qn) 的全部标签及 support_formats.new_description 常见后缀
        let mapping: [(String, Int)] = [
            ("8K", 127), ("杜比视界", 126), ("HDR", 125), ("4K", 120),
            ("1080P60", 116), ("1080P 高码率", 112), ("1080P+", 112), ("1080P 高帧率", 116),
            ("1080P", 80), ("720P60", 74), ("720P", 64),
            ("480P", 32), ("360P", 16), ("240P", 6),
        ]
        let upper = qualityLabel.uppercased()
        if let exact = mapping.first(where: { $0.0.uppercased() == upper }) { return exact.1 }
        if let contains = mapping.first(where: { upper.contains($0.0.uppercased()) }) { return contains.1 }
        return SettingsStore.shared.defaultQuality
    }

    // MARK: - 下载流程

    func enqueue(_ video: Video, cid: Int? = nil, quality: String? = nil, preferredQN: Int? = nil, downloadDanmaku: Bool = true) {
        let targetCID = cid ?? video.pages.first?.cid ?? video.cid
        let taskID = "\(video.id)-p\(targetCID)"
        if let existing = tasks.first(where: { $0.id == taskID }) {
            if existing.state == .failed || existing.state == .paused {
                Task { await start(existing.id) }
            }
            return
        }
        let pageTitle = video.pages.first(where: { $0.cid == targetCID })?.part
        let task = DownloadTask(
            video: video,
            quality: quality ?? SettingsStore.shared.downloadQuality,
            id: taskID,
            pageCID: targetCID,
            pageTitle: pageTitle,
            preferredQN: preferredQN,
            downloadDanmaku: downloadDanmaku
        )
        tasks.insert(task, at: 0)
        persist()
        Task { await start(task.id) }
    }

    /// 已尝试过 html5 合流兜底的下载任务，避免失败后无限回退
    private var muxedFallbackTried: Set<String> = []

    private func start(_ id: String) async {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        // 已暂停的任务：优先用 job 里保存的 resumeData 续传
        if let job = jobs[id] {
            tasks[index].state = .downloading
            tasks[index].errorMessage = nil
            job.resume()
            return
        }
        // 用户重试失败任务：重新允许一次合流兜底
        muxedFallbackTried.remove(id)
        let video = tasks[index].video
        tasks[index].state = .downloading
        tasks[index].errorMessage = nil
        let cid = tasks[index].pageCID ?? video.pages.first?.cid ?? video.cid
        let wantedQuality = tasks[index].quality
        let targetQN = tasks[index].preferredQN ?? qn(for: wantedQuality)
        let destination = fileURL(for: id)

        guard let stream = await BiliService.shared.playStream(
            for: video,
            cid: cid > 0 ? cid : nil,
            preferredQuality: targetQN
        ) else {
            fail(id, message: "无法获取视频地址（可能需要登录或视频受限）")
            return
        }
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        guard tasks[index].state == .downloading else { return }

        // 仅用于验证：--force-muxed-download 跳过 DASH 直下，直接走 html5 合流 + 独立音轨合流路径
        let forceMuxed = ProcessInfo.processInfo.arguments.contains("--force-muxed-download")
        if !forceMuxed,
           let videoTrack = stream.bestVideoTrack(preferring: targetQN),
           let audioTrack = stream.audioTrack(preference: SettingsStore.shared.downloadAudioQuality) {
            let actualLabel = stream.qualities.first { $0.qn == videoTrack.qn }?.label ?? (videoTrack.height > 0 ? "\(videoTrack.height)P" : tasks[index].quality)
            tasks[index].quality = actualLabel
            NSLog("%@", "[Download] start DASH id=\(id) videoHosts=\(([videoTrack.url] + videoTrack.fallbackURLs).prefix(4).map { $0.host ?? "" }) audioHosts=\(([audioTrack.url] + audioTrack.fallbackURLs).prefix(4).map { $0.host ?? "" })")
            let job = DownloadJob(
                id: id,
                videoURLs: [videoTrack.url] + videoTrack.fallbackURLs,
                audioURLs: [audioTrack.url] + audioTrack.fallbackURLs,
                destination: destination,
                headers: APIClient.playbackHeaders,
                onProgress: { [weak self] progress in
                    Task { @MainActor in self?.updateProgress(id, progress: progress) }
                },
                onFinish: { [weak self] result in
                    Task { @MainActor in self?.finish(id, result: result) }
                }
            )
            jobs[id] = job
            job.start()
        } else if let muxed = stream.muxedURL, !forceMuxed {
            // html5 合流 MP4 可能只有画面：DASH 音频轨可用时始终单独下载音频并与视频合流
            tasks[index].quality = "合流 MP4"
            let audioURLs = stream.audioTrack(preference: SettingsStore.shared.downloadAudioQuality)
                .map { [$0.url] + $0.fallbackURLs } ?? []
            let job = DownloadJob(
                id: id,
                videoURLs: [muxed],
                audioURLs: audioURLs,
                destination: destination,
                headers: APIClient.playbackHeaders,
                onProgress: { [weak self] progress in
                    Task { @MainActor in self?.updateProgress(id, progress: progress) }
                },
                onFinish: { [weak self] result in
                    Task { @MainActor in self?.finish(id, result: result) }
                }
            )
            jobs[id] = job
            job.start()
        } else if forceMuxed {
            // 强制走 html5 合流：合流地址来自 playurl(platform=html5)，音频轨取自 DASH 响应
            guard let muxed = await BiliService.shared.muxedPlayURL(for: video, cid: cid > 0 ? cid : nil) else {
                fail(id, message: "无法获取 html5 合流地址")
                return
            }
            guard let index = tasks.firstIndex(where: { $0.id == id }), tasks[index].state == .downloading else { return }
            let audioURLs = stream.audioTrack(preference: SettingsStore.shared.downloadAudioQuality)
                .map { [$0.url] + $0.fallbackURLs } ?? []
            startMuxedFallback(id: id, muxedURL: muxed, audioURLs: audioURLs)
        } else {
            fail(id, message: "该视频没有可下载的音视频轨")
        }
    }

    private func updateProgress(_ id: String, progress: Double) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].progress = min(max(progress, 0), 0.99)
        // 进度写盘节流：每 2 秒最多一次，保证重开 App 后能看到中断时的进度
        if persistThrottleTask == nil {
            persistThrottleTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                await MainActor.run {
                    self?.persistThrottleTask = nil
                    self?.persist()
                }
            }
        }
    }

    private func finish(_ id: String, result: Result<URL, Error>) {
        jobs[id] = nil
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        switch result {
        case .success(let url):
            tasks[index].state = .finished
            tasks[index].progress = 1
            tasks[index].localURL = url
            tasks[index].errorMessage = nil
            persist()
            downloadDanmakuIfNeeded(for: id)
        case .failure(let error):
            let realReason = Self.failureReason(error)
            // DASH 音视频轨全部失败时自动回退 html5 合流 MP4 再试一次
            if !muxedFallbackTried.contains(id) {
                muxedFallbackTried.insert(id)
                let video = tasks[index].video
                let cid = tasks[index].pageCID ?? video.pages.first?.cid ?? video.cid
                tasks[index].state = .downloading
                tasks[index].progress = 0
                tasks[index].errorMessage = "DASH 线路失败（\(realReason)），正在尝试 html5 合流线路…"
                Task { [weak self] in
                    guard let self else { return }
                    if let muxed = await BiliService.shared.muxedPlayURL(for: video, cid: cid > 0 ? cid : nil) {
                        // html5 合流 MP4 往往只有视频轨：重新取 DASH 音频轨候选，单独下载后与视频合流
                        var audioURLs: [URL] = []
                        if let i = self.tasks.firstIndex(where: { $0.id == id }),
                            let stream = await BiliService.shared.playStream(
                                for: video,
                                cid: cid > 0 ? cid : nil,
                                preferredQuality: self.tasks[i].preferredQN ?? self.qn(for: self.tasks[i].quality)
                            ),
                           let track = stream.audioTrack(preference: SettingsStore.shared.downloadAudioQuality) {
                            audioURLs = [track.url] + track.fallbackURLs
                        }
                        self.startMuxedFallback(id: id, muxedURL: muxed, audioURLs: audioURLs)
                    } else if let i = self.tasks.firstIndex(where: { $0.id == id }) {
                        self.tasks[i].state = .failed
                        self.tasks[i].errorMessage = "下载失败：\(realReason)；备用 html5 合流线路也不可用"
                    }
                }
            } else {
                tasks[index].state = .failed
                tasks[index].errorMessage = realReason
            }
        }
    }

    private static func failureReason(_ error: Error) -> String {
        if let downloadError = error as? DownloadError {
            return downloadError.errorDescription ?? "下载失败"
        }
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            switch ns.code {
            case NSURLErrorServerCertificateUntrusted, NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateHasBadDate,
                 NSURLErrorServerCertificateNotYetValid, NSURLErrorServerCertificateHasUnknownRoot:
                return "TLS 握手失败（CDN 节点不可用）"
            case NSURLErrorTimedOut: return "请求超时"
            case NSURLErrorNotConnectedToInternet: return "网络不可用"
            default: break
            }
        }
        let text = error.localizedDescription
        return text.isEmpty ? "未知错误（\(ns.domain) \(ns.code)）" : "\(text)（\(ns.domain) \(ns.code)）"
    }

    /// 用 html5 合流 MP4 地址启动下载；audioURLs 为 DASH 音频轨候选，下载完成后与视频合流，避免产出静音文件
    private func startMuxedFallback(id: String, muxedURL: URL, audioURLs: [URL]) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].state = .downloading
        tasks[index].progress = 0
        tasks[index].errorMessage = nil
        tasks[index].quality = "html5 合流"
        let destination = fileURL(for: id)
        let job = DownloadJob(
            id: id,
            videoURLs: [muxedURL],
            audioURLs: audioURLs,
            destination: destination,
            headers: APIClient.playbackHeaders,
            onProgress: { [weak self] progress in
                Task { @MainActor in self?.updateProgress(id, progress: progress) }
            },
            onFinish: { [weak self] result in
                Task { @MainActor in self?.finish(id, result: result) }
            }
        )
        jobs[id] = job
        job.start()
    }

    private func fail(_ id: String, message: String) {
        jobs[id] = nil
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].state = .failed
        tasks[index].errorMessage = message
        persist()
    }

    func pause(_ id: String) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        if tasks[index].state == .downloading {
            jobs[id]?.pause()
            tasks[index].state = .paused
            persist()
        } else if tasks[index].state == .paused || tasks[index].state == .failed {
            Task { await start(id) }
        }
    }

    func cancel(_ id: String) {
        jobs[id]?.cancel()
        jobs[id] = nil
        if let task = tasks.first(where: { $0.id == id }), let url = task.localURL {
            try? FileManager.default.removeItem(at: url)
        }
        deleteDanmakuFile(for: id)
        tasks.removeAll { $0.id == id }
        muxedFallbackTried.remove(id)
        persist()
    }

    func clearFinished() {
        for task in finishedTasks {
            if let url = task.localURL { try? FileManager.default.removeItem(at: url) }
            deleteDanmakuFile(for: task.id)
        }
        tasks.removeAll { $0.state == .finished }
        persist()
    }

    /// 删除单个已完成任务及其本地文件（下载管理页单项删除）
    func deleteFinished(_ id: String) {
        guard let task = tasks.first(where: { $0.id == id }) else { return }
        if let url = task.localURL { try? FileManager.default.removeItem(at: url) }
        deleteDanmakuFile(for: id)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("BiliPlusDownload-\(id)", isDirectory: true)
        try? FileManager.default.removeItem(at: dir)
        tasks.removeAll { $0.id == id }
        persist()
    }

    /// 本地文件大小（字节）
    func fileSize(for task: DownloadTask) -> Int64 {
        guard let url = task.localURL,
              let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber else { return 0 }
        return size.int64Value
    }

    /// 下载目录路径（用于下载管理页展示）
    var storageDirectoryPath: String { downloadsDirectory.path }

    // MARK: - 持久化

    private struct SavedDownload: Codable {
        let id: String
        let bvid: String
        let title: String
        let coverURL: String
        let uploaderName: String
        let duration: Int
        let quality: String
        let fileName: String
        let createdAt: Date
        let pageCID: Int?
        let pageTitle: String?
        var stateRaw: String?
        var progress: Double?
        var errorMessage: String?
        var preferredQN: Int?
        var danmakuFileName: String?
        var downloadDanmaku: Bool?
    }

    private func persist() {
        let saved: [SavedDownload] = tasks.compactMap { task in
            // 已完成任务记录文件路径；进行中/暂停/失败任务记录状态与进度，重启后以「已暂停」恢复
            let fileName: String
            if task.state == .finished {
                guard let url = task.localURL else { return nil }
                fileName = url.lastPathComponent
            } else {
                fileName = ""
            }
            return SavedDownload(
                id: task.id,
                bvid: task.video.bvid,
                title: task.video.title,
                coverURL: task.video.coverURL,
                uploaderName: task.video.uploader.name,
                duration: task.video.duration,
                quality: task.quality,
                fileName: fileName,
                createdAt: task.createdAt,
                pageCID: task.pageCID,
                pageTitle: task.pageTitle,
                stateRaw: task.state == .finished ? "finished" : (task.state == .failed ? "failed" : "paused"),
                progress: task.progress,
                errorMessage: task.errorMessage,
                preferredQN: task.preferredQN,
                danmakuFileName: task.danmakuURL?.lastPathComponent,
                downloadDanmaku: task.downloadDanmaku
            )
        }
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func loadPersisted() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([SavedDownload].self, from: data)
        else { return }
        let directory = downloadsDirectory
        for item in saved {
            let video = Video(
                bvid: item.bvid,
                title: item.title,
                coverURL: item.coverURL,
                duration: item.duration,
                uploader: Uploader(name: item.uploaderName)
            )
            if (item.stateRaw ?? "finished") == "finished" {
                let url = directory.appendingPathComponent(item.fileName)
                guard FileManager.default.fileExists(atPath: url.path) else { continue }
                let danmakuURL = item.danmakuFileName.map { directory.appendingPathComponent($0) }
                tasks.append(
                    DownloadTask(
                        video: video,
                        quality: item.quality,
                        id: item.id,
                        state: .finished,
                        progress: 1,
                        localURL: url,
                        createdAt: item.createdAt,
                        pageCID: item.pageCID,
                        pageTitle: item.pageTitle,
                        preferredQN: item.preferredQN,
                        danmakuURL: danmakuURL,
                        downloadDanmaku: item.downloadDanmaku ?? true
                    )
                )
            } else {
                // 上次退出时未完成的任务：恢复为「已暂停」，保留进度提示；点继续会重新解析地址并用临时目录里的 resumeData 续传
                tasks.append(
                    DownloadTask(
                        video: video,
                        quality: item.quality,
                        id: item.id,
                        state: .paused,
                        progress: item.progress ?? 0,
                        createdAt: item.createdAt,
                        pageCID: item.pageCID,
                        pageTitle: item.pageTitle,
                        errorMessage: "上次退出时未完成，点继续恢复下载",
                        preferredQN: item.preferredQN,
                        downloadDanmaku: item.downloadDanmaku ?? true
                    )
                )
            }
        }
        // 保持入队顺序：新的在前
        tasks.sort { $0.createdAt > $1.createdAt }
    }
}

// MARK: - 双轨下载 + 合流

enum DownloadError: LocalizedError {
    case missingAudio

    var errorDescription: String? {
        switch self {
        case .missingAudio:
            return "该线路不含音频轨，已取消下载（不生成静音文件）"
        }
    }
}

/// 一个下载任务：分别下载视频轨与音频轨（或单路合流 MP4），全部完成后用 AVAssetExportSession 合流为 mp4。
private final class DownloadJob: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    let id: String
    private let videoURLs: [URL]
    private let audioURLs: [URL]
    private var videoIndex = 0
    private var audioIndex = 0
    private let destination: URL
    private let headers: [String: String]
    private let onProgress: (Double) -> Void
    private let onFinish: (Result<URL, Error>) -> Void

    private var session: URLSession?
    private var videoTask: URLSessionDownloadTask?
    private var audioTask: URLSessionDownloadTask?
    private var videoResumeData: Data?
    private var audioResumeData: Data?
    private var paused = false
    private var finished = false
    private var videoDone = false
    private var audioDone = false
    private var videoLocal: URL?
    private var audioLocal: URL?
    private var videoWritten: Int64 = 0
    private var videoTotal: Int64 = 0
    private var audioWritten: Int64 = 0
    private var audioTotal: Int64 = 0
    private var videoCompletedBytes: Int64 = 0
    private var audioCompletedBytes: Int64 = 0

    private let tempDirectory: URL

    init(id: String, videoURLs: [URL], audioURLs: [URL], destination: URL, headers: [String: String],
         onProgress: @escaping (Double) -> Void, onFinish: @escaping (Result<URL, Error>) -> Void) {
        self.id = id
        self.videoURLs = videoURLs
        self.audioURLs = audioURLs
        self.destination = destination
        self.headers = headers
        self.onProgress = onProgress
        self.onFinish = onFinish
        self.tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("BiliPlusDownload-\(id)", isDirectory: true)
        // 上次运行暂停/退出时落盘的 resumeData，重启后继续断点续传
        let videoResumeURL = tempDirectory.appendingPathComponent("video.resume")
        let audioResumeURL = tempDirectory.appendingPathComponent("audio.resume")
        if let data = try? Data(contentsOf: videoResumeURL) { videoResumeData = data }
        if let data = try? Data(contentsOf: audioResumeURL) { audioResumeData = data }
        super.init()
    }

    func start() {
        paused = false
        finished = false
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 3600
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        self.session = session
        videoTask = makeTask(url: videoURLs[videoIndex], resumeData: videoResumeData, description: "video", session: session)
        videoTask?.resume()
        if !audioURLs.isEmpty {
            audioTask = makeTask(url: audioURLs[audioIndex], resumeData: audioResumeData, description: "audio", session: session)
            audioTask?.resume()
        } else {
            audioDone = true
        }
    }

    func resume() {
        if let session {
            session.invalidateAndCancel()
            self.session = nil
        }
        start()
    }

    private func makeTask(url: URL, resumeData: Data?, description: String, session: URLSession) -> URLSessionDownloadTask {
        let task: URLSessionDownloadTask
        if let resumeData {
            task = session.downloadTask(withResumeData: resumeData)
        } else {
            task = session.downloadTask(with: makeRequest(url: url))
        }
        task.taskDescription = description
        return task
    }

    private func makeRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        return request
    }

    func pause() {
        paused = true
        let group = DispatchGroup()
        if let videoTask {
            group.enter()
            videoTask.cancel { [weak self] data in
                self?.videoResumeData = data
                group.leave()
            }
        }
        if let audioTask {
            group.enter()
            audioTask.cancel { [weak self] data in
                self?.audioResumeData = data
                group.leave()
            }
        }
        group.notify(queue: .main) { [weak self] in
            if let self {
                // 落盘 resumeData：App 重开后可继续断点续传
                if let data = self.videoResumeData { try? data.write(to: self.tempDirectory.appendingPathComponent("video.resume")) }
                if let data = self.audioResumeData { try? data.write(to: self.tempDirectory.appendingPathComponent("audio.resume")) }
            }
            self?.session?.invalidateAndCancel()
            self?.session = nil
        }
    }

    func cancel() {
        paused = true
        finished = true
        videoTask?.cancel()
        audioTask?.cancel()
        session?.invalidateAndCancel()
        session = nil
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    // MARK: URLSessionDownloadDelegate

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard !paused else { return }
        if downloadTask.taskDescription == "video" {
            videoWritten = totalBytesWritten
            if totalBytesExpectedToWrite > 0 { videoTotal = totalBytesExpectedToWrite }
        } else {
            audioWritten = totalBytesWritten
            if totalBytesExpectedToWrite > 0 { audioTotal = totalBytesExpectedToWrite }
        }
        let total = videoTotal + audioTotal
        guard total > 0 else { return }
        let done = videoCompletedBytes + audioCompletedBytes + videoWritten + audioWritten
        onProgress(min(0.99, Double(done) / Double(total)))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard !paused, !finished else { return }
        let isVideo = downloadTask.taskDescription == "video"
        let status = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        if !(200..<300).contains(status) {
            // CDN 返回 403/404 等错误页时 URLSession 仍会走 didFinishDownloadingTo，必须按状态码判失败并换下一个候选地址
            NSLog("%@", "[Download] track=\(downloadTask.taskDescription ?? "") HTTP \(status) url=\((downloadTask.originalRequest?.url?.absoluteString ?? "").prefix(200)) -> next candidate")
            advanceToNextCandidate(isVideo: isVideo, session: session)
            return
        }
        let target = tempDirectory.appendingPathComponent(isVideo ? "video.mp4" : "audio.mp4")
        do {
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: location, to: target)
            if isVideo {
                videoDone = true
                videoLocal = target
                videoCompletedBytes = videoTotal
            } else {
                audioDone = true
                audioLocal = target
                audioCompletedBytes = audioTotal
            }
            if videoDone && audioDone {
                mergeAndFinish()
            }
        } catch {
            finishOnce(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard !paused, !finished else { return }
        if let error {
            let isVideo = task.taskDescription == "video"
            // 当前 CDN 候选失败：换下一个备用地址重试该轨
            if advanceToNextCandidate(isVideo: isVideo, session: session) { return }
            // 断点数据：URLSession 在部分错误下会附带 resumeData，保留以便重试续传
            if let data = (error as NSError).userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
                if isVideo { videoResumeData = data } else { audioResumeData = data }
            }
            finishOnce(.failure(error))
        }
    }

    /// 当前轨道的 CDN 候选失败（网络错误或非 2xx）：换下一个备用地址；没有更多候选返回 false
    @discardableResult
    private func advanceToNextCandidate(isVideo: Bool, session: URLSession) -> Bool {
        if isVideo, videoIndex + 1 < videoURLs.count {
            videoIndex += 1
            videoResumeData = nil
            videoWritten = 0
            videoTotal = 0
            NSLog("%@", "[Download] video fallback #\(videoIndex) host=\(videoURLs[videoIndex].host ?? "")")
            videoTask = makeTask(url: videoURLs[videoIndex], resumeData: nil, description: "video", session: session)
            videoTask?.resume()
            return true
        }
        if !isVideo, audioIndex + 1 < audioURLs.count {
            audioIndex += 1
            audioResumeData = nil
            audioWritten = 0
            audioTotal = 0
            NSLog("%@", "[Download] audio fallback #\(audioIndex) host=\(audioURLs[audioIndex].host ?? "")")
            audioTask = makeTask(url: audioURLs[audioIndex], resumeData: nil, description: "audio", session: session)
            audioTask?.resume()
            return true
        }
        return false
    }

    private func finishOnce(_ result: Result<URL, Error>) {
        guard !finished else { return }
        finished = true
        session?.invalidateAndCancel()
        session = nil
        onFinish(result)
    }

    // MARK: 合流

    private func mergeAndFinish() {
        guard let videoLocal else {
            finishOnce(.failure(URLError(.badURL)))
            return
        }
        let audioLocal = self.audioLocal
        Task {
            do {
                let directory = destination.deletingLastPathComponent()
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try? FileManager.default.removeItem(at: destination)
                let videoAsset = AVURLAsset(url: videoLocal)
                let composition = AVMutableComposition()
                let videoTracks = try await videoAsset.loadTracks(withMediaType: .video)
                guard let sourceVideo = videoTracks.first else { throw URLError(.cannotDecodeContentData) }
                let videoDuration = try await videoAsset.load(.duration)
                let compVideo = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
                try compVideo?.insertTimeRange(CMTimeRange(start: .zero, duration: videoDuration), of: sourceVideo, at: .zero)
                compVideo?.preferredTransform = try await sourceVideo.load(.preferredTransform)

                if audioLocal == nil {
                    // 单路合流文件必须自带音频轨，否则明确报错，不能静默产出静音视频
                    let embeddedAudio = try await videoAsset.loadTracks(withMediaType: .audio)
                    guard !embeddedAudio.isEmpty else { throw DownloadError.missingAudio }
                }
                if let audioLocal {
                    let audioAsset = AVURLAsset(url: audioLocal)
                    // 音频轨下载到无效内容（如 CDN 返回错误页）时不能静默产出无声视频，必须抛错以触发 html5 合流兜底
                    guard let sourceAudio = try await audioAsset.loadTracks(withMediaType: .audio).first else {
                        throw URLError(.cannotDecodeContentData)
                    }
                    let audioDuration = try await audioAsset.load(.duration)
                    let compAudio = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
                    try compAudio?.insertTimeRange(
                        CMTimeRange(start: .zero, duration: CMTimeMinimum(videoDuration, audioDuration)),
                        of: sourceAudio,
                        at: .zero
                    )
                }
                guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
                    throw URLError(.cannotCreateFile)
                }
                try await exporter.export(to: destination, as: .mp4)
                try? FileManager.default.removeItem(at: tempDirectory)
                self.finishOnce(.success(destination))
            } catch {
                self.finishOnce(.failure(error))
            }
        }
    }
}
