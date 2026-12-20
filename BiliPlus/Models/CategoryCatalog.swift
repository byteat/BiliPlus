import Foundation

/// 完整分区目录（对齐 B 站主分区），供分区页展示
enum CategoryCatalog {
    static let all: [Category] = [
        Category(id: 1, name: "动画", symbol: "sparkles", tint: "#FF7BA9", videos: []),
        Category(id: 24, name: "音乐", symbol: "music.note", tint: "#7C6BFF", videos: []),
        Category(id: 25, name: "舞蹈", symbol: "figure.dance", tint: "#FF6FB5", videos: []),
        Category(id: 27, name: "游戏", symbol: "gamecontroller.fill", tint: "#36C5A7", videos: []),
        Category(id: 36, name: "知识", symbol: "book.closed.fill", tint: "#4A90E2", videos: []),
        Category(id: 188, name: "科技", symbol: "cpu.fill", tint: "#5AC8FA", videos: []),
        Category(id: 234, name: "运动", symbol: "figure.run", tint: "#00B894", videos: []),
        Category(id: 223, name: "汽车", symbol: "car.fill", tint: "#E17055", videos: []),
        Category(id: 211, name: "美食", symbol: "fork.knife", tint: "#FF9F43", videos: []),
        Category(id: 217, name: "动物圈", symbol: "pawprint.fill", tint: "#FDCB6E", videos: []),
        Category(id: 119, name: "鬼畜", symbol: "waveform.path.ecg", tint: "#6C5CE7", videos: []),
        Category(id: 155, name: "时尚", symbol: "tshirt.fill", tint: "#FD79A8", videos: []),
        Category(id: 202, name: "资讯", symbol: "newspaper.fill", tint: "#54A0FF", videos: []),
        Category(id: 129, name: "娱乐", symbol: "theatermasks.fill", tint: "#A29BFE", videos: []),
        Category(id: 181, name: "影视", symbol: "film.fill", tint: "#E17055", videos: []),
        Category(id: 177, name: "纪录片", symbol: "play.rectangle.fill", tint: "#26A69A", videos: []),
        Category(id: 23, name: "电影", symbol: "film.stack.fill", tint: "#EF5350", videos: []),
        Category(id: 11, name: "电视剧", symbol: "tv.fill", tint: "#AB47BC", videos: []),
    ]
}
