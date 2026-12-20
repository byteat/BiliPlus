import Foundation

struct DynamicsPage {
    let items: [DynamicItem]
    let offset: String
    let hasMore: Bool
    var failed: Bool = false
}

private struct LooseBool: Decodable {
    let value: Bool
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int != 0
        } else if let string = try? container.decode(String.self) {
            value = string == "1" || string.lowercased() == "true"
        } else {
            value = false
        }
    }
}

/// 动态接口中数字字段可能以字符串返回（如 aid / vote_id），统一宽松解码
private struct FlexInt: Decodable {
    let value: Int?
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let int = try? container.decode(Int.self) {
            value = int
        } else if let string = try? container.decode(String.self) {
            value = Int(string)
        } else {
            value = nil
        }
    }
}

/// 字符串字段宽松解码：B 站部分 id 字段可能以数字或字符串返回
private struct FlexString: Decodable {
    let value: String?
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let string = try? container.decode(String.self) {
            value = string
        } else if let int = try? container.decode(Int.self) {
            value = String(int)
        } else {
            value = nil
        }
    }
}

/// 动态评论目标：动态评论的 oid/type 来自 dynamic basic.comment_id_str / comment_type，而不是动态 id 本身
struct DynamicCommentTarget {
    let oid: Int
    let type: Int
}

private struct DynamicFeedPayload: Decodable {
    struct Item: Decodable {
        struct Basic: Decodable {
            let commentIDStr: FlexString?
            let commentType: FlexInt?
            private enum CodingKeys: String, CodingKey {
                case commentIDStr = "comment_id_str"
                case commentType = "comment_type"
            }
        }
        struct Modules: Decodable {
            let author: Author?
            let dynamic: DynamicBody?
            let stat: Stat?
            private enum CodingKeys: String, CodingKey {
                case author = "module_author"
                case dynamic = "module_dynamic"
                case stat = "module_stat"
            }
        }
        struct Author: Decodable {
            let mid: FlexInt?
            let name: String?
            let face: String?
            let pubTs: FlexInt?
            let following: LooseBool?
            private enum CodingKeys: String, CodingKey {
                case mid, name, face, following
                case pubTs = "pub_ts"
            }
        }
        struct DynamicBody: Decodable {
            let desc: Desc?
            let major: Major?
        }
        struct Desc: Decodable { let text: String? }
        struct Major: Decodable {
            let type: String?
            let archive: Archive?
            let draw: Draw?
            let opus: Opus?
            let article: Article?
            let vote: Vote?
            let live: Live?
            let common: Common?
        }
        struct Archive: Decodable {
            let aid: FlexInt?
            let bvid: String?
            let title: String?
            let cover: String?
            let desc: String?
            let durationText: String?
            let stat: ArchiveStat?
            private enum CodingKeys: String, CodingKey {
                case aid, bvid, title, cover, desc, stat
                case durationText = "duration_text"
            }
        }
        struct ArchiveStat: Decodable {
            let play: FlexInt?
            let danmaku: FlexInt?
        }
        struct Draw: Decodable { let items: [Media]? }
        struct Media: Decodable {
            let src: String?
            let url: String?
        }
        struct Opus: Decodable {
            let title: String?
            let summary: Desc?
            let pics: [Media]?
        }
        struct Article: Decodable {
            let id: FlexInt?
            let title: String?
            let desc: String?
            let covers: [String]?
        }
        struct Vote: Decodable {
            let voteID: FlexInt?
            let title: String?
            let desc: String?
            let joinNum: FlexInt?
            private enum CodingKeys: String, CodingKey {
                case voteID = "vote_id"
                case title, desc
                case joinNum = "join_num"
            }
        }
        struct Live: Decodable {
            let id: FlexInt?
            let title: String?
            let cover: String?
        }
        struct Common: Decodable {
            let cover: String?
            let title: String?
            let desc: String?
        }
        struct Orig: Decodable {
            let modules: Modules?
        }
        struct Stat: Decodable {
            struct Count: Decodable { let count: FlexInt? }
            let comment: Count?
            let forward: Count?
            let like: Count?
        }

