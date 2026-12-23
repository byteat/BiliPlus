import Foundation

struct SponsorSegment: Hashable {
    let start: Double
    let end: Double
    let category: String
    let label: String
}

extension BiliService {
    /// 空降助手：从 BilibiliSponsorBlock 社区服务器获取视频片段。
    func sponsorSegments(bvid: String, cid: Int) async -> [SponsorSegment] {
        guard SettingsStore.shared.enableSponsorBlock, !bvid.isEmpty, cid > 0 else { return [] }
        let rawServer = SettingsStore.shared.skipServer.trimmingCharacters(in: .whitespacesAndNewlines)
        let server = rawServer.isEmpty ? Self.defaultSponsorBlockServer : rawServer
        guard var components = URLComponents(string: server + "/api/skipSegments") else { return [] }
        components.queryItems = [
            URLQueryItem(name: "videoID", value: bvid),
            URLQueryItem(name: "cid", value: "\(cid)"),
        ]
        guard let url = components.url else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("BiliPlus", forHTTPHeaderField: "origin")
        request.setValue("1.2", forHTTPHeaderField: "x-ext-version")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return []
            }
            guard let array = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                return []
            }
            let enabled = SettingsStore.shared.skipSegments
            var result: [SponsorSegment] = []
            for item in array {
                guard let segment = item["segment"] as? [Double], segment.count >= 2 else { continue }
                let category = (item["category"] as? String) ?? ""
                guard let label = Self.sponsorLabel(for: category, enabled: enabled) else { continue }
                result.append(
                    SponsorSegment(
                        start: segment[0],
                        end: segment[1],
                        category: category,
                        label: label
                    )
                )
            }
            return result.sorted { $0.start < $1.start }
        } catch {
            return []
        }
    }

    private static func sponsorLabel(for category: String, enabled: Set<String>) -> String? {
        let mapping: [(label: String, categories: Set<String>)] = [
            ("恰饭广告", ["sponsor", "exclusive_access"]),
            ("片头", ["intro"]),
            ("片尾", ["outro", "endcards"]),
            ("求三连", ["interaction"]),
            ("回顾", ["recap", "preview"]),
            ("离题闲聊", ["filler", "music_offtopic", "poi_hook"]),
        ]
        for entry in mapping where entry.categories.contains(category) {
            return enabled.contains(entry.label) ? entry.label : nil
        }
        // 默认归类为恰饭广告（由用户开关控制）
        return enabled.contains("恰饭广告") ? "恰饭广告" : nil
    }

    /// 空降助手内置默认主节点（社区 servers.v4.json 首位；旧 www.bsbsb.top 已关停 404）
    static let defaultSponsorBlockServer = "https://bsb.prts.cc"
}
