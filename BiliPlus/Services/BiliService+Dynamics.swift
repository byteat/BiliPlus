import Foundation

struct DynamicsPage {
    let items: [DynamicItem]
    let offset: String
    let hasMore: Bool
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

private struct DynamicFeedPayload: Decodable {
    struct Item: Decodable {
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
            let mid: Int?
            let name: String?
            let face: String?
            let pubTs: Int?
            private enum CodingKeys: String, CodingKey {
                case mid, name, face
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
        }
        struct Archive: Decodable {
            let aid: Int?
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
            let play: Int?
            let danmaku: Int?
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
            let id: Int?
            let title: String?
            let desc: String?
            let covers: [String]?
        }
        struct Stat: Decodable {
            struct Count: Decodable { let count: Int? }
            let comment: Count?
            let forward: Count?
            let like: Count?
        }

        let idStr: String?
        let type: String?
        let modules: Modules?

        private enum CodingKeys: String, CodingKey {
            case type, modules
            case idStr = "id_str"
        }
    }

    let hasMore: LooseBool?
    let offset: String?
    let items: [Item]?

    private enum CodingKeys: String, CodingKey {
        case offset, items
        case hasMore = "has_more"
    }
}

extension BiliService {
    static let dynamicFeatures =
        "itemOpusStyle,listOnlyfans,opusBigCover,onlyfansVote,"
        + "decorationCard,onlyfansAssetsV2,forwardListHidden,ugcDelete,onlyfansQaCard,"
        + "commentsNewVersion,avatarAutoTheme,sunflowerStyle,cardsEnhance,"
        + "eva3CardOpus,eva3CardVideo,eva3CardComment,eva3CardVote,eva3CardUser"

    /// 关注动态（需要登录 Cookie）
    func dynamicsFeed(offset: String = "") async -> DynamicsPage {
        guard CredentialStore.current != nil else {
            return DynamicsPage(items: [], offset: "", hasMore: false)
        }
        var query: [String: String] = [
            "type": "all",
            "features": Self.dynamicFeatures,
        ]
        if !offset.isEmpty { query["offset"] = offset }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/polymer/web-dynamic/v1/feed/all",
                query: query,
                as: DynamicFeedPayload.self
            )
            guard envelope.code == 0, let payload = envelope.data else {
                return DynamicsPage(items: [], offset: "", hasMore: false)
            }
            let items = (payload.items ?? []).compactMap { Self.mapDynamic($0) }
            return DynamicsPage(
                items: items,
                offset: payload.offset ?? "",
                hasMore: (payload.hasMore?.value ?? false) && !(payload.offset ?? "").isEmpty
            )
        } catch {
            return DynamicsPage(items: [], offset: "", hasMore: false)
        }
    }

    /// UP 主空间动态（公开，无需登录）
    func memberDynamics(mid: Int, offset: String = "") async -> DynamicsPage {
        guard mid > 0 else { return DynamicsPage(items: [], offset: "", hasMore: false) }
        var query: [String: String] = [
            "host_mid": "\(mid)",
            "features": Self.dynamicFeatures,
        ]
        if !offset.isEmpty { query["offset"] = offset }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/polymer/web-dynamic/v1/feed/all",
                query: query,
                as: DynamicFeedPayload.self
            )
            guard envelope.code == 0, let payload = envelope.data else {
                return DynamicsPage(items: [], offset: "", hasMore: false)
            }
            let items = (payload.items ?? []).compactMap { Self.mapDynamic($0) }
            return DynamicsPage(items: items, offset: payload.offset ?? "", hasMore: payload.hasMore?.value ?? false)
        } catch {
            return DynamicsPage(items: [], offset: "", hasMore: false)
        }
    }

    private static func mapDynamic(_ item: DynamicFeedPayload.Item) -> DynamicItem? {
        guard let id = item.idStr, !id.isEmpty else { return nil }
        let author = item.modules?.author
        let body = item.modules?.dynamic
        let major = body?.major
        let baseText = (body?.desc?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        var images: [String] = []
        var video: Video?
        var text = baseText

        if let archive = major?.archive, let bvid = archive.bvid, !bvid.isEmpty {
            let uploader = Uploader(
                id: author?.mid ?? 0,
                name: author?.name ?? "",
                face: author?.face ?? ""
            )
            video = Video(
                bvid: bvid,
                aid: archive.aid ?? 0,
                title: (archive.title ?? "视频").strippingBiliHTML,
                coverURL: archive.cover ?? "",
                description: archive.desc ?? "",
                duration: Self.parseDuration(archive.durationText ?? ""),
                uploader: uploader,
                stats: VideoStats(
                    view: archive.stat?.play ?? 0,
                    danmaku: archive.stat?.danmaku ?? 0
                )
            )
            if text.isEmpty { text = video?.title ?? "" }
        } else if let drawItems = major?.draw?.items, !drawItems.isEmpty {
            images = drawItems.compactMap { $0.src }
        } else if let pics = major?.opus?.pics, !pics.isEmpty {
            images = pics.compactMap { $0.url }
            if text.isEmpty { text = major?.opus?.summary?.text ?? "" }
        } else if let article = major?.article {
            if text.isEmpty { text = article.title ?? "" }
            if let cover = article.covers?.first { images = [cover] }
        }

        if text.isEmpty && images.isEmpty && video == nil { return nil }

        let timestamp = author?.pubTs ?? 0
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
        return DynamicItem(
            id: id,
            author: author?.name ?? "用户",
            avatar: author?.face ?? "",
            timeText: timeText,
            text: text,
            imageURLs: images,
            video: video,
            likes: stat?.like?.count ?? 0,
            comments: stat?.comment?.count ?? 0,
            shares: stat?.forward?.count ?? 0,
            followed: true,
            kind: .comprehensive
        )
    }

    private static func parseDuration(_ text: String) -> Int {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        guard !parts.isEmpty else { return 0 }
        return parts.reduce(0) { $0 * 60 + $1 }
    }
}
