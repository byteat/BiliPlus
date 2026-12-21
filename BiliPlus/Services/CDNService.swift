import Foundation

/// B 站视频 CDN 线路（upos 镜像域名）。测速只做连通性与首包耗时，不改写资源路径。
struct BilibiliCDN: Identifiable, Hashable {
    let host: String
    let name: String
    let detail: String

    var id: String { host }
}

enum CDNService {
    static let candidates: [BilibiliCDN] = [
        BilibiliCDN(host: "upos-sz-mirrorcos.bilivideo.com", name: "腾讯云 COS", detail: "upos-sz-mirrorcos"),
        BilibiliCDN(host: "upos-sz-mirrorali.bilivideo.com", name: "阿里云", detail: "upos-sz-mirrorali"),
        BilibiliCDN(host: "upos-sz-mirrorhw.bilivideo.com", name: "华为云", detail: "upos-sz-mirrorhw"),
        BilibiliCDN(host: "upos-sz-mirror08c.bilivideo.com", name: "备用线路 08C", detail: "upos-sz-mirror08c"),
        BilibiliCDN(host: "upos-sz-mirroraliov.bilivideo.com", name: "阿里云（备用）", detail: "upos-sz-mirroraliov"),
    ]

    static func latency(host: String, timeout: TimeInterval = 4) async -> Double {
        guard let url = URL(string: "https://\(host)/") else { return -1 }
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let start = CFAbsoluteTimeGetCurrent()
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode < 500 else { return -1 }
            return (CFAbsoluteTimeGetCurrent() - start) * 1000
        } catch {
            return -1
        }
    }

    /// 顺序测速（避免并发打满网络导致结果失真），返回 host -> 毫秒（-1 不可达）。
    static func speedTest() async -> [String: Double] {
        var result: [String: Double] = [:]
        for cdn in candidates {
            result[cdn.host] = await latency(host: cdn.host)
        }
        return result
    }

    static func bestHost(from result: [String: Double]) -> String? {
        result.filter { $0.value > 0 }.min { $0.value < $1.value }?.key
    }

    static func decodeLatencies(_ raw: String) -> [String: Double] {
        guard let data = raw.data(using: .utf8),
              let value = try? JSONDecoder().decode([String: Double].self, from: data) else { return [:] }
        return value
    }

    static func encodeLatencies(_ value: [String: Double]) -> String {
        guard let data = try? JSONEncoder().encode(value),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    /// 当前播放应优先使用的 CDN：自定义 > 手动 > 自动测速 > nil（B 站默认）
    @MainActor
    static func preferredHost(settings: SettingsStore = .shared) -> String? {
        let custom = settings.customCDN.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
            .split(separator: "/").first.map(String.init) ?? ""
        if !custom.isEmpty { return custom }
        if settings.cdnMode == "manual", !settings.selectedCDN.isEmpty { return settings.selectedCDN }
        if settings.cdnMode == "auto", !settings.cdnBestHost.isEmpty { return settings.cdnBestHost }
        return nil
    }
}
