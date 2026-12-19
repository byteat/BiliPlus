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

    var timeText: String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}
