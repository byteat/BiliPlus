import Foundation

private struct TrendingPayload: Decodable {
    struct Item: Decodable {
        let keyword: String?
        let showName: String?
        let heatScore: Int?
        private enum CodingKeys: String, CodingKey {
            case keyword
            case showName = "show_name"
            case heatScore = "heat_score"
        }
    }
    struct Trending: Decodable {
        let list: [Item]?
    }
    let list: [Item]?
    let trending: Trending?
}

extension BiliService {
    /// 全站热搜榜
    func trendingKeywords(limit: Int = 20) async -> [String] {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/v2/search/trending/ranking",
                query: ["limit": "\(max(1, limit))"],
                as: TrendingPayload.self
            )
            guard envelope.code == 0, let data = envelope.data else { return [] }
            let items = data.list ?? data.trending?.list ?? []
            return items.compactMap { item in
                let text = item.showName?.isEmpty == false ? item.showName : item.keyword
                guard let text, !text.isEmpty else { return nil }
                return text
            }
        } catch {
            return []
        }
    }

    /// 搜索框默认词
    func defaultSearchKeyword() async -> String? {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/wbi/search/default",
                as: DefaultSearchPayload.self
            )
            return envelope.data?.showName ?? envelope.data?.name
        } catch {
            return nil
        }
    }

    /// 输入联想
    func searchSuggestions(keyword: String) async -> [String] {
        guard !keyword.isEmpty else { return [] }
        guard let url = URLComponents(string: "https://s.search.bilibili.com/main/suggest") else { return [] }
        var components = url
        components.queryItems = [
            URLQueryItem(name: "term", value: keyword),
            URLQueryItem(name: "main_ver", value: "v1"),
            URLQueryItem(name: "highlight", value: ""),
        ]
        guard let finalURL = components.url else { return [] }
        do {
            let (data, _) = try await URLSession.shared.data(from: finalURL)
            let decoded = try JSONDecoder().decode(SuggestPayload.self, from: data)
            return (decoded.result?.tag ?? []).compactMap { $0.value ?? $0.name }
        } catch {
            return []
        }
    }
}

private struct DefaultSearchPayload: Decodable {
    let name: String?
    let showName: String?
    private enum CodingKeys: String, CodingKey {
        case name
        case showName = "show_name"
    }
}

private struct SuggestPayload: Decodable {
    struct Result: Decodable {
        struct Tag: Decodable {
            let value: String?
            let name: String?
        }
        let tag: [Tag]?
    }
    let result: Result?
}

// MARK: - 非视频类型搜索

private struct SearchUserPayload: Decodable {
    struct Item: Decodable {
        let mid: Int?
        let uname: String?
        let usign: String?
        let fans: Int?
        let videos: Int?
        let upic: String?
    }
    let result: [Item]?
}

private struct SearchPGCPayload: Decodable {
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
    let result: [Item]?
}

private struct SearchLivePayload: Decodable {
    struct Item: Decodable {
        let roomID: Int?
        let uid: Int?
        let uname: String?
        let uface: String?
        let face: String?
        let cover: String?
        let pic: String?
        let title: String?
        let cateName: String?
        let online: Int?
        private enum CodingKeys: String, CodingKey {
            case roomID = "roomid"
            case uid, uname, uface, face, cover, pic, title, online
            case cateName = "cate_name"
        }
    }
    let result: [Item]?
}

private struct SearchArticlePayload: Decodable {
    struct Item: Decodable {
        let id: Int?
        let title: String?
        let desc: String?
        let imageURLs: [String]?
        let view: Int?
        let categoryName: String?
        private enum CodingKeys: String, CodingKey {
            case id, title, desc, view
            case imageURLs = "image_urls"
            case categoryName = "category_name"
        }
    }
    let result: [Item]?
}

