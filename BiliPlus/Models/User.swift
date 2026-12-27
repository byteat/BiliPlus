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

/// 官方认证信息（来自 official_verify / official）：type 0 个人认证、1 机构认证、-1 无认证
struct OfficialVerifyInfo: Hashable {
    let type: Int
    let desc: String

    var isVerified: Bool { type >= 0 && !desc.isEmpty }
}

struct AccountProfile: Identifiable, Hashable, Codable {
    let mid: Int
    let name: String
    let avatar: String
    let level: Int
    let coins: Int
    let followers: Int
    let following: Int
    /// 当前经验值与升级所需经验（/x/web-interface/nav 的 level_info.current_exp / next_exp）
    var exp: Int = 0
    var nextExp: Int = 0
    /// 大会员（/x/web-interface/nav 的 vipStatus / vipType）
    var isVip: Bool = false

    var id: Int { mid }

    init(mid: Int, name: String, avatar: String, level: Int, coins: Int, followers: Int, following: Int, exp: Int = 0, nextExp: Int = 0, isVip: Bool = false) {
        self.mid = mid
        self.name = name
        self.avatar = avatar
        self.level = level
        self.coins = coins
        self.followers = followers
        self.following = following
        self.exp = exp
        self.nextExp = nextExp
        self.isVip = isVip
    }

    private enum CodingKeys: String, CodingKey {
        case mid, name, avatar, level, coins, followers, following, exp, nextExp, isVip
    }

    /// 兼容旧缓存：缺少 isVip 字段时按 false 处理
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mid = try c.decodeIfPresent(Int.self, forKey: .mid) ?? 0
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "未登录"
        avatar = try c.decodeIfPresent(String.self, forKey: .avatar) ?? ""
        level = try c.decodeIfPresent(Int.self, forKey: .level) ?? 0
        coins = try c.decodeIfPresent(Int.self, forKey: .coins) ?? 0
        followers = try c.decodeIfPresent(Int.self, forKey: .followers) ?? 0
        following = try c.decodeIfPresent(Int.self, forKey: .following) ?? 0
        exp = try c.decodeIfPresent(Int.self, forKey: .exp) ?? 0
        nextExp = try c.decodeIfPresent(Int.self, forKey: .nextExp) ?? 0
        isVip = try c.decodeIfPresent(Bool.self, forKey: .isVip) ?? false
    }

    static let guest = AccountProfile(
        mid: 0, name: "未登录", avatar: "", level: 0,
        coins: 0, followers: 0, following: 0, exp: 0, nextExp: 0, isVip: false
    )
}

struct HistoryEntry: Identifiable, Hashable {
    let id: String
    let video: Video
    let watchedAt: Date
    let progress: Double   // 0...1
    let duration: Double
    /// 服务端历史对应的分 P cid（多 P 视频续播定位用）；本地 record 的条目为 0
    var cid: Int = 0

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

enum DynamicContentKind: String, Hashable {
    case forward, video, draw, article, opus, live, vote, word, unknown

    var label: String {
        switch self {
        case .forward: return "转发"
        case .video: return "视频"
        case .draw: return "图文"
        case .article: return "专栏"
        case .opus: return "图文"
        case .live: return "直播"
        case .vote: return "投票"
        case .word: return "动态"
        case .unknown: return "动态"
        }
    }
}

/// 被转发原动态的摘要（不递归嵌套）
struct DynamicOrigin: Hashable {
    let author: String
    let avatar: String
    let text: String
    let imageURLs: [String]
    let video: Video?
    let kindLabel: String
}

struct DynamicVoteInfo: Hashable {
    let voteID: Int
    let title: String
    let joinCount: Int
    /// 投票所属动态 ID（提交 /x/vote/do_vote 时作为 dynamic_id 传给服务端）
    var dynamicID: Int = 0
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
    // 以下为按动态类型分派渲染所需的扩展字段（带默认值，兼容既有调用）
    var authorMid: Int = 0
    var contentKind: DynamicContentKind = .word
    var origin: DynamicOrigin? = nil
    var vote: DynamicVoteInfo? = nil
    var liveRoomID: Int? = nil
    var liveTitle: String? = nil
    var liveCoverURL: String? = nil
    var articleTitle: String? = nil
    var articleCoverURL: String? = nil
    /// 动态评论目标（来自 dynamic basic.comment_id_str / comment_type；0 表示未提供）
    var commentID: String = ""
    var commentType: Int = 0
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
