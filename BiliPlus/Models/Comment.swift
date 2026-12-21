import Foundation

struct Comment: Identifiable, Hashable, Decodable {
    let id: Int64
    let author: String
    let authorMid: Int
    let avatar: String
    let level: Int
    /// 评论者是否大会员（member.vip.vipStatus / vipType），用于显示「大」标识
    let isVip: Bool
    var isUploader: Bool
    var isPinned: Bool
    let content: String
    let imageURLs: [String]
    /// 评论正文里的 B 站官方表情：key 为 `[doge]` 这类文本占位符，value 为表情图片地址
    let emotes: [String: String]
    let timeText: String
    let location: String
    let likes: Int
    let replies: [Comment]

    private enum CodingKeys: String, CodingKey {
        case id = "rpid"
        case like, member, content, ctime, replies
        case isUploader = "is_up"
        case replyControl = "reply_control"
    }

    private enum MemberKeys: String, CodingKey {
        case mid, name = "uname", avatar, level
        case levelInfo = "level_info"
        case vip
    }

    private enum VipKeys: String, CodingKey {
        case vipStatus, vipType, status, type
    }

    private enum LevelKeys: String, CodingKey {
        case currentLevel = "current_level"
    }

    private enum ContentKeys: String, CodingKey {
        case message, images, pictures, emote
    }

    private struct Emote: Decodable {
        let url: String?
        let gifUrl: String?
        private enum CodingKeys: String, CodingKey { case url, gifUrl = "gif_url" }
    }

    private enum PictureKeys: String, CodingKey {
        case imgSrc = "img_src"
    }

    private enum ControlKeys: String, CodingKey {
        case location
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int64.self, forKey: .id) ?? 0
        likes = try c.decodeIfPresent(Int.self, forKey: .like) ?? 0
        isUploader = (try c.decodeIfPresent(Int.self, forKey: .isUploader) ?? 0) == 1
        replies = try c.decodeIfPresent([Comment].self, forKey: .replies) ?? []

        let member = try? c.nestedContainer(keyedBy: MemberKeys.self, forKey: .member)
        author = (try? member?.decodeIfPresent(String.self, forKey: .name)) ?? "匿名用户"
        avatar = (try? member?.decodeIfPresent(String.self, forKey: .avatar)) ?? ""
        if let midInt = try? member?.decodeIfPresent(Int.self, forKey: .mid) {
            authorMid = midInt ?? 0
        } else if let midString = try? member?.decodeIfPresent(String.self, forKey: .mid) {
            authorMid = Int(midString ?? "") ?? 0
        } else {
            authorMid = 0
        }
        var levelValue = (try? member?.decodeIfPresent(Int.self, forKey: .level)) ?? 0
        if levelValue == 0,
           let info = try? member?.nestedContainer(keyedBy: LevelKeys.self, forKey: .levelInfo) {
            levelValue = try info.decodeIfPresent(Int.self, forKey: .currentLevel) ?? 0
        }
        level = levelValue
        var vipFlag = false
        if let vip = try? member?.nestedContainer(keyedBy: VipKeys.self, forKey: .vip) {
            let status = (try? vip.decodeIfPresent(Int.self, forKey: .vipStatus)) ?? (try? vip.decodeIfPresent(Int.self, forKey: .status)) ?? 0
            let type = (try? vip.decodeIfPresent(Int.self, forKey: .vipType)) ?? (try? vip.decodeIfPresent(Int.self, forKey: .type)) ?? 0
            vipFlag = status == 1 || type > 0
        }
        isVip = vipFlag

        let body = try? c.nestedContainer(keyedBy: ContentKeys.self, forKey: .content)
        content = (try? body?.decodeIfPresent(String.self, forKey: .message)) ?? ""
        var images = (try? body?.decodeIfPresent([String].self, forKey: .images)) ?? []
        if images.isEmpty,
           let pictures = try? body?.decodeIfPresent([Picture].self, forKey: .pictures) {
            images = pictures.map(\.imgSrc)
        }
        imageURLs = images
        var emoteMap: [String: String] = [:]
        if let rawEmotes = try? body?.decodeIfPresent([String: Emote].self, forKey: .emote) {
            for (key, value) in rawEmotes ?? [:] {
                let raw = (value.gifUrl?.isEmpty == false ? value.gifUrl : nil) ?? value.url ?? ""
                if !raw.isEmpty {
                    emoteMap[key] = raw.hasPrefix("//") ? "https:" + raw : raw.replacingOccurrences(of: "http://", with: "https://")
                }
            }
        }
        emotes = emoteMap

        if let timestamp = try c.decodeIfPresent(TimeInterval.self, forKey: .ctime), timestamp > 0 {
            let days = Calendar.current.dateComponents(
                [.day],
                from: Date(timeIntervalSince1970: timestamp),
                to: Date()
            ).day ?? 0
            timeText = days <= 0 ? "今天" : days == 1 ? "昨天" : "\(days) 天前"
        } else {
            timeText = ""
        }

        if let control = try? c.nestedContainer(keyedBy: ControlKeys.self, forKey: .replyControl) {
            location = try control.decodeIfPresent(String.self, forKey: .location) ?? ""
        } else {
            location = ""
        }
        isPinned = content.hasPrefix("置顶") || location == "置顶"
    }

    private struct Picture: Decodable {
        let imgSrc: String
        private enum CodingKeys: String, CodingKey { case imgSrc = "img_src" }
    }

    init(
        id: Int64,
        author: String,
        authorMid: Int = 0,
        avatar: String = "",
        level: Int = 5,
        isVip: Bool = false,
        isUploader: Bool = false,
        isPinned: Bool = false,
        content: String,
        imageURLs: [String] = [],
        emotes: [String: String] = [:],
        timeText: String = "2 天前",
        location: String = "",
        likes: Int = 0,
        replies: [Comment] = []
    ) {
        self.id = id
        self.author = author
        self.authorMid = authorMid
        self.avatar = avatar
        self.level = level
        self.isVip = isVip
        self.isUploader = isUploader
        self.isPinned = isPinned
        self.content = content
        self.imageURLs = imageURLs
        self.emotes = emotes
        self.timeText = timeText
        self.location = location
        self.likes = likes
        self.replies = replies
    }
}

// MARK: - /x/v2/reply/wbi/main 响应

struct CommentPage {
    let comments: [Comment]
    let nextOffset: String
    let isEnd: Bool
    let total: Int
}

struct ReplyMainData: Decodable {
    let replies: [Comment]?
    let topReplies: [Comment]?
    let cursor: Cursor?
    let upper: Upper?

    private enum CodingKeys: String, CodingKey {
        case replies, cursor, upper
        case topReplies = "top_replies"
    }

    struct Cursor: Decodable {
        let isEnd: Bool?
        let allCount: Int?
        let paginationReply: Pagination?
        private enum CodingKeys: String, CodingKey {
            case isEnd = "is_end"
            case allCount = "all_count"
            case paginationReply = "pagination_reply"
        }
        struct Pagination: Decodable {
            let nextOffset: String?
            private enum CodingKeys: String, CodingKey {
                case nextOffset = "next_offset"
            }
        }
    }

    struct Upper: Decodable {
        let mid: Int?
    }
}
