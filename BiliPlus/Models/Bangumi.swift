import Foundation

struct BangumiItem: Identifiable, Hashable {
    let id: Int
    let title: String
    let coverURL: String
    let indexShow: String
    let badge: String
}

/// 追番动态无更新时的兜底内容：已订阅番剧/影视的最近更新（来自关注列表接口的 new_ep 字段）。
struct FollowedBangumiUpdate: Identifiable, Hashable {
    let id: Int
    let title: String
    let coverURL: String
    let indexShow: String
    let episodeTitle: String
    let pubTime: Date?
    let duration: Int
    let seasonTypeName: String

    var updateLine: String {
        let ep = episodeTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if indexShow.isEmpty { return ep }
        if ep.isEmpty { return indexShow }
        return "\(indexShow) · \(ep)"
    }

    var relativeTimeText: String {
        guard let pubTime else { return "" }
        let seconds = Date().timeIntervalSince(pubTime)
        if seconds < 3600 { return "刚刚更新" }
        if seconds < 86400 { return "\(Int(seconds / 3600)) 小时前更新" }
        let days = Int(seconds / 86400)
        if days == 1 { return "昨天更新" }
        if days < 30 { return "\(days) 天前更新" }
        return "\(days / 30) 个月前更新"
    }
}

struct BangumiEpisode: Identifiable, Hashable {
    let id: Int
    let aid: Int
    let bvid: String
    let cid: Int
    let title: String
    let longTitle: String
    let coverURL: String
    let duration: Int
    var badge: String = ""

    var displayTitle: String {
        longTitle.isEmpty ? title : "\(title) · \(longTitle)"
    }
}

struct BangumiSeason: Identifiable, Hashable {
    let id: Int
    let title: String
    let coverURL: String
    let evaluate: String
    let score: Double
    let areas: [String]
    let episodes: [BangumiEpisode]
    var followed: Bool = false
}
