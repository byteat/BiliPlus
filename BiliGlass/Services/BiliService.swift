import Foundation

/// 直接访问 B 站公开接口；失败时回退到本地演示数据，保证界面永远可用。
@MainActor
final class BiliService {
    static let shared = BiliService()

    func popular(page: Int = 1) async -> [Video] {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/popular",
                query: ["ps": "20", "pn": "\(page)"],
                as: PopularList.self
            )
            guard envelope.code == 0, let list = envelope.data?.list, !list.isEmpty else {
                return DemoData.videos
            }
            SearchCache.videos = list
            return list
        } catch {
            return DemoData.videos
        }
    }

    func recommended() async -> [Video] {
        let videos = await popular()
        return videos.enumerated().map { $0.element }.shuffled()
    }

    func search(keyword: String, kind: SearchKind) async -> [Video] {
        guard !keyword.isEmpty else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/search/type",
                query: ["search_type": "video", "keyword": keyword, "page": "1"],
                as: SearchResultEnvelope.self
            )
            guard envelope.code == 0, let results = envelope.data?.result, !results.isEmpty else {
                return DemoData.videos.filter { $0.title.localizedCaseInsensitiveContains(keyword) }
            }
            return results.map { $0.asVideo }
        } catch {
            return DemoData.videos.filter { $0.title.localizedCaseInsensitiveContains(keyword) }
        }
    }

    func video(bvid: String) async -> Video? {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/view",
                query: ["bvid": bvid],
                as: Video.self
            )
            return envelope.code == 0 ? envelope.data : nil
        } catch {
            return DemoData.videos.first { $0.bvid == bvid }
        }
    }

    func comments(aid: Int, sort: CommentSort) async -> [Comment] {
        let key = "\(aid)-\(sort.rawValue)"
        if let cached = SearchCache.comments[key] { return cached }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/v2/reply",
                query: [
                    "pn": "1", "ps": "20", "type": "1",
                    "oid": "\(aid)", "sort": "\(sort.rawValue)",
                ],
                as: ReplyList.self
            )
            guard envelope.code == 0, let replies = envelope.data?.replies, !replies.isEmpty else {
                return DemoData.comments
            }
            SearchCache.comments[key] = replies
            return replies
        } catch {
            return DemoData.comments
        }
    }

    func dynamics() async -> [DynamicItem] {
        // 动态接口需要登录态与 WBI 签名，演示版直接返回本地样例
        SearchCache.dynamics = DemoData.dynamics
        return DemoData.dynamics
    }

    func categories() -> [Category] { DemoData.categories }

    func liveRooms() -> [(title: String, viewers: Int)] {
        DemoData.liveTitles.enumerated().map { ($0.element, 1200 + $0.offset * 830) }
    }
}

struct SearchResultEnvelope: Decodable {
    let result: [SearchVideo]?
}