        let idStr: String?
        let type: String?
        let basic: Basic?
        let modules: Modules?
        let orig: Orig?

        private enum CodingKeys: String, CodingKey {
            case type, basic, modules, orig
            case idStr = "id_str"
        }
    }

    let hasMore: LooseBool?
    let offset: String?
    let items: [Item]?
    /// 动态详情接口返回 data.item（单条）；feed 接口返回 data.items
    let item: Item?

    private enum CodingKeys: String, CodingKey {
        case offset, items, item
        case hasMore = "has_more"
    }
}

extension BiliService {
    static let dynamicFeatures =
        "itemOpusStyle,listOnlyfans,opusBigCover,onlyfansVote,"
        + "decorationCard,onlyfansAssetsV2,forwardListHidden,ugcDelete,onlyfansQaCard,"
        + "commentsNewVersion,avatarAutoTheme,sunflowerStyle,cardsEnhance,"
        + "eva3CardOpus,eva3CardVideo,eva3CardComment,eva3CardVote,eva3CardUser"

    /// 关注动态（需要登录 Cookie；网络/接口失败重试 1 次并返回 failed 标记）
    func dynamicsFeed(offset: String = "") async -> DynamicsPage {
        guard CredentialStore.current != nil else {
            return DynamicsPage(items: [], offset: "", hasMore: false)
        }
        var query: [String: String] = [
            "type": "all",
            "features": Self.dynamicFeatures,
        ]
        if !offset.isEmpty { query["offset"] = offset }
        for attempt in 0..<2 {
            do {
                let envelope = try await APIClient.shared.envelope(
                    "/x/polymer/web-dynamic/v1/feed/all",
                    query: query,
                    as: DynamicFeedPayload.self
                )
                guard envelope.code == 0, let payload = envelope.data else {
                    if attempt == 0 {
                        try? await Task.sleep(for: .milliseconds(500))
                        continue
                    }
                    return DynamicsPage(items: [], offset: "", hasMore: false, failed: true)
                }
                let items = (payload.items ?? []).compactMap { Self.mapDynamic($0) }
                return DynamicsPage(
                    items: items,
                    offset: payload.offset ?? "",
                    hasMore: (payload.hasMore?.value ?? false) && !(payload.offset ?? "").isEmpty
                )
            } catch {
                if Task.isCancelled { break }
                if attempt == 0 {
                    try? await Task.sleep(for: .milliseconds(500))
                    continue
                }
                return DynamicsPage(items: [], offset: "", hasMore: false, failed: true)
            }
        }
        return DynamicsPage(items: [], offset: "", hasMore: false, failed: true)
    }

