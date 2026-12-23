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

// MARK: - 完整备份（全部设置 + 全部账号登录凭据）

enum BiliBackupError: LocalizedError {
    case invalidFormat
    case invalidAccounts
    case credentialWriteFailed
    case invalidWallpaper
    case wallpaperWriteFailed

    var errorDescription: String? {
        switch self {
        case .invalidFormat:
            return "备份文件格式不正确或已损坏（支持 \(BiliBackupService.fullFormat) 与旧版 \(WebDAVClient.backupFormat)）"
        case .invalidAccounts:
            return "备份中的账号登录信息无法解析，未修改当前数据"
        case .credentialWriteFailed:
            return "账号凭据写入钥匙串失败，未修改当前设置与账号"
        case .invalidWallpaper:
            return "备份中的自定义壁纸图片无效或超出大小上限，未修改当前数据"
        case .wallpaperWriteFailed:
            return "自定义壁纸图片写入失败，请检查设备存储空间后重试"
        }
    }
}

struct BiliBackupPreview {
    let format: String
    let settingsCount: Int
    let accountCount: Int
    let activeMid: Int?
    let isLegacy: Bool
    let hasWallpaper: Bool
    let wallpaperBytes: Int
}

struct BiliBackupRestoreResult {
    let isLegacy: Bool
    let settingsApplied: Int
    let accountsRestored: Int
    let activeMid: Int?
    let wallpaperRestored: Bool
}

/// 完整备份服务：导出全部设置（SettingsStore.backupKeys，与 save() 105 项一一对应）+
/// 全部已保存账号凭据及当前激活账号 + 自定义壁纸图片（Documents/custom-wallpaper.jpg，base64）。
/// 导出文件含明文登录凭据，界面必须提示并确认；
/// 日志只记录数量与格式，不打印任何凭据字段。旧版 `biliplus.settings.v1` 仅设置备份仍可导入。
@MainActor
enum BiliBackupService {
    static let fullFormat = "biliplus.backup.v2"
    static let wallpaperFileName = "custom-wallpaper.jpg"
    /// 自定义壁纸图片上限 20MB；超过时仅跳过图片本体并记录日志，不阻塞其余设置/账号导出
    static let maxWallpaperBytes = 20 * 1024 * 1024

    private enum Payload {
        case legacy(settings: [String: Any])
        case full(settings: [String: Any], accounts: [BiliCredential], activeMID: Int?, wallpaperData: Data?)
    }

