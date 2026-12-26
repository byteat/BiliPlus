import SwiftUI
import UIKit

/// `Thread.isMainThread` 在 async 上下文被标为 noasync；用同步函数包一层，仅用于日志记录解码所在线程。
private func seekPreviewIsMainThread() -> Bool {
    Thread.isMainThread
}

// MARK: - 进度条画面预览（B 站 videoshot 雪碧图）

/// `/x/player/videoshot` 的预览元数据：每张雪碧图按 imgXLen × imgYLen 网格排列，
/// index[i] 是第 i 格画面对应的时间点（秒）。只在字段完整且至少有 1 格时构造，避免用假数据兜底。
struct VideoShotData: Equatable {
    let imgXLen: Int
    let imgYLen: Int
    let imgXSize: Double
    let imgYSize: Double
    /// 已统一为 https 的雪碧图地址
    let image: [String]
    /// 与格子一一对应的时间点（秒），已按可用格子数截断
    let index: [Int]
    /// 可用格子总数（不超过图片容量与 index 长度）
    let tileCount: Int

    /// 画面宽高比（来自接口 img_x_size / img_y_size）
    var aspect: CGFloat {
        guard imgYSize > 0 else { return 16.0 / 9.0 }
        return CGFloat(imgXSize / imgYSize)
    }

    var perSheet: Int { max(imgXLen * imgYLen, 1) }

    init?(payload: VideoShotPayload) {
        guard let xLen = payload.imgXLen, let yLen = payload.imgYLen,
              xLen > 0, yLen > 0,
              let xSize = payload.imgXSize, let ySize = payload.imgYSize,
              xSize > 0, ySize > 0,
              let rawImages = payload.image, let rawIndex = payload.index else { return nil }
        let images = rawImages.compactMap { Self.httpsString($0) }.filter { !$0.isEmpty }
        guard !images.isEmpty, !rawIndex.isEmpty else { return nil }
        let capacity = images.count * xLen * yLen
        let usable = min(rawIndex.count, capacity)
        guard usable > 0 else { return nil }
        imgXLen = xLen
        imgYLen = yLen
        imgXSize = xSize
        imgYSize = ySize
        image = images
        index = Array(rawIndex.prefix(usable))
        tileCount = usable
    }

    private static func httpsString(_ raw: String) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.hasPrefix("//") { text = "https:" + text }
        else if text.hasPrefix("http://") { text = "https://" + text.dropFirst("http://".count) }
        guard text.hasPrefix("https://") else { return nil }
        return text
    }

    /// 与时间点对应的格子序号：取最后一个 `index[i] <= seconds` 的 i（早于首个时间点用第 0 格，超过末尾用最后一格）。
    func tileIndex(for seconds: Double) -> Int {
        guard tileCount > 0 else { return 0 }
        let target = Int(seconds.rounded(.down))
        var low = 0
        var high = tileCount - 1
        var answer = 0
        while low <= high {
            let mid = (low + high) / 2
            if index[mid] <= target {
                answer = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return answer
    }

    func tile(for seconds: Double) -> SeekPreviewTile {
        let tileIndex = tileIndex(for: seconds)
        let sheetIndex = min(tileIndex / perSheet, max(image.count - 1, 0))
        let align = tileIndex % perSheet
        return SeekPreviewTile(
            index: tileIndex,
            sheetIndex: sheetIndex,
            column: align % imgXLen,
            row: align / imgXLen,
            url: image[sheetIndex]
        )
    }
}

struct SeekPreviewTile: Equatable {
    let index: Int
    let sheetIndex: Int
    let column: Int
    let row: Int
    let url: String
}

/// 进度条预览上下文：由详情页/全屏播放器按当前视频与分 P 提供；本地离线文件或缺少 id 时传 nil（不请求、不显示）。
struct SeekPreviewContext: Equatable {
    let bvid: String
    let cid: Int
    /// 缩略图视觉高度上限（详情页约 50pt，全屏横屏约 84pt），实际尺寸按画面宽高比与可用宽度收缩。
    let preferredHeight: CGFloat
}

/// videoshot 接口原始响应（只解码需要的字段）。
struct VideoShotPayload: Decodable {
    let imgXLen: Int?
    let imgYLen: Int?
    let imgXSize: Double?
    let imgYSize: Double?
    let image: [String]?
    let index: [Int]?

    private enum CodingKeys: String, CodingKey {
        case imgXLen = "img_x_len"
        case imgYLen = "img_y_len"
        case imgXSize = "img_x_size"
        case imgYSize = "img_y_size"
        case image, index
    }
}

extension BiliService {
    /// 获取进度条预览雪碧图信息：`/x/player/videoshot?bvid=&cid=&index=1`（与 PiliPlus 上游同源接口）。
    /// 不伪造数据：code 非 0、字段缺失或 index/image 为空都返回 nil，由调用方静默降级为不显示预览。
    func videoShot(bvid: String, cid: Int) async -> VideoShotData? {
        guard cid > 0, !bvid.isEmpty else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/player/videoshot",
                query: ["bvid": bvid, "cid": "\(cid)", "index": "1"],
                referer: "https://www.bilibili.com/video/\(bvid)",
                as: VideoShotPayload.self
            )
            guard envelope.code == 0, let payload = envelope.data else {
                NSLog("%@", "[SeekPreview] videoshot cid=\(cid) code=\(envelope.code) message=\(envelope.message ?? "")")
                return nil
            }
            guard let data = VideoShotData(payload: payload) else {
                NSLog("%@", "[SeekPreview] videoshot cid=\(cid) invalid payload: empty index/image or bad grid")
                return nil
            }
            return data
        } catch {
            NSLog("%@", "[SeekPreview] videoshot cid=\(cid) error=\(error.localizedDescription)")
            return nil
        }
    }
}

