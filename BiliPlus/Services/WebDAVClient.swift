import Foundation
import Security

/// WebDAV 备份配置（对应上游「WebDAV 设置」：地址 / 用户 / 密码 / 目录）。
/// 地址、用户名、目录存 UserDefaults；密码与用户名一起编码进钥匙串条目，不进 UserDefaults、不写日志。
struct WebDAVConfig: Codable, Equatable {
    var serverURL: String = ""
    var username: String = ""
    var password: String = ""
    var directory: String = "BiliPlus"

    var isConfigured: Bool {
        !serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var normalizedDirectory: String {
        var dir = directory.trimmingCharacters(in: .whitespacesAndNewlines)
        while dir.hasPrefix("/") { dir.removeFirst() }
        while dir.hasSuffix("/") { dir.removeLast() }
        return dir.isEmpty ? "BiliPlus" : dir
    }
}

/// 只读配置的持久化：UserDefaults 存非敏感字段，钥匙串存完整 JSON（含密码）。
enum WebDAVConfigStore {
    private static let service = "com.biliplus.webdav"
    private static let account = "config"
    private static let defaultsKey = "biliplus.webdav.public"

    static var current: WebDAVConfig {
        load()
    }

    static func load() -> WebDAVConfig {
        var config = WebDAVConfig()
        if let data = readKeychain(),
           let decoded = try? JSONDecoder().decode(WebDAVConfig.self, from: data) {
            config = decoded
        }
        if let publicData = UserDefaults.standard.data(forKey: defaultsKey),
           let publicPart = try? JSONDecoder().decode(WebDAVConfig.self, from: publicData),
           publicPart.serverURL.isEmpty == false {
            // 钥匙串不可用时至少能回填地址/用户名/目录（密码留空）
            if config.serverURL.isEmpty {
                config.serverURL = publicPart.serverURL
                config.username = publicPart.username
                config.directory = publicPart.directory
            }
        }
        return config
    }

    @discardableResult
    static func save(_ config: WebDAVConfig) -> Bool {
        let sanitized = WebDAVConfig(
            serverURL: config.serverURL.trimmingCharacters(in: .whitespacesAndNewlines),
            username: config.username.trimmingCharacters(in: .whitespacesAndNewlines),
            password: config.password,
            directory: config.normalizedDirectory
        )
        // 非敏感部分存 UserDefaults 方便回填；密码只进钥匙串
        var publicPart = sanitized
        publicPart.password = ""
        if let publicData = try? JSONEncoder().encode(publicPart) {
            UserDefaults.standard.set(publicData, forKey: defaultsKey)
        }
        let ok = writeKeychain((try? JSONEncoder().encode(sanitized)) ?? Data())
        NSLog("%@", "[WebDAV] config saved url=\(sanitized.serverURL) user=\(sanitized.username.isEmpty ? "(none)" : "(set)") directory=\(sanitized.normalizedDirectory) hasPassword=\(!sanitized.password.isEmpty) keychain=\(ok)")
        return ok
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: defaultsKey)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }

    private static func writeKeychain(_ data: Data) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
        }
        NSLog("%@", "[WebDAV] keychain update failed status=\(updateStatus)")
        return false
    }

    private static func readKeychain() -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }
}

enum WebDAVError: LocalizedError {
    case invalidConfig
    case http(String, Int)
    case network(String)
    case badData

    var errorDescription: String? {
        switch self {
        case .invalidConfig: return "请先填写 WebDAV 地址（http:// 或 https://）"
        case .http(let stage, let status): return "服务器返回 HTTP \(status)（\(stage)）"
        case .network(let message): return message
        case .badData: return "服务器返回的不是有效的备份文件"
        }
    }
}

/// 真实 WebDAV 客户端：MKCOL 建目录、PUT 上传、GET 下载；Basic 认证；日志只记录方法、路径和状态码。
struct WebDAVClient {
    let config: WebDAVConfig
    /// 上游文件名规则：piliplus_settings_<platform>.json；本 App 用 biliplus_settings_ios.json
    static let backupFileName = "biliplus_settings_ios.json"
    static let backupFormat = "biliplus.settings.v1"

    init(config: WebDAVConfig) {
        self.config = config
    }

