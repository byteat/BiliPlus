import Foundation

private struct IMSessionsPayload: Decodable {
    struct Session: Decodable {
        struct LastMsg: Decodable {
            let text: String?
        }
        let talkerID: Int?
        let lastMsg: LastMsg?
        let atTime: Int?
        let unreadCount: Int?
        private enum CodingKeys: String, CodingKey {
            case talkerID = "talker_id"
            case lastMsg = "last_msg"
            case atTime = "at_time"
            case unreadCount = "unread_count"
        }
    }
    let sessionList: [Session]?
    private enum CodingKeys: String, CodingKey {
        case sessionList = "session_list"
    }
}

private struct IMMessagesPayload: Decodable {
    struct Item: Decodable {
        let msgKey: String?
        let senderUID: Int?
        let timestamp: Int?
        let content: String?
        let msgSeqno: Int?
        private enum CodingKeys: String, CodingKey {
            case msgKey = "msg_key"
            case senderUID = "sender_uid"
            case timestamp, content
            case msgSeqno = "msg_seqno"
        }
    }
    let messages: [Item]?
}

private struct EmptyPayload: Decodable {}

struct MessageUnreadSummary {
    let reply: Int
    let at: Int
    let like: Int
    let sysMsg: Int

    static let zero = MessageUnreadSummary(reply: 0, at: 0, like: 0, sysMsg: 0)
    var total: Int { reply + at + like + sysMsg }
}

private struct MsgFeedUnreadPayload: Decodable {
    let at: Int?
    let like: Int?
    let reply: Int?
    let sysMsg: Int?
    private enum CodingKeys: String, CodingKey {
        case at, like, reply
        case sysMsg = "sys_msg"
    }
}

private struct UserCardPayload: Decodable {
    struct Card: Decodable {
        let name: String?
        let face: String?
    }
    let card: Card?
}

