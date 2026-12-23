import Foundation
import Security

/// 登录凭证只保存在系统钥匙串中，App 不上传任何数据到自有服务器。
/// 多账号：每个账号在钥匙串中按 `account-<mid>` 独立存储，`active` 记录当前账号。
enum CredentialStore {
    private static let service = "com.biliplus.credential"
    private static let legacyAccount = "primary"
    private static let activeKey = "biliplus.activeAccountMid"
    private static let midsKey = "biliplus.accountMids"

    // 私有存储：只由 bootstrap / save / remove 等内部路径读写，避免在 bootstrap 闭包内递归访问 computed 属性
    private static var _current: BiliCredential?
    private static var _accounts: [BiliCredential] = []

    /// 任何读取都会先确保 bootstrap 已执行（冷启动时 AccountStore.init / isSignedIn 直接读 current 也能拿到钥匙串里的凭证）
    static var current: BiliCredential? {
        ensureBootstrapped()
        return _current
    }

    static var accounts: [BiliCredential] {
        ensureBootstrapped()
        return _accounts
    }

    private static let bootstrap: Void = {
        let defaults = UserDefaults.standard
        var mids = defaults.array(forKey: midsKey) as? [Int] ?? []
        // 旧版本单账号凭证迁移到 account-<mid>
        if mids.isEmpty, let legacyData = read(account: legacyAccount),
           let legacy = try? JSONDecoder().decode(BiliCredential.self, from: legacyData) {
            if let encoded = try? JSONEncoder().encode(legacy) {
                _ = write(encoded, account: "account-\(legacy.mid)")
            }
            mids = [legacy.mid]
            defaults.set(mids, forKey: midsKey)
            defaults.set(legacy.mid, forKey: activeKey)
            delete(account: legacyAccount)
        }
        var loaded: [BiliCredential] = []
        for mid in mids {
            if let data = read(account: "account-\(mid)"),
               let credential = try? JSONDecoder().decode(BiliCredential.self, from: data) {
                loaded.append(credential)
            }
        }
        _accounts = loaded
        let activeMID = defaults.integer(forKey: activeKey)
        if let match = loaded.first(where: { $0.mid == activeMID }) {
            _current = match
        } else {
            _current = loaded.first
            if let first = loaded.first { defaults.set(first.mid, forKey: activeKey) }
        }
        log("bootstrap loaded accounts=\(loaded.count) currentMid=\(_current?.mid ?? 0) activeAccountMid=\(activeMID)")
    }()

    /// internal：冷启动入口（AccountStore.init / AppDelegate 探针）可显式调用；重复调用只会执行一次 bootstrap。
    static func ensureBootstrapped() {
        _ = bootstrap
    }

    /// 保存账号凭证到钥匙串。写入失败时不更新内存态与账号列表，返回 false 供调用方提示用户。
    @discardableResult
    static func save(_ credential: BiliCredential) -> Bool {
        ensureBootstrapped()
        guard let data = try? JSONEncoder().encode(credential) else { return false }
        let status = write(data, account: "account-\(credential.mid)")
        guard status == errSecSuccess else {
            log("save failed for mid=\(credential.mid) status=\(status) (\(statusMessage(status)))")
            return false
        }
        var list = _accounts.filter { $0.mid != credential.mid }
        list.append(credential)
        _accounts = list
        var mids = UserDefaults.standard.array(forKey: midsKey) as? [Int] ?? []
        if !mids.contains(credential.mid) { mids.append(credential.mid) }
        UserDefaults.standard.set(mids, forKey: midsKey)
        UserDefaults.standard.set(credential.mid, forKey: activeKey)
        _current = credential
        return true
    }

    /// 切换当前账号（凭证仍在钥匙串中，可随时切回）
    @discardableResult
    static func switchTo(mid: Int) -> Bool {
        ensureBootstrapped()
        guard let target = _accounts.first(where: { $0.mid == mid }) else { return false }
        _current = target
        UserDefaults.standard.set(mid, forKey: activeKey)
        return true
    }

    /// 退出当前账号：仅删除当前账号凭证，若还有其它账号则自动切到下一个
    static func clear() {
        ensureBootstrapped()
        if let active = _current {
            remove(mid: active.mid)
        }
    }