    /// 把 serverURL + 目录 + 文件名拼成合法 URL（目录逐段百分号编码）
    private func url(forFile fileName: String? = nil, directory dir: String? = nil) throws -> URL {
        var base = config.serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard let baseURL = URL(string: base), let scheme = baseURL.scheme?.lowercased(),
              scheme == "http" || scheme == "https", baseURL.host != nil else {
            throw WebDAVError.invalidConfig
        }
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        var path = components?.path ?? ""
        if !path.hasPrefix("/") { path = "/" + path }
        // 规范化：去掉尾部斜杠（base URL 以 "/" 结尾时曾拼出 //BiliPlus），空路径视为根
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        if path == "/" { path = "" }
        if dir != nil || fileName != nil {
            let segments = dir ?? config.normalizedDirectory
            for segment in segments.split(separator: "/") {
                path += "/" + segment.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
            }
        }
        if let fileName {
            path += "/" + fileName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
        }
        components?.path = path
        guard let result = components?.url else { throw WebDAVError.invalidConfig }
        return result
    }

    private func makeRequest(method: String, url: URL, body: Data? = nil, contentType: String? = nil) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 15
        request.setValue("BiliPlus-iOS/1.2", forHTTPHeaderField: "User-Agent")
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        if let contentType { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        if !config.username.isEmpty || !config.password.isEmpty {
            let pair = "\(config.username):\(config.password)"
            request.setValue("Basic " + Data(pair.utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body
        return request
    }

    private func send(_ request: URLRequest, stage: String, allow: Set<Int> = []) async throws -> (Data, Int) {
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw WebDAVError.network("无 HTTP 响应") }
            let path = request.url?.path ?? ""
            NSLog("%@", "[WebDAV] \(request.httpMethod ?? "") \(path) stage=\(stage) status=\(http.statusCode) bytes=\(data.count)")
            if allow.contains(http.statusCode) { return (data, http.statusCode) }
            if (200...299).contains(http.statusCode) { return (data, http.statusCode) }
            throw WebDAVError.http(stage, http.statusCode)
        } catch let error as WebDAVError {
            throw error
        } catch {
            NSLog("%@", "[WebDAV] \(request.httpMethod ?? "") \(request.url?.path ?? "") stage=\(stage) error=\(error.localizedDescription)")
            throw WebDAVError.network("无法连接 WebDAV 服务器：\(error.localizedDescription)")
        }
    }

    /// 逐级 MKCOL 创建目录（已存在返回 405/301 视为成功）
    func ensureDirectory() async throws {
        let segments = config.normalizedDirectory.split(separator: "/")
        var built = ""
        for segment in segments {
            built += (built.isEmpty ? "" : "/") + String(segment)
            let dirURL = try url(forFile: nil, directory: built)
            let request = makeRequest(method: "MKCOL", url: dirURL)
            _ = try await send(request, stage: "MKCOL", allow: [405, 301])
        }
    }

    /// 连接测试：建目录并对目录做 PROPFIND（Depth: 0）
    func testConnection() async throws -> String {
        try await ensureDirectory()
        let dirURL = try url(forFile: nil, directory: config.normalizedDirectory)
        var request = makeRequest(method: "PROPFIND", url: dirURL)
        request.setValue("0", forHTTPHeaderField: "Depth")
        request.setValue("application/xml; charset=utf-8", forHTTPHeaderField: "Content-Type")
        let (_, status) = try await send(request, stage: "PROPFIND", allow: [207, 200])
        return "连接成功（HTTP \(status)），目录 /\(config.normalizedDirectory) 可用"
    }

    func uploadSettingsBackup(_ data: Data) async throws {
        try await ensureDirectory()
        let fileURL = try url(forFile: Self.backupFileName)
        let request = makeRequest(method: "PUT", url: fileURL, body: data, contentType: "application/json; charset=utf-8")
        let (_, status) = try await send(request, stage: "PUT")
        NSLog("%@", "[WebDAV] backup uploaded bytes=\(data.count) status=\(status)")
    }

    func downloadSettingsBackup() async throws -> Data {
        let fileURL = try url(forFile: Self.backupFileName)
        let request = makeRequest(method: "GET", url: fileURL)
        let (data, _) = try await send(request, stage: "GET")
        return data
    }
}

/// 设置备份的导出 / 恢复（与 WebDAV 解耦，方便单测）。
enum SettingsBackupError: LocalizedError {
    case invalidFormat

    var errorDescription: String? {
        switch self {
        case .invalidFormat: return "备份文件格式不正确（需要 \(WebDAVClient.backupFormat)）"
        }
    }
}