/// 进度条预览数据仓库：按 cid 缓存元数据、内存缓存雪碧图与裁剪后的单格画面，并合并并发请求。
/// - 元数据：每个 cid 只成功请求一次；失败后 30 秒冷却，期间拖动不再重复请求。
/// - 雪碧图：NSCache 上限 12 张 / 64MB + URLSession 磁盘缓存；同一 URL 并发请求合并；
///   下载与解码在 detached 后台任务执行；失败后同一 URL 30 秒冷却，期间拖动/预取不再重复请求。
/// - 裁剪：只缓存当前用到的格子（上限 96 格），拖动换格不会反复解码整张雪碧图。
@MainActor
@Observable
final class SeekPreviewStore {
    static let shared = SeekPreviewStore()

    /// 已成功加载的元数据（按 cid）
    private(set) var metadataByCID: [Int: VideoShotData] = [:]
    /// 正在请求元数据的 cid
    private(set) var loadingCIDs: Set<Int> = []
    /// 已确认不可用（接口失败/无数据）的 cid；用于界面静默降级
    private(set) var unavailableCIDs: Set<Int> = []

    private var failedMetadataAt: [Int: Date] = [:]
    private var inFlightMetadata: [Int: Task<VideoShotData?, Never>] = [:]
    private let metadataCooldown: TimeInterval = 30