    static func remove(mid: Int) {
        ensureBootstrapped()
        delete(account: "account-\(mid)")
        _accounts.removeAll { $0.mid == mid }
        var mids = UserDefaults.standard.array(forKey: midsKey) as? [Int] ?? []
        mids.removeAll { $0 == mid }
        UserDefaults.standard.set(mids, forKey: midsKey)
        if _current?.mid == mid {
            _current = _accounts.first
            if let next = _current {
                UserDefaults.standard.set(next.mid, forKey: activeKey)
            } else {
                UserDefaults.standard.removeObject(forKey: activeKey)
            }
        }
    }

    /// 清空全部账号（调试/重置用）
    static func removeAll() {
        ensureBootstrapped()
        for account in _accounts { delete(account: "account-\(account.mid)") }
        delete(account: legacyAccount)
        _accounts = []
        _current = nil
        UserDefaults.standard.removeObject(forKey: midsKey)
        UserDefaults.standard.removeObject(forKey: activeKey)
    }

    /// 从完整备份恢复全部账号凭据：先校验并写入新账号到钥匙串，再清理不在备份中的旧账号；
    /// 保持 `activeMID` 为当前激活账号（找不到时回退到第一个账号）。日志只记录数量/mid，不打印任何凭据字段。
    @discardableResult
    static func restoreBackup(accounts: [BiliCredential], activeMID: Int?) -> Bool {
        ensureBootstrapped()
        // 去重并丢弃 mid 无效的条目，保持备份内顺序
        var seen = Set<Int>()
        var restored: [BiliCredential] = []
        for item in accounts where item.mid > 0 && seen.insert(item.mid).inserted {
            restored.append(item)
        }
        // 先写钥匙串：任一写入失败则不改变内存态与账号列表，避免破坏当前可用登录
        for credential in restored {
            guard let data = try? JSONEncoder().encode(credential) else { return false }
            let status = write(data, account: "account-\(credential.mid)")
            guard status == errSecSuccess else {
                log("restoreBackup aborted write failed mid=\(credential.mid) status=\(status)")
                return false
            }
        }
        // 写入全部成功后再删除备份里没有的旧账号，保留旧账号中仍存在于备份的
        let keptMids = Set(restored.map(\.mid))
        for old in _accounts where !keptMids.contains(old.mid) {
            delete(account: "account-\(old.mid)")
        }
        delete(account: legacyAccount)
        _accounts = restored
        UserDefaults.standard.set(restored.map(\.mid), forKey: midsKey)
        let active = restored.first(where: { $0.mid == activeMID }) ?? restored.first
        _current = active
        if let active {
            UserDefaults.standard.set(active.mid, forKey: activeKey)
        } else {
            UserDefaults.standard.removeObject(forKey: activeKey)
        }
        log("restoreBackup accounts=\(restored.count) currentMid=\(_current?.mid ?? 0) activeBackupMid=\(activeMID ?? 0)")
        return true
    }

    // MARK: - Keychain

    private static func log(_ message: String) {
        let line = "[Keychain] " + message
        NSLog("%@", line)
        print(line)
    }

    private static func statusMessage(_ status: OSStatus) -> String {
        if let message = SecCopyErrorMessageString(status, nil) as String? { return message }
        return "OSStatus \(status)"
    }

