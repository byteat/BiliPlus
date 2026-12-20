import CryptoKit
import Foundation

/// B 站 WBI 请求签名（wts + w_rid）。
/// 协议公开说明：https://github.com/SocialSisterYi/bilibili-API-collect/blob/master/docs/misc/sign/wbi.md
enum WbiSigner {
    private static let mixinKeyEncTable: [Int] = [
        46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35, 27, 43, 5, 49,
        33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13, 37, 48, 7, 16, 24, 55, 40, 61,
        26, 17, 0, 1, 60, 51, 30, 4, 22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11, 36,
        20, 34, 44, 52,
    ]

    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )
    private static let filtered = CharacterSet(charactersIn: "!'()*")

    static func mixinKey(imgKey: String, subKey: String) -> String {
        let raw = Array((imgKey + subKey).unicodeScalars)
        guard raw.count >= 64 else { return "" }
        var view = String.UnicodeScalarView()
        // 混淆表共 64 项，但 mixinKey 只取前 32 项重排结果（与 B 站 WBI 算法一致）
        for index in mixinKeyEncTable.prefix(32) {
            view.append(raw[index])
        }
        return String(view)
    }

    static func sign(_ parameters: [String: String], mixinKey: String,
                     timestamp: Int = Int(Date().timeIntervalSince1970)) -> [String: String] {
        var signed = parameters
        signed["wts"] = String(timestamp)
        let query = canonicalQuery(signed)
        let digest = Insecure.MD5.hash(data: Data((query + mixinKey).utf8))
        signed["w_rid"] = digest.map { String(format: "%02x", $0) }.joined()
        return signed
    }

    static func canonicalQuery(_ parameters: [String: String]) -> String {
        parameters.keys.sorted().compactMap { key -> String? in
            guard let value = parameters[key] else { return nil }
            let sanitized = String(String.UnicodeScalarView(
                value.unicodeScalars.filter { !filtered.contains($0) }
            ))
            return "\(percentEncode(key))=\(percentEncode(sanitized))"
        }
        .joined(separator: "&")
    }

    static func percentEncode(_ value: String) -> String {
        var result = ""
        result.reserveCapacity(value.utf8.count * 3)
        for scalar in value.unicodeScalars {
            if unreserved.contains(scalar) {
                result.unicodeScalars.append(scalar)
            } else {
                for byte in String(scalar).utf8 {
                    result += String(format: "%%%02X", byte)
                }
            }
        }
        return result
    }
}
