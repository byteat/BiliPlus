import Foundation

// MARK: - 格式化工具

func compactNumber(_ value: Int) -> String {
    switch value {
    case 10_000..<100_000_000:
        let v = Double(value) / 10_000
        return String(format: v >= 100 ? "%.0f万" : "%.1f万", v)
    case 100_000_000...:
        return String(format: "%.1f亿", Double(value) / 100_000_000)
    default:
        return "\(value)"
    }
}

func timeText(_ seconds: Int) -> String {
    let s = max(0, seconds)
    let h = s / 3600
    let m = (s % 3600) / 60
    let sec = s % 60
    return h > 0
        ? String(format: "%d:%02d:%02d", h, m, sec)
        : String(format: "%02d:%02d", m, sec)
}

// MARK: - 数据模型

struct Uploader: Identifiable, Hashable, Decodable {
    let id: Int
    let name: String
    let face: String

    init(id: Int = 0, name: String = "未命名 UP", face: String = "") {
        self.id = id
        self.name = name
        self.face = face
    }

    private enum CodingKeys: String, CodingKey {
        case id = "mid", name, face
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "未命名 UP"
        face = try c.decodeIfPresent(String.self, forKey: .face) ?? ""
    }
}

struct VideoStats: Hashable, Decodable {
    let view: Int
    let danmaku: Int
    let reply: Int
    let like: Int
    let coin: Int
    let favorite: Int
    let share: Int

    init(view: Int = 0, danmaku: Int = 0, reply: Int = 0, like: Int = 0,
         coin: Int = 0, favorite: Int = 0, share: Int = 0) {
        self.view = view
        self.danmaku = danmaku
        self.reply = reply
        self.like = like
        self.coin = coin
        self.favorite = favorite
        self.share = share
    }

    private enum CodingKeys: String, CodingKey {
        case view, danmaku, reply, like, coin, favorite, share
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        view = try c.decodeIfPresent(Int.self, forKey: .view) ?? 0
        danmaku = try c.decodeIfPresent(Int.self, forKey: .danmaku) ?? 0
        reply = try c.decodeIfPresent(Int.self, forKey: .reply) ?? 0
        like = try c.decodeIfPresent(Int.self, forKey: .like) ?? 0
        coin = try c.decodeIfPresent(Int.self, forKey: .coin) ?? 0
        favorite = try c.decodeIfPresent(Int.self, forKey: .favorite) ?? 0
        share = try c.decodeIfPresent(Int.self, forKey: .share) ?? 0
    }
}

struct VideoPage: Identifiable, Hashable, Decodable {
    let cid: Int
    let page: Int
    let part: String
    let duration: Int

    var id: Int { cid }

    private enum CodingKeys: String, CodingKey {
        case cid, page, part, duration
    }

    init(cid: Int, page: Int, part: String, duration: Int) {
        self.cid = cid
        self.page = page
        self.part = part
        self.duration = duration
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cid = try c.decodeIfPresent(Int.self, forKey: .cid) ?? 0
        page = try c.decodeIfPresent(Int.self, forKey: .page) ?? 1
        part = try c.decodeIfPresent(String.self, forKey: .part) ?? "P\(page)"
        duration = try c.decodeIfPresent(Int.self, forKey: .duration) ?? 0
    }
}

struct Video: Identifiable, Hashable, Decodable {
    let bvid: String
    let aid: Int
    let cid: Int
    let title: String
    let coverURL: String
    let description: String
    let duration: Int
    let publishedAt: Date?
    let uploader: Uploader
    let stats: VideoStats
    let pages: [VideoPage]
    /// 分区名（热门/推荐接口的 tname，如「单机游戏」「手机游戏」），用于推荐流的分区关键词过滤；搜索等接口可能为空
    let tname: String
    let tid: Int
    /// 视频画面尺寸（/x/web-interface/view 的 dimension），用于播放器自适应宽高比；未知时为 0
    let dimensionWidth: Int
    let dimensionHeight: Int

    var id: String { bvid.isEmpty ? "aid-\(aid)" : bvid }

    var durationLabel: String { timeText(duration) }
    var viewLabel: String { compactNumber(stats.view) }
    var danmakuLabel: String { compactNumber(stats.danmaku) }

    /// 简化发布日期时间（本地时区，MM-dd HH:mm），用于详情页标题下方紧凑展示
    var publishedDateTimeText: String {
        guard let publishedAt else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: publishedAt)
    }

    var relativeDate: String {
        guard let publishedAt else { return "" }
        let days = Calendar.current.dateComponents([.day], from: publishedAt, to: Date()).day ?? 0
        switch days {
        case ..<1: return "今天"
        case 1: return "昨天"
        case 2..<7: return "\(days) 天前"
        default:
            let f = DateFormatter()
            f.dateFormat = "MM-dd"
            return f.string(from: publishedAt)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case bvid, aid, cid, title
        case coverURL = "pic"
        case description = "desc"
        case duration, pubdate, owner, stat, pages
        case tname, tid, dimension
    }

    private struct Dimension: Decodable {
        let width: Int?
        let height: Int?
    }

    init(
        bvid: String,
        aid: Int = 0,
        cid: Int = 0,
        title: String,
        coverURL: String = "",
        description: String = "",
        duration: Int = 0,
        publishedAt: Date? = nil,
        uploader: Uploader = Uploader(),
        stats: VideoStats = VideoStats(),
        pages: [VideoPage] = [],
        tname: String = "",
        tid: Int = 0,
        dimensionWidth: Int = 0,
        dimensionHeight: Int = 0
    ) {
        self.bvid = bvid
        self.aid = aid
        self.cid = cid
        self.title = title
        self.coverURL = coverURL
        self.description = description
        self.duration = duration
        self.publishedAt = publishedAt
        self.uploader = uploader
        self.stats = stats
        self.pages = pages
        self.tname = tname
        self.tid = tid
        self.dimensionWidth = dimensionWidth
        self.dimensionHeight = dimensionHeight
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bvid = try c.decodeIfPresent(String.self, forKey: .bvid) ?? ""
        aid = try c.decodeIfPresent(Int.self, forKey: .aid) ?? 0
        cid = try c.decodeIfPresent(Int.self, forKey: .cid) ?? 0
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "未命名视频"
        coverURL = try c.decodeIfPresent(String.self, forKey: .coverURL) ?? ""
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        duration = try c.decodeIfPresent(Int.self, forKey: .duration) ?? 0
        if let timestamp = try c.decodeIfPresent(TimeInterval.self, forKey: .pubdate), timestamp > 0 {
            publishedAt = Date(timeIntervalSince1970: timestamp)
        } else {
            publishedAt = nil
        }
        uploader = try c.decodeIfPresent(Uploader.self, forKey: .owner) ?? Uploader()
        stats = try c.decodeIfPresent(VideoStats.self, forKey: .stat) ?? VideoStats()
        pages = try c.decodeIfPresent([VideoPage].self, forKey: .pages) ?? []
        tname = (try c.decodeIfPresent(String.self, forKey: .tname)) ?? ""
        tid = (try? c.decodeIfPresent(Int.self, forKey: .tid)) ?? 0
        let dim = try? c.decodeIfPresent(Dimension.self, forKey: .dimension)
        dimensionWidth = dim?.width ?? 0
        dimensionHeight = dim?.height ?? 0
    }
}

extension String {
    /// 去掉 B 站搜索接口返回的 <em class="keyword"> 标签
    var strippingBiliHTML: String {
        replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
    }
}