    /// 写入：先 SecItemUpdate 更新已有条目，不存在（errSecItemNotFound）才 SecItemAdd。
    /// 不再先 delete 再 add，避免更新失败时把已有凭证删掉导致重启后丢登录态。
    @discardableResult
    private static func write(_ data: Data, account: String) -> OSStatus {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let updateAttributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, updateAttributes as CFDictionary)
        if updateStatus == errSecSuccess {
            log("SecItemUpdate account=\(account) status=0 (updated existing item)")
            return errSecSuccess
        }
        if updateStatus == errSecItemNotFound {
            var attributes = query
            attributes[kSecValueData as String] = data
            attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            let addStatus = SecItemAdd(attributes as CFDictionary, nil)
            if addStatus != errSecSuccess {
                log("SecItemAdd account=\(account) status=\(addStatus) (\(statusMessage(addStatus)))")
            } else {
                log("SecItemAdd account=\(account) status=0 (new item)")
            }
            return addStatus
        }
        log("SecItemUpdate account=\(account) status=\(updateStatus) (\(statusMessage(updateStatus)))")
        return updateStatus
    }

    private static func read(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status != errSecSuccess {
            log("SecItemCopyMatching account=\(account) status=\(status) (\(statusMessage(status)))")
            return nil
        }
        guard let data = item as? Data else {
            log("SecItemCopyMatching account=\(account) status=0 but item type=\(String(describing: type(of: item))) is not Data")
            return nil
        }
        return data
    }

    private static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecSuccess && status != errSecItemNotFound {
            log("SecItemDelete account=\(account) status=\(status) (\(statusMessage(status)))")
        }
    }

    // MARK: - 诊断（--probe-keychain / --probe-keychain-read）

    /// 写入一条探针凭证并立即读回，返回可写入文件的诊断文本；用于验证「写入成功 → 杀进程 → 重开仍读得到」。
    static func probeKeychainWrite() -> String {
        let account = "probe-keychain"
        let payload = Data("biliplus-keychain-probe-v1".utf8)
        let writeStatus = write(payload, account: account)
        let readMatch = read(account: account) == payload
        // 用真实 BiliCredential 的 JSON 编码走同一条 write/read 路径（独立探针账号，不影响真实账号列表）
        var credentialMatch = false
        var credentialStatus: OSStatus = -1
        let sample = BiliCredential(sessdata: "probe", biliJCT: "probe", mid: 0, name: "probe")
        if let encoded = try? JSONEncoder().encode(sample) {
            credentialStatus = write(encoded, account: "probe-credential")
            if let back = read(account: "probe-credential"),
               let decoded = try? JSONDecoder().decode(BiliCredential.self, from: back) {
                credentialMatch = decoded == sample
            }
        }
        let line = "probe=write status=\(writeStatus) readBackMatch=\(readMatch) credentialStatus=\(credentialStatus) credentialRoundTrip=\(credentialMatch) accountsLoaded=\(_accounts.count) signedIn=\(_current != nil)"
        log(line)
        return line
    }

    /// 只读探针：不写入，验证重启后钥匙串里的探针与账号凭证是否仍可读取（会先触发 bootstrap）。
    static func probeKeychainRead() -> String {
        ensureBootstrapped()
        let payload = Data("biliplus-keychain-probe-v1".utf8)
        let probeMatch = read(account: "probe-keychain") == payload
        let sample = BiliCredential(sessdata: "probe", biliJCT: "probe", mid: 0, name: "probe")
        var credentialRoundTrip = false
        if let back = read(account: "probe-credential"),
           let decoded = try? JSONDecoder().decode(BiliCredential.self, from: back) {
            credentialRoundTrip = decoded == sample
        }
        var mids = UserDefaults.standard.array(forKey: midsKey) as? [Int] ?? []
        mids = mids.filter { $0 > 0 }
        var accountStatus: [String] = []
        for mid in mids {
            let data = read(account: "account-\(mid)")
            let decodable = data.flatMap { try? JSONDecoder().decode(BiliCredential.self, from: $0) } != nil
            accountStatus.append("mid=\(mid) readable=\(data != nil) decodable=\(decodable)")
        }
        let line = "probe=read probeMatch=\(probeMatch) credentialRoundTrip=\(credentialRoundTrip) accountMids=\(mids) \(accountStatus.joined(separator: " ")) accountsLoaded=\(_accounts.count) currentMid=\(_current?.mid ?? 0) signedIn=\(_current != nil)"
        log(line)
        return line
    }

    /// 真实凭证加载探针：显式触发 bootstrap 后报告 accounts.count / current.mid / activeAccountMid / signedIn。
    static func probeCredentialLoad() -> String {
        ensureBootstrapped()
        let active = UserDefaults.standard.integer(forKey: activeKey)
        let mids = (_accounts.map(\.mid)).map(String.init).joined(separator: ",")
        let line = "probe=credential-load accounts=\(_accounts.count) currentMid=\(_current?.mid ?? 0) currentName=\(_current?.name ?? "") activeAccountMid=\(active) signedIn=\(_current != nil) loadedMids=[\(mids)]"
        log(line)
        return line
    }
}
