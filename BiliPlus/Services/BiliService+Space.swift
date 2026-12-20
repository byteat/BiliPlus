import Foundation

struct UploaderProfile: Identifiable, Hashable {
    let mid: Int
    let name: String
    let face: String
    let sign: String
    let level: Int
    let follower: Int
    let following: Int

    var id: Int { mid }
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
        private enum CodingKeys: String, CodingKey {
            case mid, name, face, sign, fans, attention
            case levelInfo = "level_info"
        }
    }
    let card: Card?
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
        }

        return UploaderProfile(
            mid: mid,
            name: name,
            face: face,
            sign: sign,
            level: level,
            follower: follower,
            following: following
        )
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
