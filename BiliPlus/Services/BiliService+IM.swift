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
        private enum CodingKeys: String, CodingKey {
            case msgKey = "msg_key"
            case senderUID = "sender_uid"
            case timestamp, content
        }
    }
    let messages: [Item]?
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
                    text: text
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
