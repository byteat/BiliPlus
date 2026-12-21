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

struct ActionResponse: Decodable {
    let code: Int
    let message: String?
}

struct SpiData: Decodable {
    let buvid3: String?
    let buvid4: String?
    private enum CodingKeys: String, CodingKey {
        case buvid3 = "b_3"
        case buvid4 = "b_4"
    }
}

/// 搜索接口返回的视频结构与常规接口不同，单独解码后归一化为 Video
struct SearchVideo: Decodable {
    let bvid: String?
    let aid: Int?
    let mid: Int?
    let title: String?
    let pic: String?
    let author: String?
    let play: Int?
    let videoReview: Int?
    let review: Int?
    let duration: String?
    let pubdate: Int?

    private enum CodingKeys: String, CodingKey {
        case bvid, aid, mid, title, pic, author, play, review, pubdate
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
            uploader: Uploader(id: mid ?? 0, name: author ?? ""),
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
struct UploadedDynamicImage: Hashable {
    let url: String
    let width: Int
    let height: Int
    let size: Double
}

private struct UploadBFSData: Decodable {
    let imageURL: String?
    let imageWidth: Int?
    let imageHeight: Int?
    let imageSize: Double?
    private enum CodingKeys: String, CodingKey {
        case imageURL = "image_url"
        case imageWidth = "image_width"
        case imageHeight = "image_height"
        case imageSize = "img_size"
    }
}

final class APIClient {
    static let shared = APIClient()

    private let session: URLSession = {
        let defaults = UserDefaults.standard
        let config = URLSessionConfiguration.default
        let cacheMB = max(defaults.object(forKey: "maxCacheSizeMB") as? Int ?? 512, 128)
        config.urlCache = URLCache(
            memoryCapacity: 32 * 1024 * 1024,
            diskCapacity: cacheMB * 1024 * 1024,
            diskPath: nil
        )
        let proxyHost = defaults.string(forKey: "proxyHost") ?? ""
        if !proxyHost.isEmpty {
            let parts = proxyHost.split(separator: ":")
            if let host = parts.first, !host.isEmpty {
                let port = parts.count > 1 ? (Int(parts[1]) ?? 7890) : 7890
                config.connectionProxyDictionary = [
                    "HTTPEnable": 1,
                    "HTTPProxy": String(host),
                    "HTTPPort": port,
                    "HTTPSEnable": 1,
                    "HTTPSProxy": String(host),
                    "HTTPSPort": port,
                ]
            }
        }
        return URLSession(configuration: config)
    }()
    private let decoder: JSONDecoder = JSONDecoder()

    private func dataWithRetry(for request: URLRequest) async throws -> (Data, URLResponse) {
        let defaults = UserDefaults.standard
        let retries = max(0, min(defaults.object(forKey: "retryCount") as? Int ?? 2, 10))
        let interval = max(0, min(defaults.object(forKey: "retryInterval") as? Int ?? 1, 10))
        var lastError: Error?
        for attempt in 0...retries {
            if Task.isCancelled { throw CancellationError() }
            do {
                let (data, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse,
                   (http.statusCode == 412 || (500..<600).contains(http.statusCode)),
                   attempt < retries {
                    lastError = APIError.badStatus(http.statusCode)
                } else {
                    return (data, response)
                }
            } catch {
                if Task.isCancelled || error is CancellationError { throw CancellationError() }
                lastError = error
            }
            if attempt < retries, interval > 0 {
                if Task.isCancelled { throw CancellationError() }
                try? await Task.sleep(for: .seconds(interval * (attempt + 1)))
            }
        }
        throw lastError ?? APIError.badStatus(0)
    }

    private var cachedMixinKey: String?
    private var cachedMixinKeyDate: Date?

    private static let userAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 27_0 like Mac OS X) AppleWebKit/605.1.15 BiliPlus/1.2"

    private static let buvid3Key = "biliplus.buvid3"
    private static let buvid4Key = "biliplus.buvid4"
    private static let nutKey = "biliplus.b_nut"

    private var deviceCookie: String?