    /// UP 主空间动态（公开接口 `/x/polymer/web-dynamic/v1/feed/space`，WBI 签名）
    func memberDynamics(mid: Int, offset: String = "") async -> DynamicsPage {
        guard mid > 0 else { return DynamicsPage(items: [], offset: "", hasMore: false) }
        func randomBase64(_ length: Int) -> String {
            let bytes = (0..<length).map { _ in UInt8.random(in: 0x26...0x7E) }
            let encoded = Data(bytes).base64EncodedString()
            return String(encoded.dropLast(2))
        }
        var query: [String: String] = [
            "host_mid": "\(mid)",
            "timezone_offset": "-480",
            "features": Self.dynamicFeatures,
            "platform": "web",
            "web_location": "333.1387",
            "dm_img_list": "[]",
            "dm_img_str": randomBase64(16),
            "dm_cover_img_str": randomBase64(32),
            "dm_img_inter": "{\"ds\":[],\"wh\":[0,0,0],\"of\":[0,0,0]}",
            "x-bili-device-req-json": "{\"platform\":\"web\",\"device\":\"pc\",\"spmid\":\"333.1387\"}",
        ]
        if !offset.isEmpty { query["offset"] = offset }
        for attempt in 0..<2 {
            do {
                let envelope = try await APIClient.shared.envelope(
                    "/x/polymer/web-dynamic/v1/feed/space",
                    query: query,
                    signed: true,
                    referer: "https://space.bilibili.com/\(mid)/dynamic",
                    origin: "https://space.bilibili.com",
                    userAgent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36",
                    as: DynamicFeedPayload.self
                )
                guard envelope.code == 0, let payload = envelope.data else {
                    if attempt == 0 {
                        try? await Task.sleep(for: .milliseconds(600))
                        continue
                    }
                    return DynamicsPage(items: [], offset: "", hasMore: false, failed: true)
                }
                let items = (payload.items ?? []).compactMap { Self.mapDynamic($0) }
                // 风控/限流时接口可能返回 code=0 但 items 为空：退避后再试一次，仍空则视为真实空列表
                if items.isEmpty, attempt == 0 {
                    try? await Task.sleep(for: .milliseconds(600))
                    continue
                }
                return DynamicsPage(items: items, offset: payload.offset ?? "", hasMore: payload.hasMore?.value ?? false)
            } catch {
                if Task.isCancelled { break }
                if attempt == 0 {
                    try? await Task.sleep(for: .milliseconds(600))
                    continue
                }
                return DynamicsPage(items: [], offset: "", hasMore: false, failed: true)
            }
        }
        return DynamicsPage(items: [], offset: "", hasMore: false, failed: true)
    }

    private static func makeVideo(archive: DynamicFeedPayload.Item.Archive, author: DynamicFeedPayload.Item.Author?) -> Video? {
        guard let bvid = archive.bvid, !bvid.isEmpty else { return nil }
        return Video(
            bvid: bvid,
            aid: archive.aid?.value ?? 0,
            title: (archive.title ?? "视频").strippingBiliHTML,
            coverURL: archive.cover ?? "",
            description: archive.desc ?? "",
            duration: parseDuration(archive.durationText ?? ""),
            uploader: Uploader(
                id: author?.mid?.value ?? 0,
                name: author?.name ?? "",
                face: author?.face ?? ""
            ),
            stats: VideoStats(
                view: archive.stat?.play?.value ?? 0,
                danmaku: archive.stat?.danmaku?.value ?? 0
            )
        )
    }

