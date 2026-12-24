import Foundation
import CryptoKit

struct UploaderProfile: Identifiable, Hashable {
    let mid: Int
    let name: String
    let face: String
    let sign: String
    let level: Int
    let follower: Int
    let following: Int
    var officialVerify: OfficialVerifyInfo? = nil
    var isVip: Bool = false
    /// 空间 space_tag(type=location) 的所在地/IP 属地
    var ipLocation: String = ""
    /// 空间 space_tag(type=real_name) 的实名/认证实名信息
    var realNameInfo: String = ""
    /// 粉丝勋章名称（live_fans_wearing.detail_v2.medal_name / medal_name）
    var medalName: String = ""
    var medalLevel: Int = 0
    var medalColorHex: String = ""
    /// 充电人数（/x/v2/space 的 elec.total）
    var chargeCount: Int = 0
    var chargeAvatars: [String] = []

    var id: Int { mid }
}

struct ChargeRankItem: Identifiable, Hashable {
    let mid: Int
    let name: String
    let avatar: String
    let days: Int
    var id: Int { mid }
}

struct ChargeRankPage {
    let total: Int
    let items: [ChargeRankItem]
}

struct MemberVideoPage {
    let videos: [Video]
    let page: Int
    let hasMore: Bool
    let total: Int
    /// 接口失败/风控时为 true，用于区分「加载失败」与「真实没有投稿」
    var failed: Bool = false
}

private struct SpaceCardPayload: Decodable {
    struct OfficialVerify: Decodable { let type: Int?; let desc: String? }
    struct VIP: Decodable { let status: Int?; let type: Int? }
    struct Card: Decodable {
        struct LevelInfo: Decodable { let currentLevel: Int?
            private enum CodingKeys: String, CodingKey { case currentLevel = "current_level" }
        }
        let mid: String?
        let name: String?
        let face: String?
        let sign: String?
        let fans: Int?
        let attention: Int?
        let levelInfo: LevelInfo?
        let officialVerify: OfficialVerify?
        let vip: VIP?
        private enum CodingKeys: String, CodingKey {
            case mid, name, face, sign, fans, attention
            case levelInfo = "level_info"
            case officialVerify = "official_verify"
            case vip
        }
    }
    let card: Card?
}

/// /x/web-interface/card 的认证字段（供评论区/动态徽标缓存）
private struct ExtendedUserCardPayload: Decodable {
    struct OfficialVerify: Decodable { let type: Int?; let desc: String? }
    struct VIP: Decodable { let status: Int?; let type: Int? }
    struct Card: Decodable {
        struct LevelInfo: Decodable {
            let currentLevel: Int?
            private enum CodingKeys: String, CodingKey { case currentLevel = "current_level" }
        }
        let levelInfo: LevelInfo?
        let vip: VIP?
        let officialVerify: OfficialVerify?
        private enum CodingKeys: String, CodingKey {
            case levelInfo = "level_info"
            case vip
            case officialVerify = "official_verify"
        }
    }
    let card: Card?
}

/// App 空间接口 /x/v2/space 数据（PiliPlus 同源字段）
private struct SpaceDetailData: Decodable {
    struct OfficialVerify: Decodable { let type: Int?; let desc: String?; let spliceTitle: String?
        private enum CodingKeys: String, CodingKey { case type, desc; case spliceTitle = "splice_title" }
    }
    struct VIP: Decodable { let status: Int?; let type: Int? }
    struct LevelInfo: Decodable { let currentLevel: Int?
        private enum CodingKeys: String, CodingKey { case currentLevel = "current_level" }
    }
    struct SpaceTag: Decodable { let type: String?; let title: String? }
    struct DetailV2: Decodable {
        let medalName: String?
        let medalColorName: String?
        let level: Int?
        let medalPic: String?
        let medalURL: String?
        let medalIcon: String?
        let medalColor: String?
        private enum CodingKeys: String, CodingKey {
            case medalName = "medal_name"
            case medalColorName = "medal_color_name"
            case level
            case medalPic = "medal_pic"
            case medalURL = "medal_url"
            case medalIcon = "medal_icon"
            case medalColor = "medal_color"
        }
    }
    struct LiveFansWearing: Decodable { let detailV2: DetailV2?
        private enum CodingKeys: String, CodingKey { case detailV2 = "detail_v2" }
    }
    struct Card: Decodable {
        let name: String?
        let face: String?
        let sign: String?
        let fans: Int?
        let attention: Int?
        let levelInfo: LevelInfo?
        let officialVerify: OfficialVerify?
        let vip: VIP?
        let spaceTag: [SpaceTag]?
        let liveFansWearing: LiveFansWearing?
        let medalName: String?
        private enum CodingKeys: String, CodingKey {
            case name, face, sign, fans, attention, vip
            case levelInfo = "level_info"
            case officialVerify = "official_verify"
            case spaceTag = "space_tag"
            case liveFansWearing = "live_fans_wearing"
            case medalName = "medal_name"
        }
    }
    struct ElecUser: Decodable { let mid: Int?; let uname: String?; let avatar: String? }
    struct Elec: Decodable { let total: Int?; let list: [ElecUser]? }
    let card: Card?
    let elec: Elec?
}