    /// 设备 buvid3（App 推荐接口的 `buvid` 请求头使用），由 ensureDeviceCookie 写入。
    static var deviceBuvid: String {
        UserDefaults.standard.string(forKey: buvid3Key) ?? ""
    }

    /// 匿名访问与播放器请求共用的设备 Cookie（buvid3/buvid4/b_nut）。
    static var deviceCookieHeader: String {
        let defaults = UserDefaults.standard
        guard let b3 = defaults.string(forKey: buvid3Key), !b3.isEmpty else { return "" }
        let b4 = defaults.string(forKey: buvid4Key) ?? ""
        var nut = defaults.double(forKey: nutKey)
        if nut <= 0 {
            nut = Date().timeIntervalSince1970
            defaults.set(nut, forKey: nutKey)
        }
        return "buvid3=\(b3); buvid4=\(b4); CURRENT_FNVAL=4048; b_nut=\(Int(nut))"
    }

    /// AVURLAsset / 下载器使用的请求头，包含设备 Cookie 与 UA/Referer。
    static var playbackHeaders: [String: String] {
        var headers: [String: String] = [
            "User-Agent": userAgent,
            "Referer": "https://www.bilibili.com/",
            "Origin": "https://www.bilibili.com",
        ]
        let device = deviceCookieHeader
        if !device.isEmpty { headers["Cookie"] = device }
        return headers
    }

