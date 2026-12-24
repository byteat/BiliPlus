import Foundation

/// 离线演示数据：无网络 / 未登录时 App 仍可完整浏览交互
enum DemoData {
    static let videos: [Video] = [
        video("BV1demo00001", "外观变了，值得买吗？新一代旗舰深度评测", "影视飓风", 1540, 15575000, 686000, 275, 5, "科技数码", 1),
        video("BV1demo00002", "带着 100 万，我们揭开了赌场的秘密", "影视飓风", 3229, 5171000, 22000, 53, 2, "社会纪实", 2),
        video("BV1demo00003", "小企鹅独自在家的一天", "赫血鼠南希", 160, 30000, 163, 22, 3, "动画", 3),
        video("BV1demo00004", "World's Smallest Violin · 猫和老鼠手游", "是静谧之风吖", 181, 319000, 275, 14, 4, "音乐", 5),
        video("BV1demo00005", "我邀请了 100 位画师给我 OC 绘画接龙", "鲲酱 Narwhal", 296, 563000, 237, 13, 5, "绘画", 6),
        video("BV1demo00006", "从零开始学 SwiftUI：液态玻璃完全指南", "代码 observable", 1080, 128000, 890, 1, 6, "编程", 7),
        video("BV1demo00007", "独自骑行 1200 公里，去看海边的日出", "在路上的阿澈", 742, 892000, 4521, 8, 7, "旅行", 8),
        video("BV1demo00008", "把老房子改造成玻璃书屋，全过程记录", "木匠小张", 1260, 2100000, 13800, 30, 8, "生活", 9),
        video("BV1demo00009", "一镜到底：城市夜景延时摄影", "光影研究所", 245, 768000, 3200, 11, 9, "摄影", 10),
        video("BV1demo00010", "用 3D 打印做一台能跑的迷你车", "造物实验室", 512, 432000, 1900, 18, 10, "手工", 11),
        video("BV1demo00011", "无广告无跟踪：第三方客户端体验报告", "应用观察室", 388, 98000, 740, 4, 11, "软件", 12),
        video("BV1demo00012", "我家猫今天又占领了键盘", "橘猫日常", 95, 2340000, 12000, 1, 12, "萌宠", 13),
    ]

    static let comments: [Comment] = [
        Comment(id: 900001, author: "影视飓风", level: 6, isUploader: true, isPinned: true,
                content: "手机壳和课程都给大家准备好了，感兴趣的话可以来看看～\nhttps://example.com/mall",
                timeText: "251 天前", location: "浙江", likes: 9687),
        Comment(id: 900002, author: "WDDQCH", level: 6,
                content: "不是很懂手机，但我知道老妈会喜欢。这个外观真的很有辨识度，拿在手里质感也不错。",
                timeText: "173 天前", location: "江苏", likes: 209,
                replies: [Comment(id: 900202, author: "影视飓风", level: 6, isUploader: true,
                                  content: "谢谢支持！下一期想看什么内容可以在评论区告诉我们。", likes: 45)]),
        Comment(id: 900003, author: "润发润发周", level: 5,
                content: "不怕你们笑话😂，我现在唯一的社交就是发评论，每当看到有人回复就会高兴半天😂😂😂 这个我是真想要！哈哈😆",
                timeText: "3 天前", location: "湖北", likes: 113),
        Comment(id: 900004, author: "刘波拉波波拉吧", level: 5,
                content: "听筒的位置是不是挪了一点？", timeText: "12 小时前", location: "湖南", likes: 36),
        Comment(id: 900005, author: "-祝青山-", level: 6,
                content: "这期节奏很好，信息密度高但不觉得累，支持长视频！",
                timeText: "昨天", location: "广东", likes: 882),
    ]

