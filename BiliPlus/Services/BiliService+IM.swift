import Foundation

private struct IMSessionsPayload: Decodable {
    struct Session: Decodable {
        struct LastMsg: Decodable {
            let text: String?
            let content: String?
            let msgType: Int?
            private enum CodingKeys: String, CodingKey {
                case text, content
                case msgType = "msg_type"
            }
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
        struct LevelInfo: Decodable {
            let currentLevel: Int?
            private enum CodingKeys: String, CodingKey { case currentLevel = "current_level" }
        }
        struct VIP: Decodable {
            let type: Int?
            let status: Int?
        }
        let name: String?
        let face: String?
        let levelInfo: LevelInfo?
        let vip: VIP?
        private enum CodingKeys: String, CodingKey {
            case name, face, vip
            case levelInfo = "level_info"
        }
    }
    let card: Card?
}

extension BiliService {
    /// 私信会话列表（需要登录 Cookie）
    func imSessions() async -> [IMSession] {
        guard CredentialStore.current != nil else { return [] }
        do {
            // get_sessions 需要 WBI 签名（w_rid/wts），参数与网页端一致
            let query: [String: String] = [
                "session_type": "1",
                "group_id": "0",
                "group_fold": "1",
                "unfold_fold": "0",
                "sort_rule": "2",
                "build": "0",
                "mobi_app": "web",
            ]
            let envelope = try await APIClient.shared.envelope(
                "/session_svr/v1/session_svr/get_sessions",
                query: query,
                host: "https://api.vc.bilibili.com",
                signed: true,
                as: IMSessionsPayload.self
            )
            let rawList = envelope.data?.sessionList ?? []
            let withContent = rawList.filter { !($0.lastMsg?.content ?? "").isEmpty }.count
            NSLog("%@", "[IM] get_sessions signed=true code=\(envelope.code) message=\(envelope.message ?? "") sessions=\(rawList.count) withLastMsgContent=\(withContent) keys=\(rawList.first.map { Mirror(reflecting: $0).children.compactMap { $0.label }.joined(separator: ",") } ?? "none")")
            guard envelope.code == 0, let list = envelope.data?.sessionList else { return [] }
            return list.compactMap { item in
                guard let talkerID = item.talkerID, talkerID > 0 else { return nil }
                // last_msg.content 是 JSON 字符串（如 {"content":"你好"}），text 字段可能是纯文本，两者都兼容
                let raw = item.lastMsg?.content ?? item.lastMsg?.text
                let summary = Self.imDisplayText(from: raw, msgType: item.lastMsg?.msgType)
                return IMSession(
                    talkerID: talkerID,
                    name: "用户 \(talkerID)",
                    faceURL: "",
                    lastMessage: summary,
                    timestamp: item.atTime ?? 0,
                    unread: item.unreadCount ?? 0
                )
            }
        } catch {
            NSLog("%@", "[IM] get_sessions signed=true error=\(error.localizedDescription)")
            return []
        }
    }

