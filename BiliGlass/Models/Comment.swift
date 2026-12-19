import Foundation

struct Comment: Identifiable, Hashable, Decodable {
    let id: Int64
    let author: String
    let avatar: String
    let level: Int
    let isUploader: Bool
    let isPinned: Bool
    let content: String
    let imageURLs: [String]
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
        case name = "uname", avatar, level
    }

    private enum ContentKeys: String, CodingKey {
        case message, images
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

        let member = try c.nestedContainer(keyedBy: MemberKeys.self, forKey: .member)
        author = try member.decodeIfPresent(String.self, forKey: .name) ?? "匿名用户"
        avatar = try member.decodeIfPresent(String.self, forKey: .avatar) ?? ""
        level = try member.decodeIfPresent(Int.self, forKey: .level) ?? 0

        let body = try c.nestedContainer(keyedBy: ContentKeys.self, forKey: .content)
        content = try body.decodeIfPresent(String.self, forKey: .message) ?? ""
        imageURLs = try body.decodeIfPresent([String].self, forKey: .images) ?? []

        if let timestamp = try c.decodeIfPresent(TimeInterval.self, forKey: .ctime), timestamp > 0 {
            let days = Calendar.current.dateComponents([.day], from: Date(timeIntervalSince1970: timestamp), to: Date()).day ?? 0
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

    init(
        id: Int64,
        author: String,
        avatar: String = "",
        level: Int = 5,
        isUploader: Bool = false,
        isPinned: Bool = false,
        content: String,
        imageURLs: [String] = [],
        timeText: String = "2 天前",
        location: String = "",
        likes: Int = 0,
        replies: [Comment] = []
    ) {
        self.id = id
        self.author = author
        self.avatar = avatar
        self.level = level
        self.isUploader = isUploader
        self.isPinned = isPinned
        self.content = content
        self.imageURLs = imageURLs
        self.timeText = timeText
        self.location = location
        self.likes = likes
        self.replies = replies
    }
}