    private let sheetCache = NSCache<NSString, UIImage>()
    private let tileCache = NSCache<NSString, UIImage>()
    private var inFlightSheets: [String: Task<UIImage?, Never>] = [:]
    /// 雪碧图失败时间（按规范化 URL）：冷却期内直接返回 nil，不发请求、不反复下载坏 URL
    private var failedSheetsAt: [String: Date] = [:]
    private let sheetCooldown: TimeInterval = 30
    private let sheetSession: URLSession

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.urlCache = URLCache(memoryCapacity: 8 * 1024 * 1024, diskCapacity: 64 * 1024 * 1024)
        configuration.timeoutIntervalForRequest = 12
        configuration.timeoutIntervalForResource = 20
        sheetSession = URLSession(configuration: configuration)
        sheetCache.countLimit = 12
        sheetCache.totalCostLimit = 64 * 1024 * 1024
        tileCache.countLimit = 96
    }

    func metadata(for cid: Int) -> VideoShotData? {
        metadataByCID[cid]
    }

    func isUnavailable(cid: Int) -> Bool {
        unavailableCIDs.contains(cid)
    }

    /// 由进度条拖动/点击或播放器出现时触发；不阻塞调用方，重复调用会命中缓存或合并到在途请求。
    func requestMetadata(bvid: String, cid: Int) {
        guard cid > 0, !bvid.isEmpty else { return }
        if metadataByCID[cid] != nil || loadingCIDs.contains(cid) || inFlightMetadata[cid] != nil { return }
        if let failed = failedMetadataAt[cid], Date().timeIntervalSince(failed) < metadataCooldown { return }
        Task { await loadMetadata(bvid: bvid, cid: cid) }
    }

    @discardableResult
    func loadMetadata(bvid: String, cid: Int) async -> VideoShotData? {
        guard cid > 0, !bvid.isEmpty else { return nil }
        if let cached = metadataByCID[cid] { return cached }
        if let running = inFlightMetadata[cid] { return await running.value }
        if let failed = failedMetadataAt[cid], Date().timeIntervalSince(failed) < metadataCooldown { return nil }

        loadingCIDs.insert(cid)
        unavailableCIDs.remove(cid)
        let task = Task<VideoShotData?, Never> { await BiliService.shared.videoShot(bvid: bvid, cid: cid) }
        inFlightMetadata[cid] = task
        let data = await task.value
        inFlightMetadata[cid] = nil
        loadingCIDs.remove(cid)
        if let data {
            metadataByCID[cid] = data
            failedMetadataAt[cid] = nil
            unavailableCIDs.remove(cid)
            NSLog("%@", "[SeekPreview] metadata cid=\(cid) sheets=\(data.image.count) grid=\(data.imgXLen)x\(data.imgYLen) tile=\(Int(data.imgXSize))x\(Int(data.imgYSize)) tiles=\(data.tileCount) lastIndex=\(data.index.last ?? -1)")
            return data
        } else {
            failedMetadataAt[cid] = Date()
            unavailableCIDs.insert(cid)
            NSLog("%@", "[SeekPreview] metadata unavailable cid=\(cid) bvid=\(bvid) (degrade: no preview)")
            return nil
        }
    }

    // MARK: 雪碧图

    /// 播放器出现/切分 P 后调用：元数据就绪时顺带预取当前位置所在雪碧图及相邻一张，
    /// 让第一次点击/拖动就能直接出画面；按 URL 去重，失败静默并进入 30 秒冷却（冷却结束后再按需重试）。
    func prefetchSheet(bvid: String, cid: Int, at seconds: Double) async {
        guard let data = await loadMetadata(bvid: bvid, cid: cid) else { return }
        let tile = data.tile(for: max(seconds, 0))
        _ = await loadSheet(tile.url)
        let next = tile.sheetIndex + 1
        if data.image.indices.contains(next) { _ = await loadSheet(data.image[next]) }
        let previous = tile.sheetIndex - 1
        if data.image.indices.contains(previous) { _ = await loadSheet(data.image[previous]) }
    }

    func cachedSheet(for rawURL: String) -> UIImage? {
        let url = Self.normalizedURL(rawURL)
        return sheetCache.object(forKey: url as NSString)
    }

    /// 下载并解码一张雪碧图：下载与 `UIImage(data:)`/`preparingForDisplay()` 都在 detached 后台任务中执行，
    /// 主 actor 只负责合并请求、发布缓存与日志；内存/磁盘缓存命中不发请求。
    /// 失败（HTTP 非 2xx、网络错误、解码失败、URL 非法）后 30 秒冷却，期间同一 URL 直接返回 nil。
    func loadSheet(_ rawURL: String) async -> UIImage? {
        let urlString = Self.normalizedURL(rawURL)
        if let cached = sheetCache.object(forKey: urlString as NSString) { return cached }
        if let running = inFlightSheets[urlString] { return await running.value }
        if let failed = failedSheetsAt[urlString], Date().timeIntervalSince(failed) < sheetCooldown {
            NSLog("%@", "[SeekPreview] sheet cooldown skip file=\(Self.fileName(urlString)) remaining=\(String(format: "%.1f", sheetCooldown - Date().timeIntervalSince(failed)))s")
            return nil
        }
        guard let url = URL(string: urlString) else {
            failedSheetsAt[urlString] = Date()
            NSLog("%@", "[SeekPreview] sheet invalid url (cooldown \(Int(sheetCooldown))s)")
            return nil
        }
        let fileName = Self.fileName(urlString)
        let session = sheetSession
        // detached：不继承主 actor，网络请求与整张雪碧图的解码都在后台线程完成
        let task = Task.detached(priority: .userInitiated) { () -> UIImage? in
            var request = URLRequest(url: url)
            request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
            request.setValue(
                "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 BiliPlus/1.0",
                forHTTPHeaderField: "User-Agent"
            )
            request.setValue("image/avif,image/webp,image/apng,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                    NSLog("%@", "[SeekPreview] sheet http error file=\(fileName) status=\(status) main=\(seekPreviewIsMainThread())")
                    return nil
                }
                let decodeStart = CFAbsoluteTimeGetCurrent()
                let decoded = UIImage(data: data)?.preparingForDisplay()
                let decodeMs = (CFAbsoluteTimeGetCurrent() - decodeStart) * 1000
                NSLog("%@", "[SeekPreview] sheet decoded file=\(fileName) main=\(seekPreviewIsMainThread()) decodeMs=\(String(format: "%.1f", decodeMs)) bytes=\(data.count)")
                return decoded
            } catch {
                NSLog("%@", "[SeekPreview] sheet request error file=\(fileName) main=\(seekPreviewIsMainThread()) error=\(error.localizedDescription)")
                return nil
            }
        }
        inFlightSheets[urlString] = task
        let image = await task.value
        inFlightSheets[urlString] = nil
        if let image {
            failedSheetsAt[urlString] = nil
            let pixelsW = Int(image.size.width * image.scale)
            let pixelsH = Int(image.size.height * image.scale)
            sheetCache.setObject(image, forKey: urlString as NSString, cost: max(pixelsW * pixelsH * 4, 1))
            NSLog("%@", "[SeekPreview] sheet loaded file=\(fileName) pixels=\(pixelsW)x\(pixelsH)")
        } else {
            failedSheetsAt[urlString] = Date()
            NSLog("%@", "[SeekPreview] sheet failed file=\(fileName) (degrade: time pill only; cooldown \(Int(sheetCooldown))s)")
        }
        return image
    }

    // MARK: 单格裁剪

    /// 从整张雪碧图裁剪出指定格子（CGImage 像素坐标，左上角为原点）；结果按「URL#格子序号」缓存。
    func croppedTile(sheet: UIImage, sheetURL: String, metadata: VideoShotData, tileIndex: Int) -> UIImage? {
        let key = "\(sheetURL)#\(tileIndex)" as NSString
        if let cached = tileCache.object(forKey: key) { return cached }
        guard let cg = sheet.cgImage, metadata.imgXLen > 0, metadata.imgYLen > 0, tileIndex >= 0 else { return nil }
        let tileW = CGFloat(cg.width) / CGFloat(metadata.imgXLen)
        let tileH = CGFloat(cg.height) / CGFloat(metadata.imgYLen)
        let align = tileIndex % metadata.perSheet
        let column = align % metadata.imgXLen
        let row = align / metadata.imgXLen
        let rect = CGRect(x: CGFloat(column) * tileW, y: CGFloat(row) * tileH, width: tileW, height: tileH).integral
        guard rect.maxX <= CGFloat(cg.width), rect.maxY <= CGFloat(cg.height),
              let cropped = cg.cropping(to: rect) else { return nil }
        let image = UIImage(cgImage: cropped, scale: sheet.scale, orientation: .up)
        tileCache.setObject(image, forKey: key, cost: max(Int(tileW * tileH * 4), 1))
        return image
    }

    private static func normalizedURL(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("//") { text = "https:" + text }
        else if text.hasPrefix("http://") { text = "https://" + text.dropFirst("http://".count) }
        return text
    }

    private static func fileName(_ url: String) -> String {
        url.split(separator: "/").last.map(String.init) ?? url
    }
}
