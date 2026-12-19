import Foundation

struct SearchUser: Identifiable, Hashable {
    let id: Int
    let name: String
    let face: String
    let sign: String
    let fans: Int
    let videos: Int
}

struct SearchArticle: Identifiable, Hashable {
    let id: Int
    let title: String
    let desc: String
    let cover: String
    let view: Int
    let category: String

    var url: URL? {
        URL(string: "https://www.bilibili.com/read/cv\(id)")
    }
}
