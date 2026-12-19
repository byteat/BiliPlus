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