/// /x/upower/up/member/rank/v2 充电榜单
private struct ChargeRankData: Decodable {
    struct RankInfo: Decodable {
        let mid: Int?
        let nickname: String?
        let avatar: String?
        let day: Int?
    }
    struct LevelInfo: Decodable {
        let memberTotal: Int?
        private enum CodingKeys: String, CodingKey { case memberTotal = "member_total" }
    }
    let rankInfo: [RankInfo]?
    let levelInfo: [LevelInfo]?
    private enum CodingKeys: String, CodingKey {
        case rankInfo = "rank_info"
        case levelInfo = "level_info"
    }
}

private struct MemberInfoData: Decodable {
    struct VIP: Decodable { let status: Int? }
    let mid: Int?
    let name: String?
    let face: String?
    let sign: String?
    let level: Int?
    let vip: VIP?
}

private struct RelationStatData: Decodable {
    let follower: Int?
    let following: Int?
}

private struct MemberArchivePayload: Decodable {
    struct List: Decodable { let vlist: [Item]? }
    struct Page: Decodable {
        let pn: Int?
        let ps: Int?
        let count: Int?
    }
    struct Item: Decodable {
        let aid: Int?
        let bvid: String?
        let cid: Int?
        let pic: String?
        let title: String?
        let created: Int?
        let length: String?
        let play: Int?
        let videoReview: Int?
        let comment: Int?
        let description: String?
        private enum CodingKeys: String, CodingKey {
            case aid, bvid, cid, pic, title, created, length, play, comment, description
            case videoReview = "video_review"
        }
    }
    let list: List?
    let page: Page?
}

extension BiliService {
    /// 空间接口风控参数（上游 memberInfo / searchArchive 同样附带）
    private func spaceRiskParams() -> [String: String] {
        func randomBase64(_ length: Int) -> String {
            let bytes = (0..<length).map { _ in UInt8.random(in: 0x26...0x7E) }
            let encoded = Data(bytes).base64EncodedString()
            return String(encoded.dropLast(2))
        }
        return [
            "dm_img_list": "[]",
            "dm_img_str": randomBase64(16),
            "dm_cover_img_str": randomBase64(32),
            "dm_img_inter": "{\"ds\":[],\"wh\":[0,0,0],\"of\":[0,0,0]}",
        ]
    }

