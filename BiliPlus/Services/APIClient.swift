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

struct NavWbi: Decodable {
    let wbiImg: WbiImg?
    private enum CodingKeys: String, CodingKey { case wbiImg = "wbi_img" }
    struct WbiImg: Decodable {
        let imgUrl: String?
        let subUrl: String?
        private enum CodingKeys: String, CodingKey {
            case imgUrl = "img_url"
            case subUrl = "sub_url"
        }
    }
}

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

@MainActor
final class APIClient {
    static let shared = APIClient()

    private let session: URLSession = .shared
    private let decoder: JSONDecoder = JSONDecoder()

    private var cachedMixinKey: String?
    private var cachedMixinKeyDate: Date?

    private static let userAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 27_0 like Mac OS X) AppleWebKit/605.1.15 BiliPlus/1.2"
    static let playbackHeaders: [String: String] = [
        "User-Agent": userAgent,
        "Referer": "https://www.bilibili.com/",
        "Origin": "https://www.bilibili.com",
    ]

    func envelope<T: Decodable>(
        _ path: String,
        query: [String: String] = [:],
        host: String = "https://api.bilibili.com",
        signed: Bool = false,
        as type: T.Type
    ) async throws -> APIEnvelope<T> {
        var finalQuery = query
        if signed {
            let key = try await mixinKey()
            finalQuery = WbiSigner.sign(query, mixinKey: key)
        }

        guard var components = URLComponents(string: host + path) else {
            throw APIError.badStatus(0)
        }
        components.queryItems = finalQuery.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components.url else { throw APIError.badStatus(0) }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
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

    // MARK: - WBI 密钥（按天缓存）

    private func mixinKey() async throws -> String {
        if let cachedMixinKey, let cachedMixinKeyDate,
           Calendar.current.isDateInToday(cachedMixinKeyDate) {
            return cachedMixinKey
        }
        let nav = try await envelope("/x/web-interface/nav", as: NavWbi.self)
        guard let imageURL = nav.data?.wbiImg?.imgUrl,
              let subURL = nav.data?.wbiImg?.subUrl else {
            throw APIError.decoding("无法获取 WBI 签名密钥")
        }
        let imgKey = Self.keyFromURL(imageURL)
        let subKey = Self.keyFromURL(subURL)
        let key = WbiSigner.mixinKey(imgKey: imgKey, subKey: subKey)
        guard !key.isEmpty else { throw APIError.decoding("WBI 密钥无效") }
        cachedMixinKey = key
        cachedMixinKeyDate = Date()
        return key
    }

    private static func keyFromURL(_ raw: String) -> String {
        guard let last = raw.split(separator: "/").last else { return "" }
        return String(last.split(separator: ".").first ?? last)
    }
}