    private func makeRequest(
        _ path: String,
        query: [String: String],
        host: String,
        signed: Bool,
        bootstrapDevice: Bool,
        referer: String? = nil,
        origin: String? = nil,
        userAgent: String? = nil,
        extraHeaders: [String: String] = [:]
    ) async throws -> URLRequest {
        var finalQuery = query
        if signed {
            let key = try await mixinKey()
            finalQuery = WbiSigner.sign(query, mixinKey: key)
        }

        let url: URL
        if signed {
            // WBI 签名按 canonicalQuery 计算，实际请求必须使用同一份编码后的查询串，否则含 JSON/符号的参数会验签失败
            let canonical = WbiSigner.canonicalQuery(finalQuery)
            guard let signedURL = URL(string: host + path + (canonical.isEmpty ? "" : "?" + canonical)) else {
                throw APIError.badStatus(0)
            }
            url = signedURL
        } else {
            guard var components = URLComponents(string: host + path) else {
                throw APIError.badStatus(0)
            }
            components.queryItems = finalQuery.map { URLQueryItem(name: $0.key, value: $0.value) }
            guard let signedURL = components.url else { throw APIError.badStatus(0) }
            url = signedURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue(userAgent ?? Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(referer ?? "https://www.bilibili.com", forHTTPHeaderField: "Referer")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
        request.setValue(origin ?? "https://www.bilibili.com", forHTTPHeaderField: "Origin")
        for (key, value) in extraHeaders {
            request.setValue(value, forHTTPHeaderField: key)
        }
        if bootstrapDevice {
            let device = await ensureDeviceCookie()
            var combined = device
            if let loginCookie = CredentialStore.current?.cookie {
                combined = combined.isEmpty ? loginCookie : combined + "; " + loginCookie
            }
            if !combined.isEmpty { request.setValue(combined, forHTTPHeaderField: "Cookie") }
        } else if let loginCookie = CredentialStore.current?.cookie {
            request.setValue(loginCookie, forHTTPHeaderField: "Cookie")
        }
        return request
    }

    func envelope<T: Decodable>(
        _ path: String,
        query: [String: String] = [:],
        host: String = "https://api.bilibili.com",
        signed: Bool = false,
        bootstrapDevice: Bool = true,
        referer: String? = nil,
        origin: String? = nil,
        userAgent: String? = nil,
        extraHeaders: [String: String] = [:],
        as type: T.Type
    ) async throws -> APIEnvelope<T> {
        let (envelope, _) = try await envelopeWithResponse(
            path,
            query: query,
            host: host,
            signed: signed,
            bootstrapDevice: bootstrapDevice,
            referer: referer,
            origin: origin,
            userAgent: userAgent,
            extraHeaders: extraHeaders,
            as: type
        )
        return envelope
    }

    func envelopeWithResponse<T: Decodable>(
        _ path: String,
        query: [String: String] = [:],
        host: String = "https://api.bilibili.com",
        signed: Bool = false,
        bootstrapDevice: Bool = true,
        referer: String? = nil,
        origin: String? = nil,
        userAgent: String? = nil,
        extraHeaders: [String: String] = [:],
        as type: T.Type
    ) async throws -> (APIEnvelope<T>, HTTPURLResponse) {
        let request = try await makeRequest(
            path,
            query: query,
            host: host,
            signed: signed,
            bootstrapDevice: bootstrapDevice,
            referer: referer,
            origin: origin,
            userAgent: userAgent,
            extraHeaders: extraHeaders
        )
        let (data, response) = try await dataWithRetry(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        do {
            let decoded = try decoder.decode(APIEnvelope<T>.self, from: data)
            return (decoded, http)
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }

    /// 获取二进制响应（弹幕分段 seg.so 等非 JSON 接口）。
    func getData(
        _ path: String,
        query: [String: String] = [:],
        host: String = "https://api.bilibili.com",
        signed: Bool = false,
        bootstrapDevice: Bool = true,
        referer: String? = nil
    ) async throws -> Data {
        let request = try await makeRequest(
            path,
            query: query,
            host: host,
            signed: signed,
            bootstrapDevice: bootstrapDevice,
            referer: referer
        )
        let (data, response) = try await dataWithRetry(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return data
    }

    /// 带登录 Cookie 与 csrf 的表单 POST（点赞/投币/收藏/关注/评论等）。
    func postForm(
        _ path: String,
        form: [String: String],
        requiresCSRF: Bool = true,
        host: String = "https://api.bilibili.com",
        query: [String: String] = [:],
        referer: String? = nil,
        origin: String? = nil
    ) async throws -> ActionResponse {
        guard let credential = CredentialStore.current else {
            throw APIError.badStatus(401)
        }
        var body = form
        if requiresCSRF { body["csrf"] = credential.biliJCT }

        guard var url = URL(string: host + path) else {
            throw APIError.badStatus(0)
        }
        // 部分接口（如动态点赞）要求 csrf 在 URL query 上，这里允许调用方附加查询参数
        if !query.isEmpty, var urlComponents = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            urlComponents.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
            if let withQuery = urlComponents.url { url = withQuery }
        }
        var components = URLComponents()
        components.queryItems = body.map { URLQueryItem(name: $0.key, value: $0.value) }

        let device = await ensureDeviceCookie()
        let cookie = device.isEmpty ? credential.cookie : device + "; " + credential.cookie

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(referer ?? "https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        request.setValue(origin ?? "https://www.bilibili.com", forHTTPHeaderField: "Origin")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.setValue(cookie, forHTTPHeaderField: "Cookie")
        request.httpBody = Data((components.percentEncodedQuery ?? "").utf8)

        let (data, response) = try await dataWithRetry(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        do {
            return try decoder.decode(ActionResponse.self, from: data)
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }

    /// 未登录也可调用的表单 POST（短信验证码发送 / 短信登录），返回原始数据与响应头以便读取 Set-Cookie。
    func postGuestFormData(
        _ path: String,
        form: [String: String],
        host: String = "https://passport.bilibili.com"
    ) async throws -> (Data, HTTPURLResponse) {
        guard let url = URL(string: host + path) else { throw APIError.badStatus(0) }
        var components = URLComponents()
        components.queryItems = form.map { URLQueryItem(name: $0.key, value: $0.value) }
        let device = await ensureDeviceCookie()
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        request.setValue("https://www.bilibili.com", forHTTPHeaderField: "Origin")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        if !device.isEmpty { request.setValue(device, forHTTPHeaderField: "Cookie") }
        request.httpBody = Data((components.percentEncodedQuery ?? "").utf8)
        let (data, response) = try await dataWithRetry(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return (data, http)
    }

    /// 带登录 Cookie 的 JSON POST（如动态投票 `/x/vote/do_vote`）。
    func postJSON(
        _ path: String,
        body: [String: Any],
        query: [String: String] = [:],
        host: String = "https://api.bilibili.com",
        referer: String? = nil,
        origin: String? = nil
    ) async throws -> ActionResponse {
        guard let credential = CredentialStore.current else {
            throw APIError.badStatus(401)
        }
        guard var components = URLComponents(string: host + path) else {
            throw APIError.badStatus(0)
        }
        var items = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        if items.first(where: { $0.name == "csrf" }) == nil {
            items.append(URLQueryItem(name: "csrf", value: credential.biliJCT))
        }
        components.queryItems = items
        guard let url = components.url else { throw APIError.badStatus(0) }
        let device = await ensureDeviceCookie()
        let cookie = device.isEmpty ? credential.cookie : device + "; " + credential.cookie
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(referer ?? "https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        request.setValue(origin ?? "https://www.bilibili.com", forHTTPHeaderField: "Origin")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.setValue(cookie, forHTTPHeaderField: "Cookie")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await dataWithRetry(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return try decoder.decode(ActionResponse.self, from: data)
    }

    /// 动态图片上传（multipart POST `/x/dynamic/feed/draw/upload_bfs`，category=daily，biz=new_dyn）。
    func uploadDynamicImage(data: Data, filename: String = "image.jpg") async throws -> UploadedDynamicImage {
        guard let credential = CredentialStore.current else {
            throw APIError.badStatus(401)
        }
        let boundary = "BiliPlusBoundary-\(UUID().uuidString)"
        var body = Data()
        func appendField(_ name: String, _ value: String) {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }
        appendField("csrf", credential.biliJCT)
        appendField("category", "daily")
        appendField("biz", "new_dyn")
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file_up\"; filename=\"\(filename)\"\r\n".utf8))
        body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        guard let url = URL(string: "https://api.bilibili.com/x/dynamic/feed/draw/upload_bfs") else {
            throw APIError.badStatus(0)
        }
        let device = await ensureDeviceCookie()
        let cookie = device.isEmpty ? credential.cookie : device + "; " + credential.cookie
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        request.setValue("https://www.bilibili.com", forHTTPHeaderField: "Origin")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue(cookie, forHTTPHeaderField: "Cookie")
        request.httpBody = body
        let (responseData, response) = try await dataWithRetry(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        let envelope = try decoder.decode(APIEnvelope<UploadBFSData>.self, from: responseData)
        guard envelope.code == 0, let payload = envelope.data, let imageURL = payload.imageURL, !imageURL.isEmpty else {
            throw APIError.badStatus(envelope.code)
        }
        return UploadedDynamicImage(
            url: imageURL.hasPrefix("http") ? imageURL : "https:" + imageURL,
            width: payload.imageWidth ?? 0,
            height: payload.imageHeight ?? 0,
            size: payload.imageSize ?? Double(data.count)
        )
    }

    // MARK: - 设备标识

    private func ensureDeviceCookie() async -> String {
        if let deviceCookie, !deviceCookie.isEmpty { return deviceCookie }
        let saved = Self.deviceCookieHeader
        if !saved.isEmpty {
            deviceCookie = saved
            return saved
        }

        // 先写入一个本地随机值作为兜底，再向 B 站换取真实 buvid
        let defaults = UserDefaults.standard
        let fallback3 = UUID().uuidString + "infoc"
        let fallback4 = UUID().uuidString + "infoc"
        defaults.set(fallback3, forKey: Self.buvid3Key)
        defaults.set(fallback4, forKey: Self.buvid4Key)
        defaults.set(Date().timeIntervalSince1970, forKey: Self.nutKey)
        deviceCookie = Self.deviceCookieHeader

        do {
            let spi = try await envelope(
                "/x/frontend/finger/spi",
                bootstrapDevice: false,
                as: SpiData.self
            )
            if let b3 = spi.data?.buvid3, !b3.isEmpty {
                defaults.set(b3, forKey: Self.buvid3Key)
                defaults.set(spi.data?.buvid4 ?? "", forKey: Self.buvid4Key)
                deviceCookie = Self.deviceCookieHeader
            }
        } catch {
            // 保留随机兜底值
        }
        return deviceCookie ?? Self.deviceCookieHeader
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