    static let dynamics: [DynamicItem] = [
        DynamicItem(id: "dyn1", author: "原神", avatar: "", timeText: "2 小时前",
                    text: "#原神# #月之六# 旅行者好呀～「月之六」版本即将开启，一起来看看新版本中有哪些活动吧！",
                    imageURLs: [], video: nil, likes: 8900, comments: 1400, shares: 44, followed: true, kind: .comprehensive),
        DynamicItem(id: "dyn2", author: "原神", avatar: "", timeText: "5 小时前",
                    text: "#原神# #千风凝滞之隙# 亲爱的旅行者，限时区域内完成探索任务，可额外获得原石奖励。",
                    imageURLs: [], video: nil, likes: 2100, comments: 320, shares: 12, followed: true, kind: .comprehensive),
        DynamicItem(id: "dyn3", author: "影视飓风", avatar: "", timeText: "昨天",
                    text: "新一期评测已上线，欢迎在评论区聊聊你的看法。",
                    imageURLs: [], video: videos[0], likes: 12600, comments: 2300, shares: 780, followed: true, kind: .video),
        DynamicItem(id: "dyn4", author: "代码 observable", avatar: "", timeText: "2 天前",
                    text: "液态玻璃的三种形态：标准、清澈、染色。你更喜欢哪一种？",
                    imageURLs: [], video: videos[5], likes: 980, comments: 120, shares: 30, followed: true, kind: .video),
    ]

    /// id 使用 B 站真实的 rid，分区详情页据此拉取该分区排行榜
    static let categories: [Category] = [
        Category(id: 1005, name: "动画", symbol: "sparkles", tint: "#FF7BA9", videos: Array(videos[2...4])),
        Category(id: 1003, name: "音乐", symbol: "music.note", tint: "#7C6BFF", videos: [videos[3]]),
        Category(id: 1004, name: "舞蹈", symbol: "figure.dance", tint: "#FF6FB5", videos: [videos[6]]),
        Category(id: 1008, name: "游戏", symbol: "gamecontroller.fill", tint: "#36C5A7", videos: [videos[4]]),
        Category(id: 1010, name: "知识", symbol: "book.closed.fill", tint: "#4A90E2", videos: [videos[5]]),
        Category(id: 1012, name: "科技", symbol: "cpu.fill", tint: "#5AC8FA", videos: [videos[0], videos[10]]),
        Category(id: 1018, name: "运动", symbol: "figure.run", tint: "#00B894", videos: [videos[6]]),
        Category(id: 1013, name: "汽车", symbol: "car.fill", tint: "#E17055", videos: [videos[8]]),
        Category(id: 1020, name: "美食", symbol: "fork.knife", tint: "#FF9F43", videos: [videos[7]]),
        Category(id: 1024, name: "动物", symbol: "pawprint.fill", tint: "#FDCB6E", videos: [videos[11]]),
        Category(id: 1007, name: "鬼畜", symbol: "waveform.path.ecg", tint: "#6C5CE7", videos: [videos[3]]),
        Category(id: 1014, name: "时尚", symbol: "tshirt.fill", tint: "#FD79A8", videos: [videos[7]]),
        Category(id: 1002, name: "娱乐", symbol: "theatermasks.fill", tint: "#A29BFE", videos: [videos[1]]),
        Category(id: 1001, name: "影视", symbol: "film.fill", tint: "#E17055", videos: [videos[0], videos[1]]),
    ]

    static let liveTitles = ["直播中：午夜聊天室", "游戏实况：新版本首通", "音乐电台：点歌环节", "手工直播：玻璃书屋进度"]

    static let danmakuTexts = [
        "前端开发新篇章", "外观变了，值得买吗", "666", "哈哈哈哈哈", "这也太强了",
        "打卡", "已三连", "来了来了", "画质真好", "学到了", "前排", "高能预警",
    ]

    private static func video(
        _ bvid: String,
        _ title: String,
        _ author: String,
        _ duration: Int,
        _ views: Int,
        _ danmaku: Int,
        _ daysAgo: Int,
        _ seed: Int,
        _ tag: String,
        _ uploaderID: Int
    ) -> Video {
        let videoID = 100000 + seed
        let pageCount = min(3, seed % 3 + 1)
        var pageList: [VideoPage] = []
        for index in 1...pageCount {
            let cidValue = 200000 + seed * 10 + index
            let partName = "P\(index) \(tag)"
            pageList.append(VideoPage(cid: cidValue, page: index, part: partName, duration: duration / 3))
        }

        let published = Date().addingTimeInterval(-Double(daysAgo) * 86400)
        let faceURL = "https://i.pravatar.cc/120?img=\(seed + 10)"
        let coverURL = "https://picsum.photos/seed/biliplus\(seed)/640/360"
        let stats = VideoStats(
            view: views,
            danmaku: danmaku,
            reply: danmaku / 3,
            like: views / 12,
            coin: views / 40,
            favorite: views / 25,
            share: views / 80
        )
        let uploader = Uploader(id: 0, name: author, face: faceURL)
        let desc = "这是一段用于演示的简介：\(tag)。\n本 App 为独立实现的 SwiftUI 学习项目，演示数据来自本地样例，视频封面为占位图。"

        return Video(
            bvid: bvid,
            aid: videoID,
            cid: 200000 + seed,
            title: title,
            coverURL: coverURL,
            description: desc,
            duration: duration,
            publishedAt: published,
            uploader: uploader,
            stats: stats,
            pages: pageList
        )
    }


