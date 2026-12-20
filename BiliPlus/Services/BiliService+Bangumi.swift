import Foundation

struct BangumiIndexPage {
    let items: [BangumiItem]
    let hasNext: Bool
    var failed: Bool = false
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
    struct UserStatus: Decodable { let follow: Int? }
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
        let badge: String?
        let showTitle: String?
        private enum CodingKeys: String, CodingKey {
            case id, aid, bvid, cid, title, cover, duration, badge
            case epID = "ep_id"
            case longTitle = "long_title"
            case showTitle = "show_title"
        }
    }
    let seasonID: Int?
    let title: String?
    let cover: String?
    let evaluate: String?
    let rating: Rating?
    let areas: [Area]?
    let episodes: [Episode]?
    let userStatus: UserStatus?
    private enum CodingKeys: String, CodingKey {
        case title, cover, evaluate, rating, areas, episodes
        case seasonID = "season_id"
        case userStatus = "user_status"
    }
}

/// `/pgc/view/web/season` 的响应把内容放在顶层 `result`（不是 `data`）
private struct PGCSeasonEnvelope: Decodable {
    let code: Int?
    let message: String?
    let result: PGCSeasonPayload?
}

extension BiliService {
    /// 番剧索引（season_type=1 番剧），按官方推荐/热度排序
    func pgcIndex(seasonType: Int, page: Int = 1) async -> BangumiIndexPage {
        await pgcIndexRequest(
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
            label: "seasonType=\(seasonType)"
        )
    }

    /// 影视索引（index_type: 102 全部 2 电影 5 电视剧 3 纪录片 7 综艺），与 PiliPlus 影视索引一致。
    /// 该索引不使用 season_type，筛选字段随类型不同（电影/电视剧/纪录片/综艺带 area、release_date、season_status 等）。
    func pgcIndex(indexType: Int, page: Int = 1) async -> BangumiIndexPage {
        var query: [String: String] = [
            "st": "1",
            "order": "8",
            "type": "0",
            "index_type": "\(indexType)",
            "pagesize": "21",
            "page": "\(max(1, page))",
        ]
        switch indexType {
        case 102:
            query["style_id"] = "-1"
            query["season_status"] = "-1"
        case 2, 5:
            query["area"] = "-1"
            query["style_id"] = "-1"
            query["release_date"] = "-1"
            query["season_status"] = "-1"
        case 3:
            query["style_id"] = "-1"
            query["producer_id"] = "-1"
            query["release_date"] = "-1"
            query["season_status"] = "-1"
        default:
            query["style_id"] = "-1"
            query["season_status"] = "-1"
        }
        return await pgcIndexRequest(query: query, label: "indexType=\(indexType)")
    }

    private func pgcIndexRequest(query: [String: String], label: String) async -> BangumiIndexPage {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/pgc/season/index/result",
                query: query,
                as: PGCIndexPayload.self
            )
            guard envelope.code == 0, let payload = envelope.data else {
                NSLog("%@", "[Bangumi] index \(label) page=\(query["page"] ?? "1") code=\(envelope.code) message=\(envelope.message ?? "") failed=true")
                return BangumiIndexPage(items: [], hasNext: false, failed: true)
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
            NSLog("%@", "[Bangumi] index \(label) page=\(query["page"] ?? "1") code=0 count=\(items.count) hasNext=\(payload.hasNext ?? 0)")
            return BangumiIndexPage(items: items, hasNext: (payload.hasNext ?? 0) != 0)
        } catch {
            NSLog("%@", "[Bangumi] index \(label) page=\(query["page"] ?? "1") error=\(error.localizedDescription)")
            return BangumiIndexPage(items: [], hasNext: false, failed: true)
        }
    }

    /// 番剧/影视季详情与剧集列表
    func pgcSeason(seasonID: Int) async -> BangumiSeason? {
        guard seasonID > 0 else { return nil }
        do {
            // 该接口返回顶层 result，不是 data：用原始 Data 解码 PGCSeasonEnvelope
            let data = try await APIClient.shared.getData(
                "/pgc/view/web/season",
                query: ["season_id": "\(seasonID)"]
            )
            let envelope = try JSONDecoder().decode(PGCSeasonEnvelope.self, from: data)
            guard envelope.code == 0, let payload = envelope.result else {
                NSLog("%@", "[Bangumi] season id=\(seasonID) code=\(envelope.code ?? -1) message=\(envelope.message ?? "") failed=true")
                return nil
            }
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
                    duration: (item.duration ?? 0) / 1000,
                    badge: item.badge ?? ""
                )
            }
            let season = BangumiSeason(
                id: payload.seasonID ?? seasonID,
                title: payload.title ?? "番剧",
                coverURL: payload.cover ?? "",
                evaluate: payload.evaluate ?? "",
                score: payload.rating?.score ?? 0,
                areas: (payload.areas ?? []).compactMap(\.name),
                episodes: episodes,
                followed: (payload.userStatus?.follow ?? 0) != 0
            )
            NSLog("%@", "[Bangumi] season id=\(seasonID) code=0 title=\(season.title.prefix(24)) episodes=\(episodes.count) score=\(season.score) follow=\(season.followed)")
            return season
        } catch {
            NSLog("%@", "[Bangumi] season id=\(seasonID) error=\(error.localizedDescription)")
            return nil
        }
    }
}

private struct FollowPGCData: Decodable {
    struct Item: Decodable {
        let seasonID: Int?
        let title: String?
        let cover: String?
        private enum CodingKeys: String, CodingKey {
            case seasonID = "season_id"
            case title, cover
        }
    }
    let list: [Item]?
    let hasMore: Bool?
    private enum CodingKeys: String, CodingKey {
        case list
        case hasMore = "has_more"
    }
}

extension BiliService {
    /// 追番/追剧列表（type: 1 番剧 2 影视）
    func followingPGC(type: Int, page: Int = 1) async -> ([BangumiItem], Bool) {
        guard CredentialStore.current != nil, AccountStore.shared.profile.mid > 0 else {
            return ([], false)
        }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/space/bangumi/follow/list",
                query: [
                    "vmid": "\(AccountStore.shared.profile.mid)",
                    "type": "\(type)",
                    "pn": "\(max(1, page))",
                    "ps": "20",
                ],
                as: FollowPGCData.self
            )
            guard envelope.code == 0, let data = envelope.data else { return ([], false) }
            let items: [BangumiItem] = (data.list ?? []).compactMap { item in
                guard let seasonID = item.seasonID, seasonID > 0 else { return nil }
                return BangumiItem(
                    id: seasonID,
                    title: (item.title ?? "未命名").strippingBiliHTML,
                    coverURL: item.cover ?? "",
                    indexShow: "",
                    badge: ""
                )
            }
            return (items, data.hasMore ?? false)
        } catch {
            return ([], false)
        }
    }

    /// 追番 / 取消追番
    func followPGC(seasonID: Int, follow: Bool) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        guard seasonID > 0 else { return .failure("缺少番剧 ID") }
        do {
            let response = try await APIClient.shared.postForm(
                follow ? "/pgc/web/follow/add" : "/pgc/web/follow/del",
                form: ["season_id": "\(seasonID)"]
            )
            if response.code == 0 {
                return .success(follow ? "已追番" : "已取消追番")
            }
            // 部分接口返回 result.toast 而非 code==0 的消息结构，code==0 已覆盖
            return .failure(response.message ?? "操作失败")
        } catch {
            return .failure("网络错误，请稍后重试")
        }
    }
}