extension BiliService {
    /// 私信会话列表（需要登录 Cookie）
    func imSessions() async -> [IMSession] {
        guard CredentialStore.current != nil else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/session_svr/v1/session_svr/get_sessions",
                query: [
                    "session_type": "1",
                    "group_id": "0",
                    "build": "0",
                    "mobi_app": "web",
                ],
                host: "https://api.vc.bilibili.com",
                as: IMSessionsPayload.self
            )
            guard envelope.code == 0, let list = envelope.data?.sessionList else { return [] }
            return list.compactMap { item in
                guard let talkerID = item.talkerID, talkerID > 0 else { return nil }
                return IMSession(
                    talkerID: talkerID,
                    name: "用户 \(talkerID)",
                    faceURL: "",
                    lastMessage: item.lastMsg?.text ?? "",
                    timestamp: item.atTime ?? 0,
                    unread: item.unreadCount ?? 0
                )
            }
        } catch {
            return []
        }
    }

    func imMessages(talkerID: Int, size: Int = 50) async -> [IMMessage] {
        guard CredentialStore.current != nil else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/svr_sync/v1/svr_sync/fetch_session_msgs",
                query: [
                    "talker_id": "\(talkerID)",
                    "session_type": "1",
                    "size": "\(max(1, size))",
                    "build": "0",
                    "mobi_app": "web",
                ],
                host: "https://api.vc.bilibili.com",
                as: IMMessagesPayload.self
            )
            guard envelope.code == 0, let list = envelope.data?.messages else { return [] }
            return list.compactMap { item in
                guard let key = item.msgKey, !key.isEmpty else { return nil }
                let text = Self.imText(from: item.content)
                guard !text.isEmpty else { return nil }
                return IMMessage(
                    id: key,
                    senderUID: item.senderUID ?? 0,
                    timestamp: item.timestamp ?? 0,
                    text: text,
                    seqno: item.msgSeqno ?? 0
                )
            }.sorted { $0.timestamp < $1.timestamp }
        } catch {
            return []
        }
    }

    func sendIMMessage(talkerID: Int, text: String) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let selfUID = AccountStore.shared.profile.mid
        guard selfUID > 0 else { return .failure("账号信息未加载") }
        let contentData = try? JSONEncoder().encode(["content": text])
        let contentJSON = contentData.flatMap { String(data: $0, encoding: .utf8) } ?? "{\"content\":\"\"}"
        let timestamp = Int(Date().timeIntervalSince1970)
        do {
            let response = try await APIClient.shared.postForm(
                "/web_im/v1/web_im/send_msg",
                form: [
                    "msg[sender_uid]": "\(selfUID)",
                    "msg[receiver_id]": "\(talkerID)",
                    "msg[receiver_type]": "1",
                    "msg[msg_type]": "1",
                    "msg[msg_status]": "0",
                    "msg[content]": contentJSON,
                    "msg[timestamp]": "\(timestamp)",
                ],
                host: "https://api.vc.bilibili.com"
            )
            return response.code == 0 ? .success("已发送") : .failure(response.message ?? "发送失败")
        } catch {
            return .failure("发送失败，请稍后重试")
        }
    }

    /// 用户名片（补全会话昵称与头像）
    func userCard(mid: Int) async -> (name: String, face: String)? {
        guard mid > 0 else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/card",
                query: ["mid": "\(mid)"],
                as: UserCardPayload.self
            )
            guard envelope.code == 0, let card = envelope.data?.card else { return nil }
            return (card.name ?? "用户 \(mid)", card.face ?? "")
        } catch {
            return nil
        }
    }

    /// 私信会话标记已读（真实接口 `/session_svr/v1/session_svr/update_ack`）
    func ackIMSession(talkerID: Int, seqno: Int) async -> Bool {
        guard talkerID > 0, seqno > 0, let credential = CredentialStore.current else { return false }
        let query: [String: String] = [
            "talker_id": "\(talkerID)",
            "session_type": "1",
            "ack_seqno": "\(seqno)",
            "build": "0",
            "mobi_app": "web",
            "csrf_token": credential.biliJCT,
            "csrf": credential.biliJCT,
        ]
        // 优先用表单 POST + csrf（与网页端一致，避免 GET query 被服务端拒绝）
        if let response = try? await APIClient.shared.postForm(
            "/session_svr/v1/session_svr/update_ack",
            form: [
                "talker_id": "\(talkerID)",
                "session_type": "1",
                "ack_seqno": "\(seqno)",
                "build": "0",
                "mobi_app": "web",
                "csrf_token": credential.biliJCT,
            ],
            host: "https://api.vc.bilibili.com"
        ), response.code == 0 {
            return true
        }
        if let envelope = try? await APIClient.shared.envelope(
            "/session_svr/v1/session_svr/update_ack",
            query: query,
            host: "https://api.vc.bilibili.com",
            signed: true,
            as: EmptyPayload.self
        ), envelope.code == 0 {
            return true
        }
        if let envelope = try? await APIClient.shared.envelope(
            "/session_svr/v1/session_svr/update_ack",
            query: query,
            host: "https://api.vc.bilibili.com",
            as: EmptyPayload.self
        ), envelope.code == 0 {
            return true
        }
        return false
    }

    /// 消息中心未读数（真实接口 `/x/msgfeed/unread`：回复 / @ / 点赞 / 系统）
    func msgFeedUnread() async -> MessageUnreadSummary {
        guard CredentialStore.current != nil else { return .zero }
        let query = ["build": "0", "mobi_app": "web", "web_location": "333.1365"]
        var payload: MsgFeedUnreadPayload?
        if let envelope = try? await APIClient.shared.envelope(
            "/x/msgfeed/unread", query: query, signed: true, as: MsgFeedUnreadPayload.self
        ), envelope.code == 0 {
            payload = envelope.data
        }
        if payload == nil,
           let envelope = try? await APIClient.shared.envelope(
            "/x/msgfeed/unread", query: query, as: MsgFeedUnreadPayload.self
           ), envelope.code == 0 {
            payload = envelope.data
        }
        guard let payload else { return .zero }
        return MessageUnreadSummary(
            reply: payload.reply ?? 0,
            at: payload.at ?? 0,
            like: payload.like ?? 0,
            sysMsg: payload.sysMsg ?? 0
        )
    }

    private static func imText(from raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        if let data = raw.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let content = object["content"] as? String { return content }
            if let title = object["title"] as? String { return title }
            return ""
        }
        return raw
    }
}


// MARK: - 消息中心（回复 / @ / 点赞）

private struct MsgUser: Decodable {
    let mid: Int?
    let nickname: String?
    let avatar: String?
}

private struct MsgReplyPayload: Decodable {
    struct Content: Decodable {
        let sourceContent: String?
        let targetReplyContent: String?
        let business: String?
        let nativeUri: String?
        private enum CodingKeys: String, CodingKey {
            case sourceContent = "source_content"
            case targetReplyContent = "target_reply_content"
            case business
            case nativeUri = "native_uri"
        }
    }
    struct Item: Decodable {
        let id: Int?
        let user: MsgUser?
        let item: Content?
        let replyTime: Int?
        private enum CodingKeys: String, CodingKey {
            case id, user, item
            case replyTime = "reply_time"
        }
    }
    let items: [Item]?
}

private struct MsgAtPayload: Decodable {
    struct Content: Decodable {
        let sourceContent: String?
        let business: String?
        let nativeUri: String?
        private enum CodingKeys: String, CodingKey {
            case sourceContent = "source_content"
            case business
            case nativeUri = "native_uri"
        }
    }
    struct Item: Decodable {
        let id: Int?
        let user: MsgUser?
        let item: Content?
        let atTime: Int?
        private enum CodingKeys: String, CodingKey {
            case id, user, item
            case atTime = "at_time"
        }
    }
    let items: [Item]?
}

private struct MsgLikePayload: Decodable {
    struct Content: Decodable {
        let title: String?
        let business: String?
        let nativeUri: String?
        private enum CodingKeys: String, CodingKey {
            case title, business
            case nativeUri = "native_uri"
        }
    }
    struct Item: Decodable {
        let id: Int?
        let users: [MsgUser]?
        let item: Content?
        let counts: Int?
        let likeTime: Int?
        private enum CodingKeys: String, CodingKey {
            case id, users, item, counts
            case likeTime = "like_time"
        }
    }
    struct Group: Decodable {
        let items: [Item]?
    }
    let latest: Group?
    let total: Group?
}

