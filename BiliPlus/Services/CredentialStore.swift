import Foundation
import Security

/// 登录凭证只保存在系统钥匙串中，App 不上传任何数据到自有服务器。
/// 多账号：每个账号在钥匙串中按 `account-<mid>` 独立存储，`active` 记录当前账号。
enum CredentialStore {
    private static let service = "com.biliplus.credential"
    private static let legacyAccount = "primary"
    private static let activeKey = "biliplus.activeAccountMid"
    private static let midsKey = "biliplus.accountMids"

    static private(set) var current: BiliCredential?
    static private(set) var accounts: [BiliCredential] = []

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
        accounts = loaded
        let activeMID = defaults.integer(forKey: activeKey)
        if let match = loaded.first(where: { $0.mid == activeMID }) {
            current = match
        } else {
            current = loaded.first
            if let first = loaded.first { defaults.set(first.mid, forKey: activeKey) }
        }
    }()

    private static func ensureBootstrapped() {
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
        var list = accounts.filter { $0.mid != credential.mid }
        list.append(credential)
        accounts = list
        var mids = UserDefaults.standard.array(forKey: midsKey) as? [Int] ?? []
        if !mids.contains(credential.mid) { mids.append(credential.mid) }
        UserDefaults.standard.set(mids, forKey: midsKey)
        UserDefaults.standard.set(credential.mid, forKey: activeKey)
        current = credential
        return true
    }

    /// 切换当前账号（凭证仍在钥匙串中，可随时切回）
    @discardableResult
    static func switchTo(mid: Int) -> Bool {
        ensureBootstrapped()
        guard let target = accounts.first(where: { $0.mid == mid }) else { return false }
        current = target
        UserDefaults.standard.set(mid, forKey: activeKey)
        return true
    }

    /// 退出当前账号：仅删除当前账号凭证，若还有其它账号则自动切到下一个
    static func clear() {
        ensureBootstrapped()
        if let active = current {
            remove(mid: active.mid)
        }
    }

    static func remove(mid: Int) {
        ensureBootstrapped()
        delete(account: "account-\(mid)")
        accounts.removeAll { $0.mid == mid }
        var mids = UserDefaults.standard.array(forKey: midsKey) as? [Int] ?? []
        mids.removeAll { $0 == mid }
        UserDefaults.standard.set(mids, forKey: midsKey)
        if current?.mid == mid {
            current = accounts.first
            if let next = current {
                UserDefaults.standard.set(next.mid, forKey: activeKey)
            } else {
                UserDefaults.standard.removeObject(forKey: activeKey)
            }
        }
    }

    /// 清空全部账号（调试/重置用）
    static func removeAll() {
        ensureBootstrapped()
        for account in accounts { delete(account: "account-\(account.mid)") }
        delete(account: legacyAccount)
        accounts = []
        current = nil
        UserDefaults.standard.removeObject(forKey: midsKey)
        UserDefaults.standard.removeObject(forKey: activeKey)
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

    /// 写入（先删后加）；返回 SecItemAdd 的 OSStatus，失败时打印状态码与说明。
    @discardableResult
    private static func write(_ data: Data, account: String) -> OSStatus {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let deleteStatus = SecItemDelete(query as CFDictionary)
        if deleteStatus != errSecSuccess && deleteStatus != errSecItemNotFound {
            log("SecItemDelete account=\(account) status=\(deleteStatus) (\(statusMessage(deleteStatus)))")
        }
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let addStatus = SecItemAdd(attributes as CFDictionary, nil)
        if addStatus != errSecSuccess {
            log("SecItemAdd account=\(account) status=\(addStatus) (\(statusMessage(addStatus)))")
        }
        return addStatus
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
        return item as? Data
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
        let readBack = read(account: account)
        let readMatch = readBack == payload
        let line = "probe=write status=\(writeStatus) readBackMatch=\(readMatch) accountsLoaded=\(accounts.count) signedIn=\(current != nil)"
        log(line)
        return line
    }

    /// 只读探针：不写入，验证重启后钥匙串里的探针与账号凭证是否仍可读取。
    static func probeKeychainRead() -> String {
        let payload = Data("biliplus-keychain-probe-v1".utf8)
        let readBack = read(account: "probe-keychain")
        let probeMatch = readBack == payload
        var mids = UserDefaults.standard.array(forKey: midsKey) as? [Int] ?? []
        mids = mids.filter { $0 > 0 }
        var accountStatus: [String] = []
        for mid in mids {
            let data = read(account: "account-\(mid)")
            accountStatus.append("mid=\(mid) readable=\(data != nil)")
        }
        let line = "probe=read probeMatch=\(probeMatch) accountMids=\(mids) \(accountStatus.joined(separator: " ")) signedIn=\(current != nil)"
        log(line)
        return line
    }
}
