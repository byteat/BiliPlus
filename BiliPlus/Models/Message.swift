import Foundation

struct IMSession: Identifiable, Hashable {
    let talkerID: Int
    let name: String
    let faceURL: String
    let lastMessage: String
    let timestamp: Int
    let unread: Int

    var id: Int { talkerID }

    var timeText: String {
        guard timestamp > 0 else { return "" }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "HH:mm"
        } else if Calendar.current.isDateInYesterday(date) {
            formatter.dateFormat = "昨天"
        } else {
            formatter.dateFormat = "MM-dd"
        }
        return formatter.string(from: date)
    }
}

struct IMMessage: Identifiable, Hashable {
    let id: String
    let senderUID: Int
    let timestamp: Int
    let text: String
    var seqno: Int = 0

    var timeText: String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}


enum MessageTab: String, CaseIterable, Identifiable {
    case im = "私信"
    case reply = "回复"
    case at = "@我的"
    case like = "收到的赞"

    var id: String { rawValue }
}

struct MessageFeedItem: Identifiable, Hashable {
    let id: String
    let author: String
    let avatar: String
    let text: String
    let source: String
    let timeText: String
    let kind: String
    let targetURL: URL?
}
