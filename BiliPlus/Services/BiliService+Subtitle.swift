import Foundation

private struct PlayerInfoPayload: Decodable {
    struct SubtitleInfo: Decodable {
        struct Item: Decodable {
            let lan: String?
            let lanDoc: String?
            let subtitleURL: String?
            let isAI: Int?
            private enum CodingKeys: String, CodingKey {
                case lan
                case lanDoc = "lan_doc"
                case subtitleURL = "subtitle_url"
                case isAI = "is_ai"
            }
        }
        let subtitles: [Item]?
    }
    let subtitle: SubtitleInfo?
}

private struct SubtitleJSON: Decodable {
    struct Line: Decodable {
        let from: Double?
        let to: Double?
        let location: Int?
        let content: String?
    }
    let body: [Line]?
}

extension BiliService {
    /// 从 player/v2 获取字幕轨道列表
    func subtitleTracks(bvid: String, cid: Int) async -> [SubtitleTrack] {
        guard !bvid.isEmpty, cid > 0 else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/player/wbi/v2",
                query: [
                    "bvid": bvid,
                    "cid": "\(cid)",
                ],
                signed: true,
                as: PlayerInfoPayload.self
            )
            guard envelope.code == 0, let subtitles = envelope.data?.subtitle?.subtitles else {
                return []
            }
            return subtitles.compactMap { item in
                guard let url = item.subtitleURL, !url.isEmpty else { return nil }
                let lan = item.lan ?? "zh-CN"
                return SubtitleTrack(
                    id: lan,
                    lan: lan,
                    label: item.lanDoc ?? lan,
                    url: url,
                    isAIGenerated: (item.isAI ?? 0) == 1
                )
            }
        } catch {
            return []
        }
    }

    /// 下载并解析字幕 JSON（content 为纯文本或 <tag> 标记）
    func subtitleLines(for track: SubtitleTrack) async -> [SubtitleLine] {
        var text = track.url.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("//") { text = "https:" + text }
        guard let url = URL(string: text) else { return [] }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(SubtitleJSON.self, from: data)
            return (decoded.body ?? []).compactMap { line in
                guard let from = line.from, let content = line.content else { return nil }
                let clean = content
                    .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty else { return nil }
                return SubtitleLine(from: from, to: line.to ?? (from + 4), text: clean)
            }
        } catch {
            return []
        }
    }
}
