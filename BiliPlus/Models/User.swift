import Foundation

struct BiliCredential: Codable, Hashable {
    let sessdata: String
    let biliJCT: String
    let mid: Int
    var name: String
    var dedeUserIDCkMd5: String?
    var sid: String?

    init(
        sessdata: String,
        biliJCT: String,
        mid: Int,
        name: String,
        dedeUserIDCkMd5: String? = nil,
        sid: String? = nil
    ) {
        self.sessdata = sessdata
        self.biliJCT = biliJCT
        self.mid = mid
        self.name = name
        self.dedeUserIDCkMd5 = dedeUserIDCkMd5
        self.sid = sid
    }

    var cookie: String {
        var parts = [
            "SESSDATA=\(sessdata)",
            "bili_jct=\(biliJCT)",
            "DedeUserID=\(mid)",
        ]
        if let dedeUserIDCkMd5, !dedeUserIDCkMd5.isEmpty {
            parts.append("DedeUserID__ckMd5=\(dedeUserIDCkMd5)")
        }
        if let sid, !sid.isEmpty {
            parts.append("sid=\(sid)")
        }
        return parts.joined(separator: "; ")
    }
}

struct FavoriteFolder: Identifiable, Hashable {
    let id: Int
    let title: String
    let mediaCount: Int
    let coverURL: String
}

struct AccountProfile: Identifiable, Hashable, Codable {
    let mid: Int
    let name: String
    let avatar: String
    let level: Int
    let coins: Int
    let followers: Int
    let following: Int

    var id: Int { mid }

    static let guest = AccountProfile(
        mid: 0, name: "未登录", avatar: "", level: 0,
        coins: 0, followers: 0, following: 0
    )
}

struct HistoryEntry: Identifiable, Hashable {
    let id: String
    let video: Video
    let watchedAt: Date
    let progress: Double   // 0...1
    let duration: Double

    var group: String {
        let days = Calendar.current.dateComponents([.day], from: watchedAt, to: Date()).day ?? 0
        if days <= 0 { return "今天" }
        if days == 1 { return "昨天" }
        return "更早"
    }

    var progressLabel: String {
        "看到 \(timeText(Int(duration * progress))) / \(timeText(Int(duration)))"
    }
}

struct DynamicItem: Identifiable, Hashable {
    enum Kind: String, CaseIterable, Identifiable {
        case comprehensive = "综合"
        case video = "视频"
        case bangumi = "追番"
        var id: String { rawValue }
    }

    let id: String
    let author: String
    let avatar: String
    let timeText: String
    let text: String
    let imageURLs: [String]
    let video: Video?
    let likes: Int
    let comments: Int
    let shares: Int
    let followed: Bool
    let kind: Kind
}

struct Category: Identifiable, Hashable {
    let id: Int
    let name: String
    let symbol: String
    let tint: String
    let videos: [Video]
}

enum SearchKind: String, CaseIterable, Identifiable {
    case all = "综合"
    case video = "视频"
    case bangumi = "番剧"
    case movie = "影视"
    case user = "用户"
    case live = "直播"
    case article = "专栏"

    var id: String { rawValue }
}

enum CommentSort: Int, CaseIterable, Identifiable {
    case hot = 2
    case newest = 0

    var id: Int { rawValue }
    var label: String { self == .hot ? "热" : "新" }
}
