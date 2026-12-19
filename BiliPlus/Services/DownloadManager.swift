import SwiftUI
import Foundation

/// 真实下载管理：先解析合流 MP4 地址，再下载到 Documents/Downloads，
/// 完成后可离线播放；元数据持久化到 UserDefaults，重启后仍能看到已完成任务。
@MainActor
@Observable
final class DownloadManager {
    static let shared = DownloadManager()

    var tasks: [DownloadTask] = []

    private var delegates: [String: DownloadDelegate] = [:]
    private var activeTasks: [String: URLSessionDownloadTask] = [:]
    private var sessions: [String: URLSession] = [:]
    private let storageKey = "biliplus.downloads.v1"

    var activeDownloads: [DownloadTask] { tasks.filter { $0.state == .waiting || $0.state == .downloading || $0.state == .paused || $0.state == .failed } }
    var finishedTasks: [DownloadTask] { tasks.filter { $0.state == .finished } }

    /// 官网 1072：已完成按视频分组，同一视频的多个分 P 折成一行
    var groupedFinished: [(key: String, tasks: [DownloadTask])] {
        let grouped = Dictionary(grouping: finishedTasks) { $0.video.id }
        return grouped.map { key, value in
            (key: value.first?.video.title ?? key, tasks: value)
        }.sorted { $0.key < $1.key }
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

    private func fileURL(for video: Video) -> URL {
        let safeID = video.id.replacingOccurrences(of: "/", with: "_")
        return downloadsDirectory.appendingPathComponent("\(safeID).mp4")
    }

    /// 播放器优先使用本地文件
    func localURL(for video: Video) -> URL? {
        if let task = tasks.first(where: { $0.video.id == video.id && $0.state == .finished }),
           let url = task.localURL, FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        let candidate = fileURL(for: video)
        if FileManager.default.fileExists(atPath: candidate.path) {
            return candidate
        }
        return nil
    }

    func isDownloaded(_ video: Video) -> Bool {
        tasks.contains { $0.video.id == video.id && $0.state == .finished }
    }

    func task(for video: Video) -> DownloadTask? {
        tasks.first { $0.video.id == video.id }
    }

    // MARK: - 下载流程

    func enqueue(_ video: Video, quality: String = "720P") {
        if let existing = tasks.first(where: { $0.video.id == video.id }) {
            if existing.state == .failed || existing.state == .paused {
                Task { await start(existing.id) }
            }
            return
        }
        let task = DownloadTask(video: video, quality: quality)
        tasks.insert(task, at: 0)
        Task { await start(task.id) }
    }

    private func start(_ id: String) async {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        let video = tasks[index].video
        tasks[index].state = .downloading
        tasks[index].errorMessage = nil

        let cid = video.pages.first?.cid ?? video.cid
        guard let url = await BiliService.shared.muxedPlayURL(for: video, cid: cid > 0 ? cid : nil) else {
            fail(id, message: "无法获取视频地址（可能需要登录或视频受限）")
            return
        }

        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        guard tasks[index].state == .downloading else { return }

        let destination = fileURL(for: video)
        let delegate = DownloadDelegate(
            destination: destination,
            onProgress: { [weak self] progress in
                Task { @MainActor in self?.updateProgress(id, progress: progress) }
            },
            onFinish: { [weak self] result in
                Task { @MainActor in self?.finish(id, result: result) }
            }
        )
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 3600
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        var request = URLRequest(url: url)
        for (key, value) in APIClient.playbackHeaders {
            request.setValue(value, forHTTPHeaderField: key)
        }
        let downloadTask = session.downloadTask(with: request)
        delegates[id] = delegate
        sessions[id] = session
        activeTasks[id] = downloadTask
        downloadTask.resume()
    }

    private func updateProgress(_ id: String, progress: Double) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].progress = min(max(progress, 0), 0.99)
    }

    private func finish(_ id: String, result: Result<URL, Error>) {
        delegates[id] = nil
        sessions[id]?.invalidateAndCancel()
        sessions[id] = nil
        activeTasks[id] = nil

        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        switch result {
        case .success(let url):
            tasks[index].state = .finished
            tasks[index].progress = 1
            tasks[index].localURL = url
            tasks[index].errorMessage = nil
            persist()
        case .failure(let error):
            tasks[index].state = .failed
            tasks[index].errorMessage = error.localizedDescription
        }
    }

    private func fail(_ id: String, message: String) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].state = .failed
        tasks[index].errorMessage = message
    }

    func pause(_ id: String) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        if tasks[index].state == .downloading {
            activeTasks[id]?.cancel()
            activeTasks[id] = nil
            delegates[id] = nil
            sessions[id]?.invalidateAndCancel()
            sessions[id] = nil
            tasks[index].state = .paused
        } else if tasks[index].state == .paused || tasks[index].state == .failed {
            tasks[index].progress = 0
            Task { await start(id) }
        }
    }

    func cancel(_ id: String) {
        activeTasks[id]?.cancel()
        activeTasks[id] = nil
        delegates[id] = nil
        sessions[id]?.invalidateAndCancel()
        sessions[id] = nil
        if let task = tasks.first(where: { $0.id == id }), let url = task.localURL {
            try? FileManager.default.removeItem(at: url)
        }
        tasks.removeAll { $0.id == id }
        persist()
    }

    func clearFinished() {
        for task in finishedTasks {
            if let url = task.localURL { try? FileManager.default.removeItem(at: url) }
        }
        tasks.removeAll { $0.state == .finished }
        persist()
    }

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
    }

    private func persist() {
        let saved: [SavedDownload] = finishedTasks.compactMap { task in
            guard let url = task.localURL else { return nil }
            return SavedDownload(
                id: task.video.id,
                bvid: task.video.bvid,
                title: task.video.title,
                coverURL: task.video.coverURL,
                uploaderName: task.video.uploader.name,
                duration: task.video.duration,
                quality: task.quality,
                fileName: url.lastPathComponent,
                createdAt: task.createdAt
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
            let url = directory.appendingPathComponent(item.fileName)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            let video = Video(
                bvid: item.bvid,
                title: item.title,
                coverURL: item.coverURL,
                duration: item.duration,
                uploader: Uploader(name: item.uploaderName)
            )
            tasks.append(
                DownloadTask(
                    video: video,
                    quality: item.quality,
                    id: item.id,
                    state: .finished,
                    progress: 1,
                    localURL: url,
                    createdAt: item.createdAt
                )
            )
        }
    }
}

// MARK: - URLSession 下载代理

private final class DownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let destination: URL
    private let onProgress: @escaping (Double) -> Void
    private let onFinish: @escaping (Result<URL, Error>) -> Void
    private var finished = false

    init(
        destination: URL,
        onProgress: @escaping (Double) -> Void,
        onFinish: @escaping (Result<URL, Error>) -> Void
    ) {
        self.destination = destination
        self.onProgress = onProgress
        self.onFinish = onFinish
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        onProgress(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard !finished else { return }
        finished = true
        do {
            let directory = destination.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.moveItem(at: location, to: destination)
            onFinish(.success(destination))
        } catch {
            onFinish(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard !finished else { return }
        finished = true
        if let error {
            onFinish(.failure(error))
        } else {
            onFinish(.failure(URLError(.unknown)))
        }
    }
}
