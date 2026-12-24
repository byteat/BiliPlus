import Foundation

struct PlayURLData: Decodable {
    let quality: Int?
    let durl: [Durl]?

    struct Durl: Decodable {
        let url: String?
        let backupUrl: [String]?
        private enum CodingKeys: String, CodingKey {
            case url
            case backupUrl = "backup_url"
        }
    }
}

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

    /// 热门主列表：对齐 PiliPlus HotController（`/x/web-interface/popular`，pn/ps 分页，ps=20）。
    /// 失败时明确返回 failed，不用演示数据或推荐流冒充。
    func popularOutcome(page: Int) async -> (videos: [Video], failed: Bool, message: String?) {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/popular",
                query: ["pn": "\(max(1, page))", "ps": "20"],
                as: PopularList.self
            )
            guard envelope.code == 0, let list = envelope.data?.list else {
                return ([], true, envelope.message ?? "热门接口返回异常（\(envelope.code)）")
            }
            return (list, false, nil)
        } catch {
            return ([], true, error.localizedDescription)
        }
    }

    /// 推荐流：按设置里的推荐来源调用 App 或 Web 推荐接口（详见 BiliService+Recommend.swift）。
    /// 失败时不再用热门接口冒充，由首页展示错误并提供重试。
    func recommended(page: Int = 1) async -> [Video] {
        await recommendedOutcome(page: page).videos
    }

    /// 可区分「真实无结果」与「接口失败」的搜索结果
    struct SearchResult<T> {
        let items: [T]
        let failed: Bool
        let message: String?

        static func success(_ items: [T]) -> SearchResult<T> {
            SearchResult(items: items, failed: false, message: nil)
        }

        static func failure(_ message: String) -> SearchResult<T> {
            SearchResult(items: [], failed: true, message: message)
        }
    }

    func search(
        keyword: String,
        kind: SearchKind,
        order: String = "totalrank",
        duration: String = "0",
        page: Int = 1,
        tids: Int = 0
    ) async -> [Video] {
        await searchOutcome(keyword: keyword, kind: kind, order: order, duration: duration, page: page, tids: tids).items
    }

    func searchOutcome(
        keyword: String,
        kind: SearchKind,
        order: String = "totalrank",
        duration: String = "0",
        page: Int = 1,
        tids: Int = 0
    ) async -> SearchResult<Video> {
        guard !keyword.isEmpty else { return .success([]) }
        let searchType: String
        switch kind {
        case .all: searchType = "video"
        case .video: searchType = "video"
        case .bangumi: searchType = "media_bangumi"
        case .movie: searchType = "media_ft"
        case .user: searchType = "bili_user"
        case .live: searchType = "live"
        case .article: searchType = "article"
        }
        var query: [String: String] = [
            "search_type": searchType,
            "keyword": keyword,
            "page": "\(max(1, page))",
            "page_size": "20",
            "order": order,
            "duration": duration,
            "platform": "pc",
            "web_location": "1430654",
        ]
        if kind == .video, tids > 0 {
            query["tids"] = "\(tids)"
        }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/wbi/search/type",
                query: query,
                signed: true,
                bootstrapDevice: false,
                as: SearchResultEnvelope.self
            )
            guard envelope.code == 0 else {
                return .failure(envelope.message ?? "搜索失败（\(envelope.code)）")
            }
            let results = envelope.data?.result ?? []
            return .success(results.map { $0.asVideo })
        } catch {
            if Task.isCancelled || error is CancellationError { return .failure("已取消") }
            return .failure("网络错误，请稍后重试")
        }
    }

    /// 视频真实标签（/x/tag/archive/tags），失败返回空数组，不使用任何演示标签。
    func videoTags(bvid: String) async -> [String] {
        guard !bvid.isEmpty else { return [] }
        struct TagItem: Decodable { let tagName: String?; private enum CodingKeys: String, CodingKey { case tagName = "tag_name" } }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/tag/archive/tags",
                query: ["bvid": bvid],
                as: [TagItem].self
            )
            guard envelope.code == 0, let items = envelope.data else { return [] }
            return items.compactMap { $0.tagName }.filter { !$0.isEmpty }
        } catch {
            return []
        }
    }

    /// 视频背景音乐（BGM）：对齐 PiliPlus 的 `/x/web-interface/view/detail/tag`。
    /// 实测（2026-12-23，匿名 code 0）：该接口必须同时带 `cid` 才会返回 `tag_type == "bgm"` 的识别标签
    /// （同一视频不带 cid 只有 6 条 topic/old_channel 标签，带 cid 后有 7 条且首条为 bgm）。
    /// 因此先取 `/x/web-interface/view` 的 cid，再查 detail/tag；取第一条非空名称的 bgm 标签。
    /// 显示文本：名称以「发现」开头时把「发现」替换为「♫ BGM：」，否则直接前缀「♫ BGM：」。
    /// 无 BGM、空 bvid、请求失败一律返回 nil（静默，不编造）；匿名可用，不依赖登录态。
    func videoBGM(bvid: String) async -> String? {
        guard !bvid.isEmpty else { return nil }
        struct ViewCID: Decodable { let cid: Int? }
        struct DetailTagItem: Decodable {
            let tagName: String?
            let tagType: String?
            private enum CodingKeys: String, CodingKey {
                case tagName = "tag_name"
                case tagType = "tag_type"
            }
        }
        do {
            let view = try await APIClient.shared.envelope(
                "/x/web-interface/view",
                query: ["bvid": bvid],
                as: ViewCID.self
            )
            guard view.code == 0, let cid = view.data?.cid, cid > 0 else { return nil }
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/view/detail/tag",
                query: ["bvid": bvid, "cid": "\(cid)"],
                as: [DetailTagItem].self
            )
            guard envelope.code == 0, let items = envelope.data else { return nil }
            for item in items where item.tagType == "bgm" {
                let name = (item.tagName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { return Self.bgmDisplayText(from: name) }
            }
            return nil
        } catch {
            return nil
        }
    }

    /// BGM 标签名 → 显示文本：「发现《xxx》」→「♫ BGM：《xxx》」，其它名称 →「♫ BGM：名称」。
    static func bgmDisplayText(from rawName: String) -> String {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("发现") {
            return "♫ BGM：" + String(trimmed.dropFirst(2))
        }
        return "♫ BGM：" + trimmed
    }

    /// 视频当前在看人数（PiliPlus `/x/player/online/total`，匿名可用）。
    /// 实测返回 `data.total` 为字符串（如 "1000+"、"375"），`data.count` 为精确人数字符串。
    /// 取 total 展示；失败、code 非 0、无 cid 时返回 nil（不伪造），并按 bvid+cid 内存缓存避免重复请求。
    private static var onlineCountCache: [String: String] = [:]

    func videoOnlineCount(bvid: String, aid: Int, cid: Int) async -> String? {
        guard !bvid.isEmpty, cid > 0 else { return nil }
        let key = "\(bvid)-\(cid)"
        if let cached = Self.onlineCountCache[key] { return cached }
        struct OnlineTotalData: Decodable {
            let total: String?
            let count: String?
        }
        var query = ["bvid": bvid, "cid": "\(cid)"]
        if aid > 0 { query["aid"] = "\(aid)" }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/player/online/total",
                query: query,
                as: OnlineTotalData.self
            )
            guard envelope.code == 0, let data = envelope.data else { return nil }
            let text = (data.total ?? data.count)?.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let text, !text.isEmpty else { return nil }
            Self.onlineCountCache[key] = text
            return text
        } catch {
            return nil
        }
    }

    func video(bvid: String) async -> Video? {
        guard !bvid.isEmpty else { return nil }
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

    /// 楼中楼回复分页（/x/v2/reply/reply）
    func commentReplies(oid: Int, root: Int64, page: Int, type: Int = 1) async -> [Comment] {
        guard oid > 0, root > 0 else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/v2/reply/reply",
                query: [
                    "oid": "\(oid)",
                    "type": "\(type)",
                    "root": "\(root)",
                    "pn": "\(max(1, page))",
                    "ps": "20",
                    "web_location": "1315871",
                ],
                as: ReplyRepliesPayload.self
            )
            return envelope.code == 0 ? (envelope.data?.replies ?? []) : []
        } catch {
            return []
        }
    }

    /// 相关推荐视频
    func relatedVideos(aid: Int) async -> [Video] {
        guard aid > 0 else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/archive/related",
                query: ["aid": "\(aid)"],
                as: [Video].self
            )
            return envelope.code == 0 ? (envelope.data ?? []) : []
        } catch {
            return []
        }
    }

    /// 获取合流 MP4 播放地址（platform=html5，最高 720P），供 AVPlayer 直接播放。
    func muxedPlayURL(for video: Video, cid: Int? = nil) async -> URL? {
        var targetCID = cid ?? video.cid
        if targetCID <= 0, !video.bvid.isEmpty,
           let detail = await self.video(bvid: video.bvid) {
            targetCID = detail.cid > 0 ? detail.cid : (detail.pages.first?.cid ?? 0)
        }
        guard targetCID > 0 else { return nil }

        var query: [String: String] = [
            "cid": "\(targetCID)",
            "qn": "64",
            "platform": "html5",
            "high_quality": "1",
        ]
        if !video.bvid.isEmpty {
            query["bvid"] = video.bvid
        } else if video.aid > 0 {
            query["avid"] = "\(video.aid)"
        }

        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/player/playurl",
                query: query,
                as: PlayURLData.self
            )
            guard envelope.code == 0, let raw = envelope.data?.durl?.first?.url else {
                return nil
            }
            return Self.httpsURL(raw)
        } catch {
            return nil
        }
    }

    private static func httpsURL(_ raw: String) -> URL? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("//") { text = "https:" + text }
        if text.hasPrefix("http://") {
            text = "https://" + String(text.dropFirst("http://".count))
        }
        return URL(string: text)
    }

    /// 评论主接口：pagination_str 只带 offset（PiliPlus 同款），实测带 is_truncated/local_users
    /// 会被 B 站只回 3 条；极简 pagination_str + main/wbi-main 每页稳定返回 20 条并给出 next 游标。
    /// 匿名不带 buvid 设备 Cookie，登录态自动带登录 Cookie。
    func comments(aid: Int, sort: CommentSort, offset: String = "", type: Int = 1) async -> CommentPage {
        if type != 1 {
            return await legacyComments(oid: aid, type: type, sort: sort, page: Int(offset) ?? 1)
        }
        let paginationStr = "{\"offset\":\"\(offset)\"}"
        let query: [String: String] = [
            "oid": "\(aid)",
            "type": "1",
            "mode": sort == .hot ? "3" : "2",
            "pagination_str": paginationStr,
        ]
        if let data = await fetchReplyMain(query, signed: false) {
            let page = Self.commentPage(from: data, offset: offset)
            if !page.comments.isEmpty { return page }
        }
        // 签名接口兜底（登录态可返回更多）
        if let data = await fetchReplyMain(query, signed: true) {
            let page = Self.commentPage(from: data, offset: offset)
            if !page.comments.isEmpty { return page }
        }
        // 老分页接口兜底
        let legacy = await legacyComments(oid: aid, type: 1, sort: sort, page: 1)
        if !legacy.comments.isEmpty { return legacy }
        // 全部失败才回退演示数据（只在首屏）
        if offset.isEmpty {
            return CommentPage(comments: DemoData.comments, nextOffset: "", isEnd: true, total: DemoData.comments.count)
        }
        return CommentPage(comments: [], nextOffset: "", isEnd: true, total: 0)
    }

    /// 评论区官方表情字典（[doge] → 图片 URL）：优先拉取表情面板，合并历史已见表情由 CommentsView 处理
    func replyEmotes() async -> [String: String] {
        for signed in [true, false] {
            do {
                let envelope = try await APIClient.shared.envelope(
                    "/x/emote/user/panel/web",
                    query: ["business": "reply"],
                    signed: signed,
                    bootstrapDevice: true,
                    as: ReplyEmotePanelData.self
                )
                guard envelope.code == 0 else { continue }
                var map: [String: String] = [:]
                for pkg in envelope.data?.packages ?? [] {
                    for item in pkg.emotes ?? [] {
                        guard let key = item.text, !key.isEmpty else { continue }
                        let raw = (item.gifUrl?.isEmpty == false ? item.gifUrl : nil) ?? item.url ?? ""
                        guard !raw.isEmpty else { continue }
                        map[key] = raw.hasPrefix("//") ? "https:" + raw : raw.replacingOccurrences(of: "http://", with: "https://")
                    }
                }
                if !map.isEmpty { return map }
            } catch {
                continue
            }
        }
        return [:]
    }

    private func fetchReplyMain(_ query: [String: String], signed: Bool) async -> ReplyMainData? {
        do {
            let envelope = try await APIClient.shared.envelope(
                signed ? "/x/v2/reply/wbi/main" : "/x/v2/reply/main",
                query: query,
                signed: signed,
                // 评论接口：匿名时不带 buvid 设备 Cookie（实测带 buvid3/4/nut 只回 3 条，
                // 空 Cookie 回 20 条）；登录态仍会由 APIClient 自动带登录 Cookie。
                bootstrapDevice: false,
                as: ReplyMainData.self
            )
            guard envelope.code == 0 else { return nil }
            return envelope.data
        } catch {
            return nil
        }
    }

    private func legacyComments(oid: Int, type: Int, sort: CommentSort, page: Int) async -> CommentPage {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/v2/reply",
                query: [
                    "type": "\(type)",
                    "oid": "\(oid)",
                    "pn": "\(max(1, page))",
                    "ps": "20",
                    "sort": sort == .hot ? "2" : "0",
                ],
                as: LegacyReplyPayload.self
            )
            guard envelope.code == 0, let data = envelope.data else {
                return CommentPage(comments: [], nextOffset: "", isEnd: true, total: 0)
            }
            let replies = data.replies ?? []
            let total = data.page?.count ?? replies.count
            let next = replies.count >= 20 ? "\(page + 1)" : ""
            return CommentPage(comments: replies, nextOffset: next, isEnd: next.isEmpty, total: total)
        } catch {
            return CommentPage(comments: [], nextOffset: "", isEnd: true, total: 0)
        }
    }

    private static func commentPage(from data: ReplyMainData, offset: String) -> CommentPage {
        let uploaderMid = data.upper?.mid
        var result: [Comment] = []

        func prepare(_ item: Comment, pinned: Bool) -> Comment {
            var copy = item
            copy.isPinned = copy.isPinned || pinned
            if let uploaderMid, copy.authorMid == uploaderMid {
                copy.isUploader = true
            }
            return copy
        }

        if offset.isEmpty, let top = data.topReplies {
            result.append(contentsOf: top.map { prepare($0, pinned: true) })
        }
        if let replies = data.replies {
            result.append(contentsOf: replies.map { prepare($0, pinned: false) })
        }

        var seen = Set<Int64>()
        result = result.filter { seen.insert($0.id).inserted }
        let next = data.cursor?.paginationReply?.nextOffset ?? ""
        let isEnd = data.cursor?.isEnd ?? next.isEmpty
        let total = data.cursor?.allCount ?? result.count
        return CommentPage(comments: result, nextOffset: isEnd ? "" : next, isEnd: isEnd, total: total)
    }

    /// 排行榜（真实 ranking/v2，不静默回退热门，失败时返回 failed 供 UI 显示错误态）
    func rankingList(rid: Int) async -> (videos: [Video], failed: Bool) {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/ranking/v2",
                query: ["rid": "\(rid)", "type": "all"],
                as: PopularList.self
            )
            if envelope.code == 0, let list = envelope.data?.list {
                return (list, false)
            }
        } catch {}
        return ([], true)
    }

    /// 分区排行榜：每个分区返回约 100 条视频。
    func rankingVideos(rid: Int) async -> [Video] {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/ranking/v2",
                query: ["rid": "\(rid)", "type": "all"],
                as: PopularList.self
            )
            if envelope.code == 0, let list = envelope.data?.list, !list.isEmpty {
                return list
            }
        } catch {
            // fall through
        }
        // 分区接口失败时回退到真实全站热门，而不是示例视频，避免刷新后只剩几条演示数据
        return await popular()
    }

    func dynamics() async -> [DynamicItem] {
        SearchCache.dynamics = DemoData.dynamics
        return DemoData.dynamics
    }

    // MARK: - 分区 / 排行真实化（E5）

    /// 分区视频列表（真实 `/x/web-interface/newlist`）：支持最新 pubdate / 最多播放 click / 最多收藏 stow 排序与分页
    func regionVideoPage(rid: Int, order: String = "pubdate", page: Int = 1) async -> RegionVideoPage {
        // newlist 忽略 order 参数且只返回最新投稿（stat 全为 0）：按播放/收藏排序时改用该分区真实排行榜 ranking/v2
        // （已带真实播放/收藏等统计），再在本地按所选指标排序；排行榜不可用时再回退 newlist + 逐条回填统计。
        if order == "click" || order == "stow" {
            let ranked = await rankingList(rid: rid)
            if !ranked.videos.isEmpty {
                var list = ranked.videos
                if order == "click" {
                    list.sort { $0.stats.view > $1.stats.view }
                } else {
                    list.sort { $0.stats.favorite > $1.stats.favorite }
                }
                return RegionVideoPage(videos: list, page: 1, hasMore: false, failed: false)
            }
        }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/newlist",
                query: ["rid": "\(rid)", "type": "0", "pn": "\(max(1, page))", "ps": "20", "order": order],
                as: NewlistData.self
            )
            if envelope.code == 0, let data = envelope.data {
                let list = data.archives ?? []
                let pageNum = data.page?.num ?? page
                let size = max(data.page?.size ?? 20, 1)
                let total = data.page?.count ?? list.count
                // newlist 的 archives[].stat 全为 0 且忽略 order 参数：逐条用 /x/web-interface/view 回填真实统计，
                // 再按所选排序在本地重排（最新保持接口顺序；最多播放按 view；最多收藏按 favorite）。
                var videos = await Self.enrichStatistics(list)
                switch order {
                case "click": videos.sort { $0.stats.view > $1.stats.view }
                case "stow": videos.sort { $0.stats.favorite > $1.stats.favorite }
                default: break
                }
                return RegionVideoPage(videos: videos, page: pageNum, hasMore: pageNum * size < total, failed: false)
            }
        } catch {
            // 回退到该分区排行榜
        }
        // newlist 失败：回退该分区排行榜（真实 ranking/v2），仍失败才标记 failed
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/ranking/v2",
                query: ["rid": "\(rid)", "type": "all"],
                as: PopularList.self
            )
            if envelope.code == 0, let list = envelope.data?.list, !list.isEmpty {
                return RegionVideoPage(videos: list, page: 1, hasMore: false, failed: false)
            }
        } catch {}
        return RegionVideoPage(videos: [], page: page, hasMore: false, failed: true)
    }

    /// 用 /x/web-interface/view 并行回填每个视频的真实播放/弹幕/点赞/投币/收藏/分享统计（newlist 自带 stat 全为 0）
    private static func enrichStatistics(_ videos: [Video]) async -> [Video] {
        await withTaskGroup(of: (Int, Video).self) { group in
            for (index, video) in videos.enumerated() {
                group.addTask {
                    guard !video.bvid.isEmpty else { return (index, video) }
                    do {
                        let envelope = try await APIClient.shared.envelope(
                            "/x/web-interface/view",
                            query: ["bvid": video.bvid],
                            as: ArchiveStatData.self
                        )
                        if envelope.code == 0, let stats = envelope.data?.stat {
                            let updated = Video(
                                bvid: video.bvid,
                                aid: video.aid,
                                cid: video.cid,
                                title: video.title,
                                coverURL: video.coverURL,
                                description: video.description,
                                duration: video.duration,
                                publishedAt: video.publishedAt,
                                uploader: video.uploader,
                                stats: stats,
                                pages: video.pages
                            )
                            return (index, updated)
                        }
                    } catch {}
                    return (index, video)
                }
            }
            var result = videos
            for await (index, video) in group { result[index] = video }
            return result
        }
    }

    /// 分区树接口探测：可用返回真实树，否则返回 nil（UI 回退本地分区映射并标注）
    func regionTree() async -> [Category]? {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/region/index",
                as: RegionTreeData.self
            )
            guard envelope.code == 0, let list = envelope.data?.list, !list.isEmpty else { return nil }
            let mapped = list.compactMap { item -> Category? in
                guard let tid = item.tid, let name = item.name, !name.isEmpty else { return nil }
                let local = CategoryCatalog.all.first { $0.id == tid }
                return Category(id: tid, name: name, symbol: local?.symbol ?? "square.grid.2x2.fill", tint: local?.tint ?? "#5AC8FA", videos: [])
            }
            return mapped.isEmpty ? nil : mapped
        } catch {
            return nil
        }
    }

    /// 每周必看：真实 `/x/web-interface/popular/series/list`
    func weeklyIssues() async -> [WeeklyIssue] {
        // 参数与 Referer 对齐 PiliPlus（VideoHttp.popularSeriesList）
        for signed in [true, false] {
            do {
                let envelope = try await APIClient.shared.envelope(
                    "/x/web-interface/popular/series/list",
                    query: ["web_location": "333.934"],
                    signed: signed,
                    referer: "https://www.bilibili.com/v/popular/weekly",
                    as: WeeklyListData.self
                )
                guard envelope.code == 0, let list = envelope.data?.list else { continue }
                return list.compactMap { item in
                    guard let number = item.number else { return nil }
                    return WeeklyIssue(number: number, subject: item.subject ?? "每周必看", name: item.name ?? "第\(number)期")
                }
            } catch {}
        }
        return []
    }

    /// 每周必看某一期的视频：真实 `/x/web-interface/popular/series/one`（先 WBI 签名，再普通请求）
    func weeklyVideos(number: Int) async -> (videos: [Video], failed: Bool) {
        for signed in [true, false] {
            do {
                let envelope = try await APIClient.shared.envelope(
                    "/x/web-interface/popular/series/one",
                    // 参数与 Referer 对齐 PiliPlus（VideoHttp.popularSeriesOne）
                    query: ["number": "\(number)", "web_location": "333.934"],
                    signed: signed,
                    referer: "https://www.bilibili.com/v/popular/weekly?num=\(number)",
                    as: PopularList.self
                )
                if envelope.code == 0, let list = envelope.data?.list {
                    return (list, false)
                }
            } catch {}
        }
        return ([], true)
    }

    /// 入站必刷：真实 `/x/web-interface/popular/precious`
    func preciousVideos(page: Int = 1) async -> (videos: [Video], failed: Bool) {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/popular/precious",
                query: ["page_size": "20", "page": "\(max(1, page))"],
                as: PopularList.self
            )
            if envelope.code == 0, let list = envelope.data?.list {
                return (list, false)
            }
        } catch {}
        return ([], true)
    }

    func categories() -> [Category] { CategoryCatalog.all }

    /// 分区视频：优先使用分区动态接口（ps=20，可分页），失败回退排行榜
    func regionVideos(rid: Int, page: Int = 1) async -> [Video] {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/dynamic/region",
                query: ["rid": "\(rid)", "ps": "20", "pn": "\(max(1, page))"],
                as: PopularList.self
            )
            if envelope.code == 0, let list = envelope.data?.list, !list.isEmpty {
                return list
            }
        } catch {
            // 回退排行榜
        }
        return await rankingVideos(rid: rid)
    }

    func liveRooms() -> [(title: String, viewers: Int)] {
        DemoData.liveTitles.enumerated().map { ($0.element, 1200 + $0.offset * 830) }
    }
}

