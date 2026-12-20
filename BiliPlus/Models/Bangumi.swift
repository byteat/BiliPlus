import Foundation

struct BangumiItem: Identifiable, Hashable {
    let id: Int
    let title: String
    let coverURL: String
    let indexShow: String
    let badge: String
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