    func memberProfile(mid: Int, fallback: Uploader) async -> UploaderProfile {
        var name = fallback.name
        var face = fallback.face
        var sign = ""
        var level = 0
        var follower = 0
        var following = 0
        var officialVerify: OfficialVerifyInfo?
        var isVip = false
        var ipLocation = ""
        var realNameInfo = ""
        var medalName = ""
        var medalLevel = 0
        var medalColorHex = ""
        var chargeCount = 0
        var chargeAvatars: [String] = []

        if mid > 0 {
            // `/x/web-interface/card` 为公开名片接口，包含昵称/头像/签名/等级/粉丝与关注数，不受空间风控影响
            do {
                let envelope = try await APIClient.shared.envelope(
                    "/x/web-interface/card",
                    query: ["mid": "\(mid)"],
                    as: SpaceCardPayload.self
                )
                if let card = envelope.data?.card {
                    if let value = card.name, !value.isEmpty { name = value }
                    if let value = card.face, !value.isEmpty { face = value }
                    sign = card.sign ?? ""
                    level = card.levelInfo?.currentLevel ?? 0
                    follower = card.fans ?? 0
                    following = card.attention ?? 0
                    if let ov = card.officialVerify, let type = ov.type, type >= 0,
                       let desc = ov.desc, !desc.isEmpty {
                        officialVerify = OfficialVerifyInfo(type: type, desc: desc)
                    }
                    isVip = (card.vip?.status ?? 0) == 1 || (card.vip?.type ?? 0) > 0
                }
            } catch {
                // fallback 到传入的信息
            }
            // 补充关注数（名片无 attention 时用关系统计接口）
            if follower == 0 || following == 0 {
                do {
                    let relation = try await APIClient.shared.envelope(
                        "/x/relation/stat",
                        query: ["vmid": "\(mid)"],
                        as: RelationStatData.self
                    )
                    if follower == 0 { follower = relation.data?.follower ?? 0 }
                    if following == 0 { following = relation.data?.following ?? 0 }
                } catch {
                    // ignore
                }
            }
            // App 空间接口提供认证、space_tag（IP属地/实名）、粉丝勋章、充电人数；失败时保留名片结果
            if let detail = await spaceDetail(mid: mid) {
                if let card = detail.card {
                    if let value = card.name, !value.isEmpty { name = value }
                    if let value = card.face, !value.isEmpty { face = value }
                    if let value = card.sign, !value.isEmpty { sign = value }
                    if let value = card.levelInfo?.currentLevel, value > 0 { level = value }
                    if let value = card.fans, value > 0 { follower = value }
                    if let value = card.attention, value > 0 { following = value }
                    if let ov = card.officialVerify, let type = ov.type, type >= 0 {
                        let desc = ov.spliceTitle ?? ov.desc ?? ""
                        if !desc.isEmpty { officialVerify = OfficialVerifyInfo(type: type, desc: desc) }
                    }
                    if let vip = card.vip { isVip = (vip.status ?? 0) == 1 || (vip.type ?? 0) > 0 }
                    for tag in card.spaceTag ?? [] {
                        let title = tag.title ?? ""
                        guard !title.isEmpty else { continue }
                        switch tag.type {
                        case "location": ipLocation = title
                        case "real_name": realNameInfo = title
                        default: break
                        }
                    }
                    if let detailV2 = card.liveFansWearing?.detailV2 {
                        medalName = detailV2.medalName ?? ""
                        medalLevel = detailV2.level ?? 0
                        medalColorHex = detailV2.medalColor ?? ""
                    } else if let name = card.medalName {
                        medalName = name
                    }
                }
                if let total = detail.elec?.total, total > 0 { chargeCount = total }
                chargeAvatars = (detail.elec?.list ?? []).compactMap { $0.avatar }.filter { !$0.isEmpty }
            }
        }

        return UploaderProfile(
            mid: mid,
            name: name,
            face: face,
            sign: sign,
            level: level,
            follower: follower,
            following: following,
            officialVerify: officialVerify,
            isVip: isVip,
            ipLocation: ipLocation,
            realNameInfo: realNameInfo,
            medalName: medalName,
            medalLevel: medalLevel,
            medalColorHex: medalColorHex,
            chargeCount: chargeCount,
            chargeAvatars: chargeAvatars
        )
    }

