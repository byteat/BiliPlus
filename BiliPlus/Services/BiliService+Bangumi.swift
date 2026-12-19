import Foundation

struct BangumiIndexPage {
    let items: [BangumiItem]
    let hasNext: Bool
}

private struct PGCIndexPayload: Decodable {
    struct Item: Decodable {
        let seasonID: Int?
        let title: String?
        let cover: String?
        let indexShow: String?
        let badge: String?
        private enum CodingKeys: String, CodingKey {
            case title, cover, badge
            case seasonID = "season_id"
            case indexShow = "index_show"
        }
    }
    let hasNext: Int?
    let list: [Item]?
    private enum CodingKeys: String, CodingKey {
        case list
        case hasNext = "has_next"
    }
}

private struct PGCSeasonPayload: Decodable {
    struct Rating: Decodable { let score: Double? }
    struct Area: Decodable { let name: String? }
    struct Episode: Decodable {
        let id: Int?
        let epID: Int?
        let aid: Int?
        let bvid: String?
        let cid: Int?
        let title: String?
        let longTitle: String?
        let cover: String?
        let duration: Int?
        private enum CodingKeys: String, CodingKey {
            case id, aid, bvid, cid, title, cover, duration
            case epID = "ep_id"
            case longTitle = "long_title"
        }
    }
    let seasonID: Int?
    let title: String?
    let cover: String?
    let evaluate: String?
    let rating: Rating?
    let areas: [Area]?
    let episodes: [Episode]?
    private enum CodingKeys: String, CodingKey {
        case title, cover, evaluate, rating, areas, episodes
        case seasonID = "season_id"
    }
}

extension BiliService {
    /// 番剧/影视索引（season_type: 1 番剧 2 国创 3 综艺 4 电影 5 电视剧 7 纪录片）
    func pgcIndex(seasonType: Int, page: Int = 1) async -> BangumiIndexPage {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/pgc/season/index/result",
                query: [
                    "st": "1",
                    "order": "3",
                    "season_version": "-1",
                    "spoken_language_type": "-1",
                    "area": "-1",
                    "is_finish": "-1",
                    "copyright": "-1",
                    "season_status": "-1",
                    "season_month": "-1",
                    "year": "-1",
                    "style_id": "-1",
                    "sort": "0",
                    "season_type": "\(seasonType)",
                    "pagesize": "21",
                    "type": "1",
                    "page": "\(max(1, page))",
                ],
                as: PGCIndexPayload.self
            )
            guard envelope.code == 0, let payload = envelope.data else {
                return BangumiIndexPage(items: [], hasNext: false)
            }
            let items = (payload.list ?? []).compactMap { item -> BangumiItem? in
                guard let id = item.seasonID, id > 0 else { return nil }
                return BangumiItem(
                    id: id,
                    title: (item.title ?? "未命名").strippingBiliHTML,
                    coverURL: item.cover ?? "",
                    indexShow: item.indexShow ?? "",
                    badge: item.badge ?? ""
                )
            }
            return BangumiIndexPage(items: items, hasNext: (payload.hasNext ?? 0) != 0)
        } catch {
            return BangumiIndexPage(items: [], hasNext: false)
        }
    }

    /// 番剧/影视季详情与剧集列表
    func pgcSeason(seasonID: Int) async -> BangumiSeason? {
        guard seasonID > 0 else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/pgc/view/web/season",
                query: ["season_id": "\(seasonID)"],
                as: PGCSeasonPayload.self
            )
            guard envelope.code == 0, let payload = envelope.data else { return nil }
            let episodes = (payload.episodes ?? []).compactMap { item -> BangumiEpisode? in
                let epID = item.epID ?? item.id ?? 0
                guard epID > 0 else { return nil }
                return BangumiEpisode(
                    id: epID,
                    aid: item.aid ?? 0,
                    bvid: item.bvid ?? "",
                    cid: item.cid ?? 0,
                    title: item.title ?? "第 \(epID) 话",
                    longTitle: item.longTitle ?? "",
                    coverURL: item.cover ?? payload.cover ?? "",
                    duration: (item.duration ?? 0) / 1000
                )
            }
            return BangumiSeason(
                id: payload.seasonID ?? seasonID,
                title: payload.title ?? "番剧",
                coverURL: payload.cover ?? "",
                evaluate: payload.evaluate ?? "",
                score: payload.rating?.score ?? 0,
                areas: (payload.areas ?? []).compactMap(\.name),
                episodes: episodes
            )
        } catch {
            return nil
        }
    }
}
