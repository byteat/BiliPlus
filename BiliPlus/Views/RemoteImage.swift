import SwiftUI
import UIKit

/// 统一的远程图片加载：修正 B 站接口返回的 `//i0.hdslb.com/...` 协议相对地址，
/// 自动升级为 HTTPS，并附带 Referer，使用内存/磁盘缓存避免列表滚动时反复请求。
@MainActor
final class RemoteImageLoader {
    static let shared = RemoteImageLoader()

    private let cache = NSCache<NSURL, UIImage>()
    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.urlCache = URLCache(
            memoryCapacity: 32 * 1024 * 1024,
            diskCapacity: 128 * 1024 * 1024
        )
        configuration.timeoutIntervalForRequest = 12
        session = URLSession(configuration: configuration)
        cache.countLimit = 300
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

    func image(for raw: String) async -> UIImage? {
        guard let url = Self.resolvedURL(from: raw) else { return nil }
        let key = url as NSURL
        if let cached = cache.object(forKey: key) {
            return cached
        }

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
                  (200..<300).contains(http.statusCode),
                  let decoded = UIImage(data: data)
            else { return nil }
            cache.setObject(decoded, forKey: key)
            return decoded
        } catch {
            return nil
        }
    }
}
