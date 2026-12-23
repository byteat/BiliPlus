import SwiftUI
import UIKit

/// 统一的远程图片加载：修正 B 站接口返回的 `//i0.hdslb.com/...` 协议相对地址，
/// 自动升级为 HTTPS，并附带 Referer，使用内存/磁盘缓存避免列表滚动时反复请求。
@MainActor
final class RemoteImageLoader {
    static let shared = RemoteImageLoader()

    private let cache = NSCache<NSURL, UIImage>()
    private let session: URLSession
    /// 同一 URL 的并发请求合并为一次，预取与卡片渲染同时命中时不重复下载
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.urlCache = URLCache(
            memoryCapacity: 32 * 1024 * 1024,
            diskCapacity: 128 * 1024 * 1024
        )
        configuration.timeoutIntervalForRequest = 12
        session = URLSession(configuration: configuration)
        cache.countLimit = 600
    }

    static func resolvedURL(from raw: String) -> URL? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.hasPrefix("//") {
            text = "https:" + text
        } else if text.hasPrefix("http://") {
            text = "https://" + text.dropFirst("http://".count)
        }
        return URL(string: text)
    }

    func clearCache() {
        cache.removeAllObjects()
        URLCache.shared.removeAllCachedResponses()
    }

    /// 仅同步读取内存缓存，用于 View 初始化时直接显示已预取的图片，避免占位图闪一下
    func cachedImage(for raw: String) -> UIImage? {
        guard let url = Self.resolvedURL(from: raw) else { return nil }
        return cache.object(forKey: url as NSURL)
    }

    func image(for raw: String) async -> UIImage? {
        guard let url = Self.resolvedURL(from: raw) else { return nil }
        let key = url as NSURL
        if let cached = cache.object(forKey: key) {
            return cached
        }
        if let running = inFlight[url] {
            return await running.value
        }
        // 下载与解码放到脱离 MainActor 的后台任务：之前 Task 继承 @MainActor，
        // 列表/动态页滚动时大量网络回调与 UIImage(data:) 解码在主线程执行，造成明显掉帧。
        let task = Task.detached(priority: .userInitiated) { [session] () -> UIImage? in
            var request = URLRequest(url: url)
            request.setValue("https://www.bilibili.com", forHTTPHeaderField: "Referer")
            request.setValue(
                "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 BiliPlus/1.0",
                forHTTPHeaderField: "User-Agent"
            )
            request.setValue("image/webp,image/apng,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")

            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode)
                else { return nil }
                // 下载与解码都在后台线程：preparingForDisplay() 提前把压缩图解码成位图，
                // 避免 SwiftUI 首次渲染 Image(uiImage:) 时在主线程解码导致滚动掉帧。
                return UIImage(data: data)?.preparingForDisplay()
            } catch {
                return nil
            }
        }
        inFlight[url] = task
        let result = await task.value
        inFlight[url] = nil
        if let result {
            cache.setObject(result, forKey: key)
        }
        return result
    }

    /// 分批预取图片到内存缓存（每批 6 个并发），供切换分段前等待，保证新内容整块同步出现
    func prefetch(_ urls: [String]) async {
        let unique = Array(Set(urls.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }))
        guard !unique.isEmpty else { return }
        let batchSize = 4
        var index = 0
        while index < unique.count {
            let batch = Array(unique[index..<min(index + batchSize, unique.count)])
            await withTaskGroup(of: Void.self) { group in
                for raw in batch {
                    group.addTask { @MainActor in
                        _ = await RemoteImageLoader.shared.image(for: raw)
                    }
                }
            }
            index += batchSize
        }
    }
}
