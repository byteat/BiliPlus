import Foundation

enum APIError: LocalizedError {
    case badStatus(Int)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .badStatus(let code): return "网络请求失败（HTTP \(code)）"
        case .decoding(let detail): return "数据解析失败：\(detail)"
        }
    }
}

/// B 站公开接口通用响应包
struct APIEnvelope<T: Decodable>: Decodable {
    let code: Int
    let message: String?
    let data: T?
}

struct PopularList: Decodable { let list: [Video]? }
struct RecommendList: Decodable { let item: [Video]? }
struct ReplyList: Decodable { let replies: [Comment]? }

/// 搜索接口返回的视频结构与常规接口不同，单独解码后归一化为 Video
struct SearchVideo: Decodable {
    let bvid: String?
    let aid: Int?
    let title: String?
    let pic: String?
    let author: String?
    let play: Int?
    let videoReview: Int?
    let review: Int?
    let duration: String?
    let pubdate: Int?

    private enum CodingKeys: String, CodingKey {
        case bvid, aid, title, pic, author, play, review, pubdate
        case videoReview = "video_review"
        case duration
    }

    var asVideo: Video {
        Video(
            bvid: bvid ?? "",
            aid: aid ?? 0,
            title: (title ?? "").strippingBiliHTML,
            coverURL: pic ?? "",
            duration: Self.seconds(from: duration ?? ""),
            publishedAt: pubdate.map { Date(timeIntervalSince1970: TimeInterval($0)) },
            uploader: Uploader(name: author ?? ""),
            stats: VideoStats(
                view: play ?? 0,
                danmaku: videoReview ?? 0,
                reply: review ?? 0
            )
        )
    }

    private static func seconds(from text: String) -> Int {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        guard !parts.isEmpty else { return 0 }
        return parts.reduce(0) { $0 * 60 + $1 }
    }
}

final class APIClient {
    static let shared = APIClient()

    private let session: URLSession = .shared
    private let decoder: JSONDecoder = JSONDecoder()

    func envelope<T: Decodable>(
        _ path: String,
        query: [String: String] = [:],
        host: String = "https://api.bilibili.com",
        as type: T.Type
    ) async throws -> APIEnvelope<T> {
        guard var components = URLComponents(string: host + path) else {
            throw APIError.badStatus(0)
        }
        components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components.url else { throw APIError.badStatus(0) }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 MiniBiliGlass/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com", forHTTPHeaderField: "Referer")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        if let cookie = CredentialStore.current?.cookie {
            request.setValue(cookie, forHTTPHeaderField: "Cookie")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        do {
            return try decoder.decode(APIEnvelope<T>.self, from: data)
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }
}
