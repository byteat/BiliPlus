import SwiftUI
import UIKit

/// 首页顶部信息流分段（对齐 PiliPlus 顺序：直播 / 推荐 / 热门 / 分区 / 番剧 / 影视）
enum HomeFeed: String, CaseIterable, Identifiable {
    case live = "直播"
    case recommend = "推荐"
    case popular = "热门"
    case ranking = "分区"
    case bangumi = "番剧"
    case movie = "影视"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .live: return L10n.t("直播", "Live", traditional: "直播")
        case .recommend: return L10n.t("推荐", "For You", traditional: "推薦")
        case .popular: return L10n.t("热门", "Popular", traditional: "熱門")
        case .ranking: return L10n.t("分区", "Categories", traditional: "分區")
        case .bangumi: return L10n.t("番剧", "Anime", traditional: "番劇")
        case .movie: return L10n.t("影视", "Anime & Movies", traditional: "影視")
        }
    }
}

struct HomeView: View {
    @State private var feed: HomeFeed = HomeFeed(rawValue: SettingsStore.shared.homeDefaultTab) ?? .recommend
    @State private var videos: [Video] = []
    @State private var liveRooms: [LiveRoomItem] = []
    @State private var isLoading = false
    @State private var isLoadingLive = false
    @State private var livePage = 1
    @State private var liveHasMore = false
    @State private var liveError = ""
    @State private var isLoadingMoreLive = false
    @State private var loadedFeeds: Set<HomeFeed> = []
    @State private var recommendPage = 1
    /// 已关注 UP 主 mid 集合（仅登录且开启「已关注 UP 豁免」时加载）
    @State private var followedMids: Set<Int> = []
    /// followedMids 对应的账号 mid：账号变化时清空重新拉取
    @State private var followedMidsAccountMid = 0
    /// 保留刷新时：前 lastRefreshBoundary 条是本次新内容，其后是上次的内容
    @State private var lastRefreshBoundary = 0
    @Namespace private var tabNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var visibleFeeds: [HomeFeed] {
        let order = SettingsStore.shared.homeFeedOrder
            .split(separator: ",")
            .compactMap { raw -> HomeFeed? in
                let value = String(raw)
                    .trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "排行", with: "分区")
                return HomeFeed(rawValue: value)
            }
        let disabled = Set(
            SettingsStore.shared.homeFeedDisabled
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "排行", with: "分区") }
        )
        let base = order.isEmpty ? HomeFeed.allCases : order
        let isVisible: (HomeFeed) -> Bool = { feed in
            if disabled.contains(feed.rawValue) { return false }
            if feed == .live && !SettingsStore.shared.showLiveOnHome { return false }
            return true
        }
        let ordered = base.filter(isVisible)
        let missing = HomeFeed.allCases.filter { !base.contains($0) && isVisible($0) }
        return ordered + missing
    }

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double:
            return [GridItem(.adaptive(minimum: 165), spacing: 10)]
        case .single, .compactSingle:
            return [GridItem(.flexible())]
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12, pinnedViews: []) {
                header
                feedContent
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(WallpaperBackground())
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--screenshot-ranking") {
                feed = .ranking
            }
            if ProcessInfo.processInfo.arguments.contains("--screenshot-home-live") {
                feed = .live
            }
            if ProcessInfo.processInfo.arguments.contains("--screenshot-home-bangumi") {
                feed = .bangumi
            }
            if ProcessInfo.processInfo.arguments.contains("--screenshot-home-movie") {
                feed = .movie
            }
        }
        .task(id: feed) {
            if loadedFeeds.contains(feed) && !SettingsStore.shared.refreshOnLaunch {
                return
            }
            await load()
            loadedFeeds.insert(feed)
        }
        .refreshable {
            await load(advance: true)
        }
        .sensoryFeedback(.selection, trigger: feed) { _, _ in
            SettingsStore.shared.vibrationFeedback
        }
    }

    // MARK: - 顶栏（PiliPlus 布局：搜索框 + 头像 + 下划线标签）

    /// 顶栏最右搜索按钮（阶段 6：直径与 tabs 胶囊同高 40pt）
    private var header: some View {
        HStack(spacing: 8) {
            tabs
            NavigationLink(value: Route.search) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 40, height: 40)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .frame(width: 40, height: 40)
            .appGlass(.circle)
            .accessibilityLabel("搜索")
            .accessibilityIdentifier("top-search-button")
        }
        .padding(.vertical, 2)
    }

    /// 普通字号：单行横向滚动分段；辅助功能大字号：两列流式换行，六个标签全部可达、不截断。
    @ViewBuilder
    private var tabs: some View {
        if dynamicTypeSize.isAccessibilitySize {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 118), spacing: 6)],
                spacing: 6
            ) {
                ForEach(visibleFeeds) { item in
                    tabButton(item, fixedWidth: false)
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground).opacity(0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color(uiColor: .separator), lineWidth: 0.5)
            )
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(visibleFeeds) { item in
                        tabButton(item, fixedWidth: true)
                    }
                }
                .padding(3)
                .frame(height: 40)
                .appGlass(.capsule)
            }
            .scrollClipDisabled()
            .frame(height: 40, alignment: .leading)
        }
    }

    private func tabButton(_ item: HomeFeed, fixedWidth: Bool) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : MotionToken.selection) {
                feed = item
            }
        } label: {
            Text(item.title)
                .font(.footnote.weight(feed == item ? .semibold : .regular))
                .foregroundStyle(feed == item ? .white : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: fixedWidth, vertical: false)
                .padding(.horizontal, fixedWidth ? 8 : 10)
                .frame(maxWidth: fixedWidth ? nil : .infinity)
                // 视觉高度 34pt（缩小），命中区仍 ≥44pt
                .frame(height: 34)
                .background {
                    if feed == item {
                        Group {
                            if reduceMotion {
                                Capsule().fill(SettingsStore.shared.accent.fillColor)
                            } else {
                                Capsule()
                                    .fill(SettingsStore.shared.accent.fillColor)
                                    .matchedGeometryEffect(id: "homeTab", in: tabNamespace)
                            }
                        }
                    }
                }
                .contentShape(Capsule())
                .frame(height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(feed == item ? .isSelected : [])
    }

    // MARK: - 分段内容

    @ViewBuilder
    private var feedContent: some View {
        switch feed {
        case .recommend, .popular:
            if isLoading && videos.isEmpty {
                loadingView
            } else if videos.isEmpty {
                EmptyStateView(
                    symbol: "play.rectangle",
                    title: "暂无视频",
                    message: "下拉刷新或稍后再试"
                )
            } else {
                videoGrid(videos)
            }
        case .ranking:
            RankingFeedView()
        case .live:
            liveList
        case .bangumi:
            MovieFeedView(fixedCategoryID: 1)
        case .movie:
            MovieFeedView()
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(SettingsStore.shared.accent.color)
            Text("正在加载…")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }

    @ViewBuilder
    private func videoGrid(_ items: [Video]) -> some View {
        if feed == .recommend, lastRefreshBoundary > 0, lastRefreshBoundary < items.count {
            let fresh = Array(items.prefix(lastRefreshBoundary))
            let old = Array(items.dropFirst(lastRefreshBoundary))
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: gridColumns, spacing: 16) {
                    ForEach(fresh) { video in VideoCard(video: video) }
                }
                refreshBoundaryTip
                LazyVGrid(columns: gridColumns, spacing: 16) {
                    ForEach(old) { video in VideoCard(video: video) }
                }
            }
        } else {
            LazyVGrid(columns: gridColumns, spacing: 16) {
                ForEach(items) { video in
                    VideoCard(video: video)
                }
            }
        }
    }

    /// 「保留首页推荐刷新」开启时，在本次新内容与上次内容之间显示分隔提示
    private var refreshBoundaryTip: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Color(uiColor: .separator)).frame(height: 1)
            Label("上次看到这里", systemImage: "bookmark.fill")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .fixedSize()
            Rectangle().fill(Color(uiColor: .separator)).frame(height: 1)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("recommend-refresh-boundary")
        .accessibilityLabel("上次看到这里，以下是上次的内容")
    }

    @ViewBuilder
    private var liveList: some View {
        if isLoadingLive && liveRooms.isEmpty {
            loadingView
        } else if liveRooms.isEmpty, !liveError.isEmpty {
            VStack(spacing: 12) {
                EmptyStateView(
                    symbol: "wifi.exclamationmark",
                    title: "直播加载失败",
                    message: liveError
                )
                Button("重试") {
                    Task { await load() }
                }
                .buttonStyle(.bordered)
            }
        } else if liveRooms.isEmpty {
            EmptyStateView(
                symbol: "dot.radiowaves.left.and.right",
                title: "暂无直播",
                message: "下拉刷新或稍后再试"
            )
        } else {
            LazyVStack(spacing: 10) {
                ForEach(liveRooms) { room in
                    NavigationLink(value: Route.live(room)) {
                        liveRow(room)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                if liveHasMore {
                    Button {
                        Task { await loadMoreLive() }
                    } label: {
                        HStack(spacing: 6) {
                            if isLoadingMoreLive { ProgressView().controlSize(.small) }
                            Text(isLoadingMoreLive ? "加载中…" : "加载更多")
                                .font(.caption.weight(.medium))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                    .disabled(isLoadingMoreLive)
                }
            }
        }
    }

    private func liveRow(_ room: LiveRoomItem) -> some View {
        HStack(spacing: 12) {
            CoverImage(url: room.coverURL, cornerRadius: 10)
                .frame(width: 118, height: 76)
                .overlay(alignment: .bottomLeading) {
                    HStack(spacing: 3) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 8, weight: .bold))
                        Text("直播中").font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(SettingsStore.shared.accent.fillColor, in: Capsule())
                    .padding(5)
                }

            VStack(alignment: .leading, spacing: 5) {
                Text(room.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text("\(room.areaName) · \(room.uname)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if !room.watchedText.isEmpty {
                    Label(room.watchedText, systemImage: "eye")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .appSurfaceBorder(cornerRadius: 14)
    }

    // MARK: - 数据

    /// 推荐流过滤（参考上游 recommend_settings）：
    /// - 标题关键词屏蔽、分区关键词屏蔽（按接口返回的 tname）、视频时长、播放量下限；
    /// - 「已关注 UP 豁免」开启且已登录：关注列表里的 UP 主视频跳过以上全部过滤。
    private func filteredRecommendations(_ list: [Video]) -> [Video] {
        let keywords = SettingsStore.shared.recommendTitleKeywords
            .split(whereSeparator: { $0 == "," || $0 == "，" || $0 == " " || $0 == "\n" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let partitionKeywords = SettingsStore.shared.recommendPartitionKeywords
            .split(whereSeparator: { $0 == "," || $0 == "，" || $0 == " " || $0 == "\n" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let minDuration = SettingsStore.shared.recommendMinDurationSec
        let maxDuration = SettingsStore.shared.recommendMaxDurationSec
        let minViews = SettingsStore.shared.recommendMinViews
        let exemptEnabled = SettingsStore.shared.recommendExemptFollowed
        let exemptMids = exemptEnabled ? followedMids : []
        guard !keywords.isEmpty || !partitionKeywords.isEmpty || minDuration > 0 || maxDuration > 0 || minViews > 0 else { return list }
        var droppedTitle = 0, droppedPartition = 0, droppedDuration = 0, droppedViews = 0, exempted = 0
        let filtered = list.filter { video in
            if exemptEnabled, exemptMids.contains(video.uploader.id) {
                exempted += 1
                return true
            }
            if keywords.contains(where: { video.title.localizedCaseInsensitiveContains($0) }) {
                droppedTitle += 1
                return false
            }
            if partitionKeywords.contains(where: { video.tname.localizedCaseInsensitiveContains($0) }) {
                droppedPartition += 1
                return false
            }
            if minDuration > 0, video.duration < minDuration {
                droppedDuration += 1
                return false
            }
            if maxDuration > 0, video.duration > maxDuration {
                droppedDuration += 1
                return false
            }
            if minViews > 0, video.stats.view < minViews {
                droppedViews += 1
                return false
            }
            return true
        }
        NSLog("%@", "[Recommend] filter in=\(list.count) kept=\(filtered.count) droppedTitle=\(droppedTitle) droppedPartition=\(droppedPartition) droppedDuration=\(droppedDuration) droppedViews=\(droppedViews) exemptEnabled=\(exemptEnabled) followedMids=\(exemptMids.count) exempted=\(exempted)")
        return filtered
    }

    /// 开启「已关注 UP 豁免」且已登录时，拉取关注列表（最多 4 页 / 200 个）用于豁免判断。
    /// 要点：
    /// - 已拉到且非空时直接复用，不在刷新/分页时重复拉取（开关关闭或账号变化才清空）；
    /// - 首次拉取放在 `Task.detached` 中执行：SwiftUI 下拉刷新会取消上一轮 `.task(id:)`，若直接在视图任务里请求，
    ///   URLSession 会抛 CancellationError 并让 `followedMids` 被写成空集合，导致刷新批次豁免失效；
    /// - 拉取结果为空/失败时保留已有集合，不覆盖为空。
    @MainActor
    private func refreshFollowedMidsIfNeeded() async {
        guard SettingsStore.shared.recommendExemptFollowed, AccountStore.shared.isSignedIn else {
            if !followedMids.isEmpty || followedMidsAccountMid != 0 {
                followedMids = []
                followedMidsAccountMid = 0
                NSLog("%@", "[Recommend] followings cleared (exempt disabled or signed out)")
            }
            return
        }
        let mid = AccountStore.shared.profile.mid
        guard mid > 0 else { return }
        if followedMidsAccountMid != mid {
            followedMids = []
            followedMidsAccountMid = mid
        }
        if !followedMids.isEmpty {
            NSLog("%@", "[Recommend] followings cached mid=\(mid) count=\(followedMids.count)")
            return
        }
        let task = Task.detached(priority: .utility) {
            await BiliService.shared.followingMids(mid: mid)
        }
        let fetched = await task.value
        guard SettingsStore.shared.recommendExemptFollowed, AccountStore.shared.isSignedIn,
              AccountStore.shared.profile.mid == mid else { return }
        if fetched.isEmpty {
            NSLog("%@", "[Recommend] followings fetch empty mid=\(mid) keeping existing=\(followedMids.count)")
        } else {
            followedMids = fetched
            followedMidsAccountMid = mid
            NSLog("%@", "[Recommend] followings ready mid=\(mid) count=\(followedMids.count)")
        }
    }

    @MainActor
    private func load(advance: Bool = false) async {
        isLoading = true
        defer { isLoading = false }
        switch feed {
        case .recommend:
            await refreshFollowedMidsIfNeeded()
            if advance { recommendPage += 1 }
            let page = recommendPage
            let rawVideos = await BiliService.shared.recommended(page: page)
            let newVideos = filteredRecommendations(rawVideos)
            // 与当前列表去重，保证刷新出现新内容
            let existing = Set(videos.map(\.id))
            let fresh = newVideos.filter { !existing.contains($0.id) }
            if advance, SettingsStore.shared.recommendKeepRefresh, !videos.isEmpty {
                // 保留首页推荐刷新：新内容插入顶部，原列表顺延到后面，并在交界处显示「上次看到这里」
                if !fresh.isEmpty {
                    videos = fresh + videos
                    lastRefreshBoundary = fresh.count
                }
                NSLog("%@", "[Recommend] refresh keepLast=true fresh=\(fresh.count) total=\(videos.count) boundary=\(lastRefreshBoundary)")
            } else {
                videos = fresh.isEmpty ? newVideos : fresh
                lastRefreshBoundary = 0
                NSLog("%@", "[Recommend] refresh keepLast=false fresh=\(fresh.count) replaced=\(videos.count)")
            }
        case .popular:
            if advance { recommendPage += 1 }
            videos = await BiliService.shared.popular(page: recommendPage)
        case .live:
            isLoadingLive = true
            liveError = ""
            livePage = 1
            let outcome = await BiliService.shared.liveRecommendationsOutcome(page: 1)
            liveRooms = outcome.rooms
            liveHasMore = !outcome.rooms.isEmpty && !outcome.failed
            if outcome.failed {
                liveError = "网络异常或接口风控，请稍后重试"
            }
            isLoadingLive = false
        case .ranking, .bangumi, .movie:
            break
        }
    }

    @MainActor
    private func loadMoreLive() async {
        guard !isLoadingMoreLive, liveHasMore else { return }
        isLoadingMoreLive = true
        defer { isLoadingMoreLive = false }
        let next = livePage + 1
        let outcome = await BiliService.shared.liveRecommendationsOutcome(page: next)
        if outcome.failed {
            liveError = "加载更多失败，请稍后重试"
            return
        }
        let existing = Set(liveRooms.map(\.id))
        let fresh = outcome.rooms.filter { !existing.contains($0.id) }
        liveRooms.append(contentsOf: fresh)
        livePage = next
        liveHasMore = !outcome.rooms.isEmpty && !fresh.isEmpty
    }
}