    /// 与 SettingsStore.saveCustomWallpaper / customWallpaperURL 写入位置完全一致：Documents/custom-wallpaper.jpg
    static var wallpaperFileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(wallpaperFileName)
    }

    /// 生成完整备份 JSON：settings（全部设置）+ accounts（BiliCredential 全部实际字段）+
    /// activeAccountMid（当前激活账号，未登录为 null）+ customWallpaperBase64（如有合法自定义壁纸）+
    /// format/exportedAt/appVersion。
    static func exportFullBackup() -> Data? {
        guard let legacyData = SettingsStore.shared.exportSettingsBackup(),
              let legacyRoot = try? JSONSerialization.jsonObject(with: legacyData) as? [String: Any],
              let settings = legacyRoot["settings"] as? [String: Any] else { return nil }
        let accounts = CredentialStore.accounts
        let accountObjects: [[String: Any]]
        do {
            let encoded = try JSONEncoder().encode(accounts)
            accountObjects = (try JSONSerialization.jsonObject(with: encoded) as? [[String: Any]]) ?? []
        } catch {
            return nil
        }
        var payload: [String: Any] = [
            "format": fullFormat,
            "exportedAt": ISO8601DateFormatter().string(from: Date()),
            "appVersion": AppVersion.display,
            "settings": settings,
            "accounts": accountObjects,
        ]
        if let active = CredentialStore.current {
            payload["activeAccountMid"] = active.mid
        } else {
            payload["activeAccountMid"] = NSNull()
        }
        // 自定义壁纸本体：只有路径但图片已缺失时不写入字段，不影响其余备份内容
        var wallpaperBytes = 0
        if let wallpaperURL = SettingsStore.shared.customWallpaperURL {
            if let values = try? wallpaperURL.resourceValues(forKeys: [.fileSizeKey]),
               let fileSize = values.fileSize,
               fileSize > 0,
               fileSize <= maxWallpaperBytes,
               let imageData = try? Data(contentsOf: wallpaperURL),
               imageData.count == fileSize,
               imageData.count >= 2,
               imageData[imageData.startIndex] == 0xFF,
               imageData[imageData.startIndex + 1] == 0xD8 {
                payload["customWallpaperBase64"] = imageData.base64EncodedString()
                payload["customWallpaperBytes"] = imageData.count
                wallpaperBytes = imageData.count
            } else {
                NSLog("%@", "[Backup] wallpaper skipped (missing, unreadable, not JPEG or exceeds \(maxWallpaperBytes) bytes)")
            }
        }
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]) else { return nil }
        NSLog("%@", "[Backup] export full format=\(fullFormat) settings=\(settings.count) accounts=\(accountObjects.count) activeMid=\(CredentialStore.current?.mid ?? 0) wallpaperBytes=\(wallpaperBytes) bytes=\(data.count)")
        return data
    }

    private static func parse(_ data: Data) throws -> Payload {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let format = root["format"] as? String else {
            throw BiliBackupError.invalidFormat
        }
        if format == fullFormat {
            guard let settings = root["settings"] as? [String: Any],
                  let rawAccounts = root["accounts"] as? [Any] else {
                throw BiliBackupError.invalidFormat
            }
            let accounts: [BiliCredential]
            do {
                let accountsData = try JSONSerialization.data(withJSONObject: rawAccounts, options: [])
                accounts = try JSONDecoder().decode([BiliCredential].self, from: accountsData)
            } catch {
                throw BiliBackupError.invalidAccounts
            }
            let activeMID = (root["activeAccountMid"] as? NSNumber)?.intValue
            let wallpaperData = try decodeWallpaper(from: root)
            return .full(settings: settings, accounts: accounts, activeMID: activeMID, wallpaperData: wallpaperData)
        } else if format == WebDAVClient.backupFormat {
            guard let settings = root["settings"] as? [String: Any] else {
                throw BiliBackupError.invalidFormat
            }
            return .legacy(settings: settings)
        }
        throw BiliBackupError.invalidFormat
    }

    /// 校验并解码自定义壁纸（可选字段）：限制大小、必须是合法 base64 且为 JPEG（SOI 0xFFD8）
    private static func decodeWallpaper(from root: [String: Any]) throws -> Data? {
        guard let raw = root["customWallpaperBase64"] as? String, !raw.isEmpty else { return nil }
        // base64 字符数上限（防止超大字符串先解码占内存）
        let maxBase64Length = ((maxWallpaperBytes + 2) / 3) * 4 + 8
        guard raw.utf8.count <= maxBase64Length else { throw BiliBackupError.invalidWallpaper }
        guard let data = Data(base64Encoded: raw, options: []),
              !data.isEmpty,
              data.count <= maxWallpaperBytes,
              data.count >= 2,
              data[data.startIndex] == 0xFF,
              data[data.startIndex + 1] == 0xD8 else {
            throw BiliBackupError.invalidWallpaper
        }
        return data
    }

    private static func validSettingsCount(_ settings: [String: Any]) -> Int {
        let allowed = Set(SettingsStore.backupKeys)
        return settings.filter { key, value in
            allowed.contains(key) && (value is String || value is NSNumber || value is [Any])
        }.count
    }

    /// 只解析校验并返回摘要（用于导入前确认弹窗）；不修改当前设置或账号。
    static func preview(_ data: Data) throws -> BiliBackupPreview {
        switch try parse(data) {
        case .legacy(let settings):
            return BiliBackupPreview(
                format: WebDAVClient.backupFormat,
                settingsCount: validSettingsCount(settings),
                accountCount: 0,
                activeMid: nil,
                isLegacy: true,
                hasWallpaper: false,
                wallpaperBytes: 0
            )
        case .full(let settings, let accounts, let activeMID, let wallpaperData):
            return BiliBackupPreview(
                format: fullFormat,
                settingsCount: validSettingsCount(settings),
                accountCount: accounts.filter { $0.mid > 0 }.count,
                activeMid: activeMID,
                isLegacy: false,
                hasWallpaper: wallpaperData != nil,
                wallpaperBytes: wallpaperData?.count ?? 0
            )
        }
    }

    /// 应用备份：完整备份先写回全部账号到钥匙串（失败则不改内存/设置），再应用设置并重载；
    /// 旧版仅设置备份只应用设置，不动当前账号。
    @discardableResult
    static func restore(_ data: Data) throws -> BiliBackupRestoreResult {
        switch try parse(data) {
        case .legacy(let settings):
            let applied = SettingsStore.shared.applySettingsBackupDictionary(settings)
            return BiliBackupRestoreResult(
                isLegacy: true,
                settingsApplied: applied,
                accountsRestored: 0,
                activeMid: CredentialStore.current?.mid,
                wallpaperRestored: false
            )
        case .full(let settings, let accounts, let activeMID, let wallpaperData):
            // 先预检壁纸可写（写临时文件）再动钥匙串，避免磁盘空间不足时只恢复了账号
            var preflightURL: URL?
            if let wallpaperData {
                let directory = wallpaperFileURL.deletingLastPathComponent()
                do {
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    let temp = directory.appendingPathComponent(".custom-wallpaper-restore-\(UUID().uuidString).tmp")
                    try wallpaperData.write(to: temp, options: .atomic)
                    preflightURL = temp
                } catch {
                    throw BiliBackupError.wallpaperWriteFailed
                }
            }
            defer {
                if let preflightURL { try? FileManager.default.removeItem(at: preflightURL) }
            }
            guard CredentialStore.restoreBackup(accounts: accounts, activeMID: activeMID) else {
                throw BiliBackupError.credentialWriteFailed
            }
            var adjustedSettings = settings
            var wallpaperRestored = false
            if let wallpaperData {
                do {
                    try wallpaperData.write(to: wallpaperFileURL, options: .atomic)
                } catch {
                    throw BiliBackupError.wallpaperWriteFailed
                }
                // 无论备份里记录的原路径叫什么，都统一回写到 saveCustomWallpaper 使用的文件名
                adjustedSettings["customWallpaperPath"] = wallpaperFileName
                wallpaperRestored = true
            }
            let applied = SettingsStore.shared.applySettingsBackupDictionary(adjustedSettings)
            NSLog("%@", "[Backup] restored full settings=\(applied) accounts=\(CredentialStore.accounts.count) activeMid=\(CredentialStore.current?.mid ?? 0) wallpaperBytes=\(wallpaperRestored ? wallpaperData?.count ?? 0 : 0)")
            return BiliBackupRestoreResult(
                isLegacy: false,
                settingsApplied: applied,
                accountsRestored: CredentialStore.accounts.count,
                activeMid: CredentialStore.current?.mid,
                wallpaperRestored: wallpaperRestored
            )
        }
    }

    /// 只读诊断：导出完整备份并返回预览摘要（不修改设置、账号或壁纸文件，不打印任何凭据内容）
    static func probeSummary() -> String {
        guard let data = exportFullBackup() else {
            let line = "probe=backup-export-failed"
            NSLog("%@", "[Backup] \(line)")
            return line
        }
        do {
            let p = try preview(data)
            let line = "probe=backup format=\(p.format) settings=\(p.settingsCount) accounts=\(p.accountCount) wallpaper=\(p.hasWallpaper) wallpaperBytes=\(p.wallpaperBytes) totalBytes=\(data.count)"
            NSLog("%@", "[Backup] \(line)")
            return line
        } catch {
            let line = "probe=backup-preview-failed error=\(error.localizedDescription)"
            NSLog("%@", "[Backup] \(line)")
            return line
        }
    }

    /// 仅诊断：导出当前状态后立即还原同一份备份，验证完整恢复链条（不导入外部文件、不打印凭据）
    static func probeRestoreRoundTrip() -> String {
        guard let data = exportFullBackup() else {
            let line = "probe=restore-export-failed"
            NSLog("%@", "[Backup] \(line)")
            return line
        }
        do {
            let result = try restore(data)
            let line = "probe=restore result=ok settings=\(result.settingsApplied) accounts=\(result.accountsRestored) activeMid=\(result.activeMid ?? 0) wallpaper=\(result.wallpaperRestored) bytes=\(data.count)"
            NSLog("%@", "[Backup] \(line)")
            return line
        } catch {
            let line = "probe=restore failed error=\(error.localizedDescription)"
            NSLog("%@", "[Backup] \(line)")
            return line
        }
    }
}
