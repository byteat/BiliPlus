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
    func memberProfile(mid: Int, fallback: Uploader) async -> UploaderProfile {
        var name = fallback.name
        var face = fallback.face
        var sign = ""
        var level = 0
        var follower = 0
        var following = 0

        if mid > 0 {
            do {
                let info = try await APIClient.shared.envelope(
                    "/x/space/wbi/acc/info",
                    query: [
                        "mid": "\(mid)",
                        "platform": "web",
                        "web_location": "1550101",
                    ],
                    signed: true,
                    as: MemberInfoData.self
                )
                if let data = info.data {
                    if let value = data.name, !value.isEmpty { name = value }
                    if let value = data.face, !value.isEmpty { face = value }
                    sign = data.sign ?? ""
                    level = data.level ?? 0
                }
            } catch {
                // fallback 到传入的信息
            }
            do {
                let relation = try await APIClient.shared.envelope(
                    "/x/relation/stat",
                    query: ["vmid": "\(mid)"],
                    as: RelationStatData.self
                )
                follower = relation.data?.follower ?? 0
                following = relation.data?.following ?? 0
            } catch {
                // ignore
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

    func memberVideos(mid: Int, page: Int, uploader: Uploader) async -> MemberVideoPage {
        guard mid > 0 else {
            return MemberVideoPage(videos: [], page: page, hasMore: false, total: 0)
        }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/space/wbi/arc/search",
                query: [
                    "mid": "\(mid)",
                    "pn": "\(max(1, page))",
                    "ps": "30",
                    "order": "pubdate",
                    "tid": "0",
                    "keyword": "",
                    "platform": "web",
                    "web_location": "1550101",
                ],
                signed: true,
                as: MemberArchivePayload.self
            )
            guard let payload = envelope.data else {
                return MemberVideoPage(videos: [], page: page, hasMore: false, total: 0)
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
            return MemberVideoPage(videos: [], page: page, hasMore: false, total: 0)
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
