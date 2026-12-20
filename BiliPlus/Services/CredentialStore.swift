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
                write(encoded, account: "account-\(legacy.mid)")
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

    static func save(_ credential: BiliCredential) {
        ensureBootstrapped()
        guard let data = try? JSONEncoder().encode(credential) else { return }
        write(data, account: "account-\(credential.mid)")
        var list = accounts.filter { $0.mid != credential.mid }
        list.append(credential)
        accounts = list
        var mids = UserDefaults.standard.array(forKey: midsKey) as? [Int] ?? []
        if !mids.contains(credential.mid) { mids.append(credential.mid) }
        UserDefaults.standard.set(mids, forKey: midsKey)
        UserDefaults.standard.set(credential.mid, forKey: activeKey)
        current = credential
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

    private static func write(_ data: Data, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(attributes as CFDictionary, nil)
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
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    private static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