    private static func mapOrigin(_ orig: DynamicFeedPayload.Item.Orig) -> DynamicOrigin? {
        let author = orig.modules?.author
        let body = orig.modules?.dynamic
        let major = body?.major
        var text = (body?.desc?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var images: [String] = []
        var video: Video?
        var kindLabel = "动态"

        if let archive = major?.archive, let parsed = makeVideo(archive: archive, author: author) {
            video = parsed
            kindLabel = "视频"
            if text.isEmpty { text = parsed.title }
        } else if let vote = major?.vote {
            kindLabel = "投票"
            if text.isEmpty { text = vote.title ?? vote.desc ?? "" }
        } else if let live = major?.live {
            kindLabel = "直播"
            if text.isEmpty { text = live.title ?? "" }
            if let cover = live.cover, !cover.isEmpty { images = [cover] }
        } else if let drawItems = major?.draw?.items, !drawItems.isEmpty {
            images = drawItems.compactMap { $0.src }
            kindLabel = "图文"
        } else if let pics = major?.opus?.pics, !pics.isEmpty {
            images = pics.compactMap { $0.url }
            if text.isEmpty { text = major?.opus?.summary?.text ?? "" }
            kindLabel = "图文"
        } else if let article = major?.article {
            kindLabel = "专栏"
            if text.isEmpty { text = article.title ?? "" }
            if let cover = article.covers?.first { images = [cover] }
        } else if let common = major?.common {
            if text.isEmpty { text = common.title ?? common.desc ?? "" }
            if let cover = common.cover, !cover.isEmpty { images = [cover] }
        }
        if text.isEmpty && images.isEmpty && video == nil { return nil }
        return DynamicOrigin(
            author: author?.name ?? "用户",
            avatar: author?.face ?? "",
            text: text,
            imageURLs: images,
            video: video,
            kindLabel: kindLabel
        )
    }

    private static func mapDynamic(_ item: DynamicFeedPayload.Item) -> DynamicItem? {
        guard let id = item.idStr, !id.isEmpty else { return nil }
        let author = item.modules?.author
        let body = item.modules?.dynamic
        let major = body?.major
        let rawType = item.type ?? ""
        let majorType = major?.type ?? ""
        var text = (body?.desc?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        var images: [String] = []
        var video: Video?
        var origin: DynamicOrigin?
        var vote: DynamicVoteInfo?
        var liveRoomID: Int?
        var liveTitle: String?
        var liveCover: String?
        var articleTitle: String?
        var articleCover: String?
        var contentKind: DynamicContentKind = .word

        if let orig = item.orig, let mapped = mapOrigin(orig) {
            origin = mapped
            contentKind = .forward
        }

        if let archive = major?.archive, let parsed = makeVideo(archive: archive, author: author) {
            video = parsed
            contentKind = .video
            if text.isEmpty { text = parsed.title }
        } else if let votePayload = major?.vote {
            contentKind = .vote
            vote = DynamicVoteInfo(
                voteID: votePayload.voteID?.value ?? 0,
                title: votePayload.title ?? votePayload.desc ?? "投票",
                joinCount: votePayload.joinNum?.value ?? 0,
                dynamicID: Int(id) ?? 0
            )
            if text.isEmpty { text = votePayload.desc ?? votePayload.title ?? "" }
        } else if let live = major?.live {
            contentKind = .live
            liveRoomID = live.id?.value
            liveTitle = live.title
            liveCover = live.cover
            if text.isEmpty { text = live.title ?? "" }
        } else if let drawItems = major?.draw?.items, !drawItems.isEmpty {
            images = drawItems.compactMap { $0.src }
            if contentKind != .forward { contentKind = .draw }
        } else if let pics = major?.opus?.pics, !pics.isEmpty {
            images = pics.compactMap { $0.url }
            if text.isEmpty { text = major?.opus?.summary?.text ?? "" }
            if contentKind != .forward { contentKind = .opus }
        } else if let article = major?.article {
            articleTitle = article.title
            articleCover = article.covers?.first
            if text.isEmpty { text = article.title ?? article.desc ?? "" }
            if contentKind != .forward { contentKind = .article }
        } else if let common = major?.common {
            if text.isEmpty { text = common.title ?? common.desc ?? "" }
            if let cover = common.cover, !cover.isEmpty { images = [cover] }
        }

        if contentKind == .forward && origin == nil { contentKind = .word }
        if contentKind == .word {
            if rawType == "DYNAMIC_TYPE_AV" || rawType == "DYNAMIC_TYPE_DRAW" || rawType == "DYNAMIC_TYPE_ARTICLE"
                || rawType == "DYNAMIC_TYPE_OPUS" || rawType == "DYNAMIC_TYPE_VOTE" || rawType == "DYNAMIC_TYPE_LIVE_RCMD" {
                contentKind = .unknown
            }
        }

        if text.isEmpty && images.isEmpty && video == nil && origin == nil && vote == nil
            && liveRoomID == nil && articleTitle == nil {
            return nil
        }

        let timestamp = author?.pubTs?.value ?? 0
        let timeText: String
        if timestamp > 0 {
            let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
            let days = Calendar.current.dateComponents([.day], from: date, to: Date()).day ?? 0
            if days <= 0 {
                let hours = Calendar.current.dateComponents([.hour], from: date, to: Date()).hour ?? 0
                timeText = hours <= 0 ? "刚刚" : "\(hours) 小时前"
            } else if days == 1 {
                timeText = "昨天"
            } else {
                timeText = "\(days) 天前"
            }
        } else {
            timeText = ""
        }

        let stat = item.modules?.stat
        let isBangumi = rawType == "DYNAMIC_TYPE_PGC" || majorType == "MAJOR_TYPE_PGC"
        return DynamicItem(
            id: id,
            author: author?.name ?? "用户",
            avatar: author?.face ?? "",
            timeText: timeText,
            text: text,
            imageURLs: images,
            video: video,
            likes: stat?.like?.count?.value ?? 0,
            comments: stat?.comment?.count?.value ?? 0,
            shares: stat?.forward?.count?.value ?? 0,
            followed: author?.following?.value ?? false,
            kind: isBangumi ? .bangumi : .comprehensive,
            authorMid: author?.mid?.value ?? 0,
            contentKind: contentKind,
            origin: origin,
            vote: vote,
            liveRoomID: liveRoomID,
            liveTitle: liveTitle,
            liveCoverURL: liveCover,
            articleTitle: articleTitle,
            articleCoverURL: articleCover,
            commentID: item.basic?.commentIDStr?.value ?? "",
            commentType: item.basic?.commentType?.value ?? 0
        )
    }

    /// 动态详情接口补取 basic（feed 里缺 basic 时使用）：`/x/polymer/web-dynamic/v1/detail`
    func dynamicCommentTarget(id: String) async -> DynamicCommentTarget? {
        guard !id.isEmpty else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/polymer/web-dynamic/v1/detail",
                query: [
                    "id": id,
                    "timezone_offset": "-480",
                    "features": Self.dynamicFeatures,
                    "gaia_source": "Athena",
                    "web_location": "333.1330",
                ],
                referer: "https://t.bilibili.com/",
                origin: "https://t.bilibili.com",
                as: DynamicFeedPayload.self
            )
            let basic = envelope.data?.item?.basic
            let oidStr = basic?.commentIDStr?.value ?? ""
            let type = basic?.commentType?.value ?? 0
            NSLog("%@", "[Dynamic] detail id=\(id) code=\(envelope.code) message=\(envelope.message ?? "") comment_id_str=\(oidStr) comment_type=\(type)")
            guard envelope.code == 0, let oid = Int(oidStr), oid > 0, type > 0 else { return nil }
            return DynamicCommentTarget(oid: oid, type: type)
        } catch {
            NSLog("%@", "[Dynamic] detail id=\(id) error=\(error.localizedDescription)")
            return nil
        }
    }