    func imMessages(talkerID: Int, size: Int = 50) async -> [IMMessage] {
        guard CredentialStore.current != nil else { return [] }
        do {
            // fetch_session_msgs 需要 WBI 签名 + sender_device_id / web_location 参数
            let query: [String: String] = [
                "talker_id": "\(talkerID)",
                "session_type": "1",
                "size": "\(max(1, size))",
                "sender_device_id": "1",
                "build": "0",
                "mobi_app": "web",
                "web_location": "333.1296",
            ]
            // 不用 Decodable 强类型：该接口的 msg_key / msg_seqno / sender_uid / timestamp 在不同账号下
            // 可能是 JSON 数字也可能是字符串（int64 的 proto3 JSON 编码），强类型会 typeMismatch 导致整包解码失败。
            // 这里取原始 Data 后用 JSONSerialization 宽松解析，失败时把原始 JSON 片段与字段类型打进日志。
            let data = try await APIClient.shared.getData(
                "/svr_sync/v1/svr_sync/fetch_session_msgs",
                query: query,
                host: "https://api.vc.bilibili.com",
                signed: true
            )
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                NSLog("%@", "[IM] fetch_session_msgs talker=\(talkerID) non-object json head=\(Self.jsonSnippet(data))")
                return []
            }
            let code = Self.intValue(root["code"]) ?? -1
            let message = (root["message"] as? String) ?? ""
            let payload = root["data"] as? [String: Any]
            let rawArray = payload?["messages"] as? [Any]
            guard code == 0, let rawArray else {
                NSLog("%@", "[IM] fetch_session_msgs talker=\(talkerID) signed=true code=\(code) message=\(message) dataType=\(Self.typeName(root["data"])) messagesType=\(Self.typeName(payload?["messages"])) raw=\(Self.jsonSnippet(data))")
                return []
            }
            let dicts = rawArray.compactMap { $0 as? [String: Any] }
            let firstKeys = dicts.first.map { $0.keys.sorted().joined(separator: ",") } ?? "none"
            let firstTypes = dicts.first.map { dict in
                ["msg_key", "msg_seqno", "sender_uid", "timestamp", "msg_type", "content"]
                    .map { "\($0):\(Self.typeName(dict[$0]))" }
                    .joined(separator: ",")
            } ?? "none"
            NSLog("%@", "[IM] fetch_session_msgs talker=\(talkerID) signed=true code=\(code) message=\(message) raw=\(rawArray.count) decoded=\(dicts.count) keys=\(firstKeys) types=\(firstTypes)")
            var result: [IMMessage] = []
            for item in dicts {
                guard let key = Self.stringValue(item["msg_key"]) ?? Self.stringValue(item["msg_seqno"]), !key.isEmpty else { continue }
                let msgType = Self.intValue(item["msg_type"])
                let senderUID = Self.intValue(item["sender_uid"]) ?? 0
                let text = Self.imDisplayText(from: Self.stringValue(item["content"]), msgType: msgType)
                guard !text.isEmpty else { continue }
                result.append(IMMessage(
                    id: key,
                    senderUID: senderUID,
                    timestamp: Self.intValue(item["timestamp"]) ?? 0,
                    text: text,
                    seqno: Self.intValue(item["msg_seqno"]) ?? 0,
                    isSystemTip: Self.isIMSystemTip(msgType: msgType, senderUID: senderUID, text: text)
                ))
            }
            return result.sorted { $0.timestamp < $1.timestamp }
        } catch {
            NSLog("%@", "[IM] fetch_session_msgs talker=\(talkerID) error=\(error.localizedDescription) detail=\(String(reflecting: error))")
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

    /// 动态 UP 主等级与大会员信息（`/x/web-interface/card` 的 card.level_info / card.vip）
    func userBadge(mid: Int) async -> AuthorBadge? {
        guard mid > 0 else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/card",
                query: ["mid": "\(mid)"],
                as: UserCardPayload.self
            )
            guard envelope.code == 0, let card = envelope.data?.card else { return nil }
            let level = card.levelInfo?.currentLevel ?? 0
            let isVip = (card.vip?.status ?? 0) == 1
            return AuthorBadge(level: level, isVip: isVip)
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
        // 与参考实现一致：GET + WBI 签名（w_rid/wts）+ csrf_token/csrf。每次尝试都把 code/message 打进日志。
        do {
            let envelope = try await APIClient.shared.envelope(
                "/session_svr/v1/session_svr/update_ack",
                query: query,
                host: "https://api.vc.bilibili.com",
                signed: true,
                as: EmptyPayload.self
            )
            NSLog("%@", "[IM] update_ack GET signed=true talker=\(talkerID) seqno=\(seqno) code=\(envelope.code) message=\(envelope.message ?? "")")
            if envelope.code == 0 { return true }
        } catch {
            NSLog("%@", "[IM] update_ack GET signed=true talker=\(talkerID) seqno=\(seqno) error=\(error.localizedDescription)")
        }
        do {
            let response = try await APIClient.shared.postForm(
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
            )
            NSLog("%@", "[IM] update_ack POST talker=\(talkerID) seqno=\(seqno) code=\(response.code) message=\(response.message ?? "")")
            if response.code == 0 { return true }
        } catch {
            NSLog("%@", "[IM] update_ack POST talker=\(talkerID) seqno=\(seqno) error=\(error.localizedDescription)")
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

    /// 宽松解析数字/字符串字段（B 站 int64 字段有时是 JSON 数字，有时是字符串）。
    private static func intValue(_ any: Any?) -> Int? {
        guard let any, !(any is NSNull) else { return nil }
        if let number = any as? NSNumber { return number.intValue }
        if let string = any as? String {
            return Int(string.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }

    private static func stringValue(_ any: Any?) -> String? {
        guard let any, !(any is NSNull) else { return nil }
        if let string = any as? String { return string }
        if let number = any as? NSNumber { return number.stringValue }
        return nil
    }

    private static func typeName(_ any: Any?) -> String {
        guard let any else { return "nil" }
        if any is NSNull { return "null" }
        if any is String { return "String" }
        if let number = any as? NSNumber {
            return CFGetTypeID(number) == CFBooleanGetTypeID() ? "Bool" : "Number"
        }
        if any is [Any] { return "Array" }
        if any is [String: Any] { return "Object" }
        return String(describing: type(of: any))
    }

    private static func jsonSnippet(_ data: Data, limit: Int = 500) -> String {
        let text = (String(data: data, encoding: .utf8) ?? "")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
        return text.count > limit ? String(text.prefix(limit)) + "…" : text
    }

    /// 是否私信系统提示：msg_type 18（系统提示）/ 10（系统消息）、发送者为 0，或正文是平台固定提示语。
    /// 这类消息由平台插入，不是对话气泡，界面需要居中展示。
    static func isIMSystemTip(msgType: Int?, senderUID: Int, text: String) -> Bool {
        if msgType == 18 || msgType == 10 || senderUID == 0 { return true }
        let hints = ["对方关注或回复你之前", "对方主动回复或关注你前", "你只能发送1条文字消息", "你只能发送一条文字消息"]
        return hints.contains { text.contains($0) }
    }

    /// 私信消息正文：兼容纯文本、{"content":"…"}、{"title":…,"text":…}、分段文本数组等结构；解析不出时按消息类型给占位。
    private static func imDisplayText(from raw: String?, msgType: Int?) -> String {
        let parsed = imText(from: raw)
        if !parsed.isEmpty { return parsed }
        switch msgType ?? 0 {
        case 2: return "[图片]"
        case 6: return "[表情]"
        case 7: return "[分享]"
        case 10: return "[系统消息]"
        case 18: return "[系统提示]"
        default: return "[消息]"
        }
    }

    private static func imText(from raw: String?, depth: Int = 0) -> String {
        guard let raw, !raw.isEmpty, depth < 4 else { return "" }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = trimmed.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) else {
            return trimmed
        }
        // 二次编码的 JSON 字符串（如 {"content":"[{\"text\":\"…\"}]"} 或 "\"[{…}]\""）继续向内解析
        if let string = object as? String {
            let nested = imText(from: string, depth: depth + 1)
            return nested.isEmpty ? string : nested
        }
        if let dict = object as? [String: Any] {
            if let content = dict["content"] as? String, !content.isEmpty {
                let nested = imText(from: content, depth: depth + 1)
                return nested.isEmpty ? content : nested
            }
            if let segments = dict["content"] as? [[String: Any]] {
                let parts = segments.compactMap { $0["text"] as? String ?? $0["content"] as? String }.filter { !$0.isEmpty }
                if !parts.isEmpty { return parts.joined(separator: "\n") }
            }
            if let text = dict["text"] as? String, !text.isEmpty {
                if let title = dict["title"] as? String, !title.isEmpty, title != text {
                    return "\(title)\n\(text)"
                }
                return text
            }
            if let title = dict["title"] as? String, !title.isEmpty { return title }
            if let msg = dict["msg"] as? String, !msg.isEmpty { return msg }
            if let nested = dict["content"] as? [String: Any] {
                if let text = nested["text"] as? String, !text.isEmpty { return text }
                if let title = nested["title"] as? String, !title.isEmpty { return title }
            }
            return ""
        }
        // 系统提示：content 直接是分段数组，如 [{"text":"对方关注或回复你之前，你只能发送1条文字消息","color_day":"…"}]
        if let segments = object as? [[String: Any]] {
            let parts = segments.compactMap { $0["text"] as? String ?? $0["content"] as? String }.filter { !$0.isEmpty }
            if !parts.isEmpty { return parts.joined(separator: "\n") }
            return ""
        }
        return trimmed
    }

    /// 诊断（`--probe-imtext`）：不依赖登录，验证私信正文解析对系统提示数组、二次编码等形态的输出
    static func probeIMText() -> String {
        let samples: [(String, String)] = [
            ("array-system-tip", "[{\"text\":\"对方关注或回复你之前，你只能发送1条文字消息\",\"color_day\":\"#9499A0\",\"color_nig\":\"#9499A0\"}]"),
            ("array-multi-segment", "[{\"text\":\"第一段\"},{\"text\":\"第二段\"}]"),
            ("wrapped-content-array", "{\"content\":[{\"text\":\"第一段\"},{\"text\":\"第二段\"}]}"),
            ("double-encoded", "{\"content\":\"[{\\\"text\\\":\\\"对方关注或回复你之前，你只能发送1条文字消息\\\"}]\"}"),
            ("plain-content", "{\"content\":\"你好\"}"),
            ("plain-text", "hello"),
            ("title-text", "{\"title\":\"通知\",\"text\":\"正文\"}"),
            ("unknown-object", "{\"foo\":\"bar\"}")
        ]
        var lines: [String] = []
        for (name, raw) in samples {
            let text = imDisplayText(from: raw, msgType: 18)
            lines.append("[\(name)] \(text.replacingOccurrences(of: "\n", with: "\\n"))")
        }
        return lines.joined(separator: "\n")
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