extension BiliService {
    private func searchKeywordQuery(
        searchType: String,
        keyword: String,
        page: Int,
        order: String,
        duration: String
    ) -> [String: String] {
        [
            "search_type": searchType,
            "keyword": keyword,
            "page": "\(max(1, page))",
            "page_size": "20",
            "order": order,
            "duration": duration,
            "platform": "pc",
            "web_location": "1430654",
        ]
    }

    func searchUsers(keyword: String, page: Int = 1, order: String = "totalrank") async -> [SearchUser] {
        guard !keyword.isEmpty else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/wbi/search/type",
                query: searchKeywordQuery(searchType: "bili_user", keyword: keyword, page: page, order: order, duration: "0"),
                signed: true,
                as: SearchUserPayload.self
            )
            guard envelope.code == 0, let list = envelope.data?.result else { return [] }
            return list.compactMap { item in
                guard let mid = item.mid, mid > 0 else { return nil }
                return SearchUser(
                    id: mid,
                    name: (item.uname ?? "用户").strippingBiliHTML,
                    face: item.upic ?? "",
                    sign: (item.usign ?? "").strippingBiliHTML,
                    fans: item.fans ?? 0,
                    videos: item.videos ?? 0
                )
            }
        } catch {
            return []
        }
    }

    func searchPGC(keyword: String, isMovie: Bool, page: Int = 1) async -> [BangumiItem] {
        guard !keyword.isEmpty else { return [] }
        let searchType = isMovie ? "media_ft" : "media_bangumi"
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/wbi/search/type",
                query: searchKeywordQuery(searchType: searchType, keyword: keyword, page: page, order: "totalrank", duration: "0"),
                signed: true,
                as: SearchPGCPayload.self
            )
            guard envelope.code == 0, let list = envelope.data?.result else { return [] }
            return list.compactMap { item in
                guard let seasonID = item.seasonID, seasonID > 0 else { return nil }
                return BangumiItem(
                    id: seasonID,
                    title: (item.title ?? "未命名").strippingBiliHTML,
                    coverURL: item.cover ?? "",
                    indexShow: item.indexShow ?? "",
                    badge: item.badge ?? ""
                )
            }
        } catch {
            return []
        }
    }

    func searchLive(keyword: String, page: Int = 1) async -> [LiveRoomItem] {
        guard !keyword.isEmpty else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/wbi/search/type",
                query: searchKeywordQuery(searchType: "live_room", keyword: keyword, page: page, order: "totalrank", duration: "0"),
                signed: true,
                as: SearchLivePayload.self
            )
            guard envelope.code == 0, let list = envelope.data?.result else { return [] }
            return list.compactMap { item in
                guard let roomID = item.roomID, roomID > 0 else { return nil }
                return LiveRoomItem(
                    id: roomID,
                    uid: item.uid ?? 0,
                    title: (item.title ?? "直播间").strippingBiliHTML,
                    uname: (item.uname ?? "主播").strippingBiliHTML,
                    coverURL: item.cover ?? item.pic ?? "",
                    faceURL: item.face ?? item.uface ?? "",
                    areaName: item.cateName ?? "直播",
                    watchedText: item.online.map { "\(compactNumber($0)) 人气" } ?? ""
                )
            }
        } catch {
            return []
        }
    }

    func searchArticles(keyword: String, page: Int = 1) async -> [SearchArticle] {
        guard !keyword.isEmpty else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/wbi/search/type",
                query: searchKeywordQuery(searchType: "article", keyword: keyword, page: page, order: "totalrank", duration: "0"),
                signed: true,
                as: SearchArticlePayload.self
            )
            guard envelope.code == 0, let list = envelope.data?.result else { return [] }
            return list.compactMap { item in
                guard let id = item.id, id > 0 else { return nil }
                return SearchArticle(
                    id: id,
                    title: (item.title ?? "专栏").strippingBiliHTML,
                    desc: (item.desc ?? "").strippingBiliHTML,
                    cover: item.imageURLs?.first ?? "",
                    view: item.view ?? 0,
                    category: item.categoryName ?? "专栏"
                )
            }
        } catch {
            return []
        }
    }
}