    // MARK: - 商店/GitHub 展示专用假数据（--demo-screenshots，完全不涉及真实账号）

    static var isScreenshotDemoMode: Bool {
        ProcessInfo.processInfo.arguments.contains("--demo-screenshots")
    }

    static let screenshotProfile = AccountProfile(
        mid: 10000001, name: "示例用户小蓝", avatar: "", level: 5,
        coins: 486, followers: 1280, following: 86,
        exp: 6420, nextExp: 10800, isVip: true
    )

    static let screenshotVideos: [Video] = [
        video("BV1demo10001", "示例视频：清晨海边的第一缕阳光与延时摄影", "示例UP主·星野", 620, 128000, 3600, 101, 21, "摄影", 101),
        video("BV1demo10002", "示例视频：从零搭建一张原木书桌的完整记录", "示例UP主·木白", 1140, 86400, 2100, 102, 22, "生活", 102),
        video("BV1demo10003", "示例视频：城市夜骑四十公里路线分享", "示例UP主·阿澈", 780, 54200, 1200, 103, 23, "运动", 103),
        video("BV1demo10004", "示例视频：手冲咖啡的水温与研磨度对比实验", "示例UP主·小满", 460, 43900, 980, 104, 24, "美食", 104),
        video("BV1demo10005", "示例视频：夏日星空露营与银河观测笔记", "示例UP主·云帆", 890, 72100, 1800, 105, 25, "户外", 105),
        video("BV1demo10006", "示例视频：三分钟学会用 SwiftUI 做液态玻璃卡片", "示例UP主·代码小猫", 185, 96000, 2600, 106, 26, "科技", 106),
    ]

    static let screenshotHistory: [HistoryEntry] = [
        HistoryEntry(id: "sh1", video: screenshotVideos[0], watchedAt: Date(), progress: 0.42, duration: Double(screenshotVideos[0].duration)),
        HistoryEntry(id: "sh2", video: screenshotVideos[1], watchedAt: Date(), progress: 0.68, duration: Double(screenshotVideos[1].duration)),
        HistoryEntry(id: "sh3", video: screenshotVideos[3], watchedAt: Date(), progress: 0.25, duration: Double(screenshotVideos[3].duration)),
    ]

    static let screenshotDynamics: [DynamicItem] = [
        DynamicItem(id: "sdyn1", author: "示例UP主·星野", avatar: "", timeText: "18 分钟前",
                    text: "示例动态：今天把新镜头带去海边试拍，日落前后的二十分钟光线最好看。",
                    imageURLs: [], video: screenshotVideos[0], likes: 1240, comments: 86, shares: 32, followed: true, kind: .comprehensive, authorMid: 9000001),
        DynamicItem(id: "sdyn2", author: "示例UP主·阿澈", avatar: "", timeText: "2 小时前",
                    text: "示例动态：夜骑路线重新规划好了，全程路灯充足，补给点也标在图上了，周末见！",
                    imageURLs: [], video: nil, likes: 368, comments: 42, shares: 9, followed: true, kind: .comprehensive, authorMid: 9000002),
        DynamicItem(id: "sdyn3", author: "示例UP主·木白", avatar: "", timeText: "5 小时前",
                    text: "示例视频更新：原木书桌制作全记录已发布，附详细的尺寸图与打磨参数。",
                    imageURLs: [], video: screenshotVideos[1], likes: 892, comments: 63, shares: 41, followed: true, kind: .video, authorMid: 9000003),
        DynamicItem(id: "sdyn4", author: "示例UP主·小满", avatar: "", timeText: "昨天",
                    text: "示例动态：咖啡烘焙度不同，水温还是要跟着调整，深烘浅烘各试了三杯。",
                    imageURLs: [], video: nil, likes: 256, comments: 19, shares: 5, followed: false, kind: .comprehensive, authorMid: 9000004),
    ]
}