    /// 动态详情完整条目（`--screenshot-dynamic-detail <id>` 诊断探针用）：匿名下依次尝试 WBI 签名/不签名请求
    func dynamicDetailItem(id: String) async -> DynamicItem? {
        guard !id.isEmpty else { return nil }
        for signed in [true, false] {
            do {
                let envelope = try await APIClient.shared.envelope(
                    "/x/polymer/web-dynamic/v1/detail",
                    query: [
                        "id": id,
                        "timezone_offset": "-480",
                        "features": Self.dynamicFeatures,
                        "gaia_source": "Athena",
                        "web_location": "333.1330",
                    ],
                    signed: signed,
                    referer: "https://t.bilibili.com/",
                    origin: "https://t.bilibili.com",
                    as: DynamicFeedPayload.self
                )
                if let raw = envelope.data?.item, let mapped = Self.mapDynamic(raw) {
                    NSLog("%@", "[Dynamic] detail item id=\(id) signed=\(signed) code=\(envelope.code) images=\(mapped.imageURLs.count) commentType=\(mapped.commentType)")
                    return mapped
                }
                NSLog("%@", "[Dynamic] detail item id=\(id) signed=\(signed) code=\(envelope.code) message=\(envelope.message ?? "")")
            } catch {
                NSLog("%@", "[Dynamic] detail item id=\(id) signed=\(signed) error=\(error.localizedDescription)")
            }
        }
        return nil
    }

    private static func parseDuration(_ text: String) -> Int {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        guard !parts.isEmpty else { return 0 }
        return parts.reduce(0) { $0 * 60 + $1 }
    }
}