extension BiliService {
    func messageReplies() async -> [MessageFeedItem] {
        guard CredentialStore.current != nil else { return [] }
        let query = ["platform": "web", "mobi_app": "web", "build": "0", "web_location": "333.40164"]
        let payload: MsgReplyPayload? = await fetchMsgFeed("/x/msgfeed/reply", query: query, as: MsgReplyPayload.self)
        return (payload?.items ?? []).map { item in
            let user = item.user
            let text = (item.item?.targetReplyContent?.isEmpty == false
                        ? item.item?.targetReplyContent
                        : item.item?.sourceContent) ?? ""
            return MessageFeedItem(
                id: "reply-\(item.id ?? 0)-\(item.replyTime ?? 0)",
                author: user?.nickname ?? "用户",
                avatar: user?.avatar ?? "",
                text: text,
                source: item.item?.business ?? "评论区",
                timeText: Self.relativeTime(item.replyTime ?? 0),
                kind: "回复",
                targetURL: Self.webURL(from: item.item?.nativeUri)
            )
        }
    }

    func messageAts() async -> [MessageFeedItem] {
        guard CredentialStore.current != nil else { return [] }
        let query = ["platform": "web", "mobi_app": "web", "build": "0", "web_location": "333.40164"]
        let payload: MsgAtPayload? = await fetchMsgFeed("/x/msgfeed/at", query: query, as: MsgAtPayload.self)
        return (payload?.items ?? []).map { item in
            let user = item.user
            return MessageFeedItem(
                id: "at-\(item.id ?? 0)-\(item.atTime ?? 0)",
                author: user?.nickname ?? "用户",
                avatar: user?.avatar ?? "",
                text: item.item?.sourceContent ?? "",
                source: item.item?.business ?? "评论区",
                timeText: Self.relativeTime(item.atTime ?? 0),
                kind: "@我",
                targetURL: Self.webURL(from: item.item?.nativeUri)
            )
        }
    }

    func messageLikes() async -> [MessageFeedItem] {
        guard CredentialStore.current != nil else { return [] }
        let query = ["platform": "web", "mobi_app": "web", "build": "0", "web_location": "333.40164"]
        let payload: MsgLikePayload? = await fetchMsgFeed("/x/msgfeed/like", query: query, as: MsgLikePayload.self)
        let items = payload?.total?.items ?? payload?.latest?.items ?? []
        return items.map { item in
            let users = item.users ?? []
            let author = users.first?.nickname ?? "用户"
            let more = users.count > 1 ? " 等 \(max(item.counts ?? users.count, users.count)) 人" : ""
            return MessageFeedItem(
                id: "like-\(item.id ?? 0)-\(item.likeTime ?? 0)",
                author: author + more,
                avatar: users.first?.avatar ?? "",
                text: item.item?.title ?? "赞了你的内容",
                source: item.item?.business ?? "点赞",
                timeText: Self.relativeTime(item.likeTime ?? 0),
                kind: "点赞",
                targetURL: Self.webURL(from: item.item?.nativeUri)
            )
        }
    }

    private func fetchMsgFeed<T: Decodable>(_ path: String, query: [String: String], as type: T.Type) async -> T? {
        if let envelope = try? await APIClient.shared.envelope(path, query: query, signed: true, as: T.self),
           envelope.code == 0, let data = envelope.data {
            return data
        }
        if let envelope = try? await APIClient.shared.envelope(path, query: query, as: T.self),
           envelope.code == 0, let data = envelope.data {
            return data
        }
        return nil
    }

    private static func webURL(from raw: String?) -> URL? {
        guard let raw, !raw.isEmpty else { return nil }
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") {
            return URL(string: raw)
        }
        let prefix = "bilibili://"
        guard raw.hasPrefix(prefix) else { return nil }
        let path = String(raw.dropFirst(prefix.count))
        let parts = path.split(separator: "/")
        guard parts.count >= 2 else { return nil }
        let kind = String(parts[0])
        let id = String(parts[1])
        switch kind {
        case "video":
            return URL(string: "https://www.bilibili.com/video/av\(id)")
        case "article":
            return URL(string: "https://www.bilibili.com/read/cv\(id)")
        case "live":
            return URL(string: "https://live.bilibili.com/\(id)")
        case "opus", "dynamic":
            return URL(string: "https://t.bilibili.com/\(id)")
        default:
            return nil
        }
    }

    private static func relativeTime(_ timestamp: Int) -> String {
        guard timestamp > 0 else { return "" }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            let minutes = calendar.dateComponents([.minute], from: date, to: Date()).minute ?? 0
            if minutes < 1 { return "刚刚" }
            if minutes < 60 { return "\(minutes) 分钟前" }
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: date)
        }
        if calendar.isDateInYesterday(date) { return "昨天" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd"
        return formatter.string(from: date)
    }
}
