import Foundation

/// B 站视频 CDN 线路（upos 镜像域名）。测速只做连通性与首包耗时，不改写资源路径。
struct BilibiliCDN: Identifiable, Hashable {
    let host: String
    let name: String
    let detail: String

    var id: String { host }
}

enum CDNService {
    /// 线路列表对齐 PiliPlus（lib/models/common/video/cdn_type.dart）：
    /// 国内阿里云 / 腾讯云 / 华为云多线路 + 海外线路，名称与 host 一一对应。
    static let candidates: [BilibiliCDN] = [
        BilibiliCDN(host: "upos-sz-mirrorali.bilivideo.com", name: "ali（阿里云）", detail: "upos-sz-mirrorali"),
        BilibiliCDN(host: "upos-sz-mirroralib.bilivideo.com", name: "alib（阿里云）", detail: "upos-sz-mirroralib"),
        BilibiliCDN(host: "upos-sz-mirroralio1.bilivideo.com", name: "alio1（阿里云）", detail: "upos-sz-mirroralio1"),
        BilibiliCDN(host: "upos-sz-mirrorcos.bilivideo.com", name: "cos（腾讯云）", detail: "upos-sz-mirrorcos"),
        BilibiliCDN(host: "upos-sz-mirrorcosb.bilivideo.com", name: "cosb（腾讯云 VOD）", detail: "upos-sz-mirrorcosb"),
        BilibiliCDN(host: "upos-sz-mirrorcoso1.bilivideo.com", name: "coso1（腾讯云）", detail: "upos-sz-mirrorcoso1"),
        BilibiliCDN(host: "upos-sz-mirrorhw.bilivideo.com", name: "hw（华为云）", detail: "upos-sz-mirrorhw"),
        BilibiliCDN(host: "upos-sz-mirrorhwb.bilivideo.com", name: "hwb（华为云）", detail: "upos-sz-mirrorhwb"),
        BilibiliCDN(host: "upos-sz-mirrorhwo1.bilivideo.com", name: "hwo1（华为云）", detail: "upos-sz-mirrorhwo1"),
        BilibiliCDN(host: "upos-sz-mirror08c.bilivideo.com", name: "08c（华为云）", detail: "upos-sz-mirror08c"),
        BilibiliCDN(host: "upos-sz-mirror08h.bilivideo.com", name: "08h（华为云）", detail: "upos-sz-mirror08h"),
        BilibiliCDN(host: "upos-sz-mirror08ct.bilivideo.com", name: "08ct（华为云）", detail: "upos-sz-mirror08ct"),
        BilibiliCDN(host: "upos-tf-all-hw.bilivideo.com", name: "tf_hw（华为云）", detail: "upos-tf-all-hw"),
        BilibiliCDN(host: "upos-tf-all-tx.bilivideo.com", name: "tf_tx（腾讯云）", detail: "upos-tf-all-tx"),
        BilibiliCDN(host: "upos-hz-mirrorakam.akamaized.net", name: "akamai（海外）", detail: "upos-hz-mirrorakam.akamaized.net"),
        BilibiliCDN(host: "upos-sz-mirroraliov.bilivideo.com", name: "aliov（阿里云海外）", detail: "upos-sz-mirroraliov"),
        BilibiliCDN(host: "upos-sz-mirrorcosov.bilivideo.com", name: "cosov（腾讯云海外）", detail: "upos-sz-mirrorcosov"),
        BilibiliCDN(host: "upos-sz-mirrorhwov.bilivideo.com", name: "hwov（华为云海外）", detail: "upos-sz-mirrorhwov"),
        BilibiliCDN(host: "cn-hk-eq-bcache-01.bilivideo.com", name: "hk_bcache（B站海外）", detail: "cn-hk-eq-bcache-01"),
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
    static func preferredHost(settings: SettingsStore) -> String? {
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