private struct ReplyRepliesPayload: Decodable {
    let replies: [Comment]?
}

private struct LegacyReplyPayload: Decodable {
    struct Page: Decodable { let count: Int? }
    let replies: [Comment]?
    let page: Page?
}

struct SearchResultEnvelope: Decodable {
    let result: [SearchVideo]?
}


struct RegionVideoPage {
    let videos: [Video]
    let page: Int
    let hasMore: Bool
    var failed: Bool = false
}

private struct NewlistPageInfo: Decodable {
    let num: Int?
    let size: Int?
    let count: Int?
}

private struct NewlistData: Decodable {
    let archives: [Video]?
    let page: NewlistPageInfo?
}

private struct RegionTreeData: Decodable {
    struct Item: Decodable {
        let tid: Int?
        let name: String?
    }
    let list: [Item]?
}

struct WeeklyIssue: Identifiable, Hashable {
    let number: Int
    let subject: String
    let name: String
    var id: Int { number }
}

private struct WeeklyListData: Decodable {
    struct Issue: Decodable {
        let number: Int?
        let subject: String?
        let name: String?
    }
    let list: [Issue]?
}


private struct ArchiveStatData: Decodable {
    let stat: VideoStats?
}


private struct ReplyEmotePanelData: Decodable {
    struct Pkg: Decodable {
        struct Item: Decodable {
            let text: String?
            let url: String?
            let gifUrl: String?
            private enum CodingKeys: String, CodingKey { case text, url; case gifUrl = "gif_url" }
        }
        let emotes: [Item]?
    }
    let packages: [Pkg]?
}