    /// App 空间接口（PiliPlus 同源）：提供 space_tag / 粉丝勋章 / 充电人数等网页名片没有的字段
    private func spaceDetail(mid: Int) async -> SpaceDetailData? {
        var params: [String: String] = [
            "build": "8430300",
            "version": "8.43.0",
            "c_locale": "zh_CN",
            "channel": "master",
            "mobi_app": "android",
            "platform": "android",
            "s_locale": "zh_CN",
            "vmid": "\(mid)",
            "statistics": "{\"appId\":1,\"platform\":3,\"version\":\"8.43.0\",\"abtest\":\"\"}",
        ]
        // App 端接口要求 appkey/ts/sign 签名（与官方 Android 客户端一致）
        params["appkey"] = "dfca71928277209b"
        params["ts"] = "\(Int(Date().timeIntervalSince1970))"
        // 与 Dart Uri.encodeComponent 一致：仅保留 A-Z a-z 0-9 -_.!~*'()
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._!~*'()")
        func encode(_ value: String) -> String {
            value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
        }
        let canonical = params.keys.sorted().map { "\(encode($0))=\(encode(params[$0] ?? ""))" }.joined(separator: "&")
        let payload = canonical + "b5475a8825547a4fc26c7d518eaaa02e"
        let digest = Insecure.MD5.hash(data: Data(payload.utf8))
        params["sign"] = digest.map { String(format: "%02x", $0) }.joined()
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/v2/space",
                query: params,
                host: "https://app.bilibili.com",
                userAgent: "Mozilla/5.0 BiliDroid/8.43.0 (bbcallen@gmail.com) os/android model/android mobi_app/android build/8430300 channel/master innerVer/8430300 osVer/15 network/2",
                extraHeaders: [
                    "env": "prod",
                    "app-key": "android64",
                    "x-bili-aurora-zone": "sh001",
                    "bili-http-engine": "cronet",
                ],
                as: SpaceDetailData.self
            )
            guard envelope.code == 0 else { return nil }
            return envelope.data
        } catch {
            return nil
        }
    }

    /// 充电详情榜单（点击充电人数后展示，真实接口）
    func chargeRank(mid: Int, page: Int = 1) async -> ChargeRankPage {
        guard mid > 0 else { return ChargeRankPage(total: 0, items: []) }
        var query: [String: String] = [
            "up_mid": "\(mid)",
            "pn": "\(max(1, page))",
            "ps": "100",
            "mobi_app": "web",
            "web_location": "333.1196",
        ]
        if let csrf = CredentialStore.current?.biliJCT { query["csrf"] = csrf }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/upower/up/member/rank/v2",
                query: query,
                as: ChargeRankData.self
            )
            guard envelope.code == 0, let data = envelope.data else {
                return ChargeRankPage(total: 0, items: [])
            }
            let items = (data.rankInfo ?? []).compactMap { row -> ChargeRankItem? in
                guard let uid = row.mid, uid > 0 else { return nil }
                return ChargeRankItem(
                    mid: uid,
                    name: row.nickname ?? "充电用户 \(uid)",
                    avatar: row.avatar ?? "",
                    days: row.day ?? 0
                )
            }
            let total = (data.levelInfo ?? []).reduce(0) { $0 + ($1.memberTotal ?? 0) }
            return ChargeRankPage(total: max(total, items.count), items: items)
        } catch {
            return ChargeRankPage(total: 0, items: [])
        }
    }

    /// 带官方认证的名片徽标（评论区/动态按 mid 缓存复用）
    func userBadgeWithOfficial(mid: Int) async -> AuthorBadge? {
        guard mid > 0 else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/card",
                query: ["mid": "\(mid)"],
                as: ExtendedUserCardPayload.self
            )
            guard envelope.code == 0, let card = envelope.data?.card else { return nil }
            let level = card.levelInfo?.currentLevel ?? 0
            let isVip = (card.vip?.status ?? 0) == 1 || (card.vip?.type ?? 0) > 0
            var official: OfficialVerifyInfo?
            if let ov = card.officialVerify, let type = ov.type, type >= 0,
               let desc = ov.desc, !desc.isEmpty {
                official = OfficialVerifyInfo(type: type, desc: desc)
            }
            return AuthorBadge(level: level, isVip: isVip, officialVerify: official)
        } catch {
            return nil
        }
    }

    func memberVideos(mid: Int, page: Int, uploader: Uploader, keyword: String = "") async -> MemberVideoPage {
        guard mid > 0 else {
            return MemberVideoPage(videos: [], page: page, hasMore: false, total: 0)
        }
        do {
            var query: [String: String] = [
                "mid": "\(mid)",
                "pn": "\(max(1, page))",
                "ps": "30",
                "order": "pubdate",
                "tid": "0",
                "keyword": keyword,
                "platform": "web",
                "web_location": "333.1387",
                "order_avoided": "true",
            ]
            query.merge(spaceRiskParams()) { _, new in new }
            let envelope = try await APIClient.shared.envelope(
                "/x/space/wbi/arc/search",
                query: query,
                signed: true,
                referer: "https://space.bilibili.com/\(mid)",
                origin: "https://space.bilibili.com",
                userAgent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36",
                as: MemberArchivePayload.self
            )
            guard envelope.code == 0, let payload = envelope.data else {
                return MemberVideoPage(videos: [], page: page, hasMore: false, total: 0, failed: true)
            }
            let videos = (payload.list?.vlist ?? []).compactMap { item -> Video? in
                guard let bvid = item.bvid, !bvid.isEmpty else { return nil }
                return Video(
                    bvid: bvid,
                    aid: item.aid ?? 0,
                    cid: item.cid ?? 0,
                    title: (item.title ?? "未命名视频").strippingBiliHTML,
                    coverURL: item.pic ?? "",
                    description: item.description ?? "",
                    duration: Self.seconds(from: item.length ?? ""),
                    publishedAt: item.created.map { Date(timeIntervalSince1970: TimeInterval($0)) },
                    uploader: Uploader(id: mid, name: name(for: uploader), face: uploader.face),
                    stats: VideoStats(
                        view: item.play ?? 0,
                        danmaku: item.videoReview ?? 0,
                        reply: item.comment ?? 0
                    )
                )
            }
            let pageNumber = payload.page?.pn ?? page
            let pageSize = max(payload.page?.ps ?? 30, 1)
            let total = payload.page?.count ?? videos.count
            let hasMore = pageNumber * pageSize < total
            return MemberVideoPage(videos: videos, page: pageNumber, hasMore: hasMore, total: total)
        } catch {
            return MemberVideoPage(videos: [], page: page, hasMore: false, total: 0, failed: true)
        }
    }

    private func name(for uploader: Uploader) -> String {
        uploader.name
    }

    private static func seconds(from length: String) -> Int {
        let parts = length.split(separator: ":").compactMap { Int($0) }
        guard !parts.isEmpty else { return 0 }
        return parts.reduce(0) { $0 * 60 + $1 }
    }
}
