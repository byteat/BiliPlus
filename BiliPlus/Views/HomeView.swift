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
    /// 顶部胶囊选中态：立即响应点击，内容在 80ms 后替换，避免两者同时叠放
    @State private var selectedFeed: HomeFeed = HomeFeed(rawValue: SettingsStore.shared.homeDefaultTab) ?? .recommend
    /// 左右滑切换 feed 期间禁用 tab 按钮点击，避免滑动误触；同时避免选中胶囊跟手移动
    @State private var isSwipingFeed = false
    /// 切换方向：决定下方内容左右飞入方向
    @State private var swipeForward = true
    /// 单层切换动画状态：避免新旧内容在 ZStack 中同时出现造成残留
    @State private var contentOpacity: Double = 1
    @State private var contentOffset: CGFloat = 0
    @State private var switchTask: Task<Void, Never>?
    /// 自定义下拉刷新：图标显示在顶栏下方的下拉空白处，不与悬浮顶栏重叠
    @State private var pullDistance: CGFloat = 0
    @State private var isPullRefreshing = false
    /// 只有列表滚动到顶部时，向下拖动才触发下拉刷新（避免中途上滑回顶误触发）
    @State private var isScrolledAtTop = true
    /// 顶栏吸边玻璃渐显进度：静止在顶部时为 0（与页面同色），向下滚动后用高斯模糊让卡片从栏后穿过
    @State private var scrollOffset: CGFloat = 0
    private var topBarGlassOpacity: Double {
        min(max(Double(scrollOffset - 10) / 30, 0), 1)
    }
    /// 本次下拉手势是否从顶部开始（中途滑到顶部的手势不算）
    @State private var pullEligible = false
    @State private var pullRejected = false
    /// 推荐与热门各自独立的数据与分页，切换标签不会复用同一批视频
    @State private var recommendVideos: [Video] = []
    @State private var popularVideos: [Video] = []
    @State private var liveRooms: [LiveRoomItem] = []
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var isLoadingLive = false
    @State private var livePage = 1
    @State private var liveHasMore = false
    @State private var liveError = ""
    @State private var isLoadingMoreLive = false
    @State private var loadedFeeds: Set<HomeFeed> = []
    @State private var recommendPage = 1
    @State private var hasMoreRecommend = true
    /// 热门主列表：`/x/web-interface/popular` 的 pn 页码（对齐 PiliPlus HotController）
    @State private var popularPage = 1
    @State private var hasMorePopular = true
    /// 从热门页入口进入「分区」分段时指定的默认子页（排行榜 / 每周必看 / 入站必刷）
    @State private var rankingInitialMode: RankingFeedView.Mode?
    /// 推荐接口失败时的错误文案（不为空时首页显示错误与重试，不用热门冒充）
    @State private var recommendError = ""
    @State private var popularError = ""
    /// 已关注 UP 主 mid 集合（仅登录且开启「已关注 UP 豁免」时加载）
    @State private var followedMids: Set<Int> = []
    /// followedMids 对应的账号 mid：账号变化时清空重新拉取
    @State private var followedMidsAccountMid = 0
    /// 保留刷新时：前 lastRefreshBoundary 条是本次新内容，其后是上次的内容
    @State private var lastRefreshBoundary = 0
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

    private var videos: [Video] {
        if DemoData.isScreenshotDemoMode { return DemoData.screenshotVideos }
        return feed == .popular ? popularVideos : recommendVideos
    }

    private var currentError: String {
        feed == .popular ? popularError : recommendError
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12, pinnedViews: []) {
                feedContent
                    .opacity(contentOpacity)
                    .offset(x: contentOffset)
            }
            .padding(.horizontal, 12)
            // 顶栏悬浮在滚动内容之上：首行从顶栏下方开始；下拉时同步让出空白区显示刷新图标
            .padding(.top, 64 + (isPullRefreshing ? 30 : pullDistance * 0.5))
            // 悬浮 Dock 高约 68pt + Home 指示条：给列表留出滚动余量，最后一行能滚到 Dock 上方
            .padding(.bottom, 104)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { _, offset in
            isScrolledAtTop = offset <= 2
            scrollOffset = offset
        }
        // 左右滑切换顶部 feed（替代底部 Dock 的滑动分页）：
        // 仅当水平位移明显大于垂直位移时触发，避免与纵向滚动冲突。
        .highPriorityGesture(
            DragGesture(minimumDistance: 60)
                .onChanged { value in
                    // 只有明确的横向滑动才标记为滑动中，纵向滚动不干扰
                    if abs(value.translation.width) > abs(value.translation.height) * 1.5 {
                        isSwipingFeed = true
                    }
                }
                .onEnded { value in
                    defer { isSwipingFeed = false }
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                    let feeds = visibleFeeds
                    guard let current = feeds.firstIndex(of: feed) else { return }
                    let target: Int
                    if value.translation.width < -40 {
                        target = min(current + 1, feeds.count - 1)   // 左滑 → 下一个 tab
                    } else {
                        target = max(current - 1, 0)                 // 右滑 → 上一个 tab
                    }
                    if target != current {
                        swipeForward = target > current
                        if feeds[target] == .ranking { rankingInitialMode = nil }
                        switchFeed(to: feeds[target], forward: swipeForward)
                    }
                }
        )
        // 纵向向下拉：在顶栏下方的下拉空白处显示刷新图标，松手触发刷新
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onChanged { value in
                    guard value.translation.height > 0,
                          value.translation.height > abs(value.translation.width) * 1.5 else { return }
                    if !pullEligible, !pullRejected {
                        if isScrolledAtTop { pullEligible = true } else { pullRejected = true }
                    }
                    guard pullEligible else { return }
                    pullDistance = min(value.translation.height * 0.5, 72)
                }
                .onEnded { value in
                    let shouldRefresh = pullEligible
                        && value.translation.height > 0
                        && value.translation.height > abs(value.translation.width) * 1.5
                        && (pullDistance >= 44 || value.translation.height >= 100)
                    pullDistance = 0
                    pullEligible = false
                    pullRejected = false
                    guard shouldRefresh, !isPullRefreshing else { return }
                    isPullRefreshing = true
                    Task {
                        await refreshCurrent()
                        isPullRefreshing = false
                    }
                }
        )
        // 验证参数：启动即滚到底部，用于截图检查卡片是否从悬浮顶栏背后穿过
        .defaultScrollAnchor(ProcessInfo.processInfo.arguments.contains("--screenshot-home-scrolled") ? .bottom : nil)
        .overlay(alignment: .top) {
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 14)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
                // 刷新图标位于顶栏下方的下拉空白处（与顶栏分离，不重叠）
                if isPullRefreshing || pullDistance > 8 {
                    HStack(spacing: 6) {
                        if isPullRefreshing {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.down")
                                .font(.caption.weight(.semibold))
                                .rotationEffect(.degrees(pullDistance >= 44 ? 180 : 0))
                        }
                        Text(isPullRefreshing ? "正在刷新…" : (pullDistance >= 44 ? "松开刷新" : "下拉刷新"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(height: isPullRefreshing ? 30 : min(pullDistance * 0.5, 30))
                    .clipped()
                    .animation(reduceMotion ? nil : MotionToken.fade, value: isPullRefreshing)
                }
            }
            .background {
                // 滚动时顶栏吸边高斯模糊：静止顶部无底色材质条，向下滚动渐显、向内容侧渐隐
                GlassBarBackground(edge: .top, fadeRatio: 0.30)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
                    .opacity(topBarGlassOpacity)
            }
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--screenshot-ranking") { feed = .ranking; selectedFeed = .ranking }
            if ProcessInfo.processInfo.arguments.contains("--screenshot-home-live") { feed = .live; selectedFeed = .live }
            if ProcessInfo.processInfo.arguments.contains("--screenshot-home-bangumi") { feed = .bangumi; selectedFeed = .bangumi }
            if ProcessInfo.processInfo.arguments.contains("--screenshot-home-movie") { feed = .movie; selectedFeed = .movie }
        }
        .task(id: feed) {
            if loadedFeeds.contains(feed) && !SettingsStore.shared.refreshOnLaunch { return }
            await load()
            loadedFeeds.insert(feed)
        }
        .onChange(of: SettingsStore.shared.recommendSource) { _, newValue in
            Task { await reloadForRecommendSource(newValue) }
        }
        .sensoryFeedback(.selection, trigger: selectedFeed) { _, _ in
            SettingsStore.shared.vibrationFeedback
        }
    }

    // MARK: - 顶栏（固定；搜索按钮与 tabs 胶囊同高）

    private var header: some View {
        // 注意：tabs 内部是横向 ScrollView，不要放进 GlassEffectContainer——实测会让启动动画停在半途。
        // 两枚玻璃各自独立渲染（与 v1.8 一致，启动与滚动均正常）。
        HStack(spacing: 8) {
            tabs
            NavigationLink(value: Route.search) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 40, height: 40)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
            .appGlass(.circle, chrome: true)
            .hitArea44()
            .accessibilityLabel("搜索")
            .accessibilityIdentifier("top-search-button")
        }
        // 不再额外加垂直 padding，避免整行中心被推低到 92pt；与动态页搜索/发布、稍后再看工具按钮中心 89pt 对齐
    }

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
            .background {
                GlassCardSurface(shape: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                // 与原生玻璃按钮组一致：各标签是独立系统玻璃按钮，按下/长按由系统放大并液化融合
                GlassEffectContainer(spacing: 2) {
                    HStack(spacing: 2) {
                        ForEach(visibleFeeds) { item in
                            tabButton(item, fixedWidth: true)
                        }
                    }
                }
            }
            .scrollClipDisabled()
            // 与动态页/稍后再看/我的顶部控件同一垂直中心：安全区顶部 62 + 4 间距 + 46/2 = 89pt
            .frame(height: 46, alignment: .leading)
        }
    }

    private func tabButton(_ item: HomeFeed, fixedWidth: Bool) -> some View {
        GlassTabButton(selected: selectedFeed == item, action: {
            guard !isSwipingFeed else { return }
            let from = visibleFeeds.firstIndex(of: feed) ?? 0
            let to = visibleFeeds.firstIndex(of: item) ?? 0
            // 直接点「分区」胶囊或侧滑进入分区时回到默认排行榜；只有热门页入口才指定子页
            if item == .ranking { rankingInitialMode = nil }
            switchFeed(to: item, forward: to > from)
        }) {
            Text(item.title)
                .font(.footnote.weight(.medium))
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: fixedWidth, vertical: !fixedWidth)
                .frame(maxWidth: fixedWidth ? nil : .infinity)
                .padding(.horizontal, fixedWidth ? 0 : 6)
                .padding(.vertical, 2)
                .contentShape(Capsule())
        }
        .accessibilityAddTraits(selectedFeed == item ? .isSelected : [])
    }

    /// 旧内容先快速退出，再替换内容并从对侧飞入；全程只有一层内容，不会残留
    private func switchFeed(to target: HomeFeed, forward: Bool) {
        switchTask?.cancel()
        guard target != feed || target != selectedFeed else { return }
        swipeForward = forward
        if selectedFeed != target {
            withAnimation(reduceMotion ? nil : MotionToken.lens) {
                selectedFeed = target
            }
        }
        if reduceMotion {
            feed = target
            contentOpacity = 1
            contentOffset = 0
            return
        }
        withAnimation(.easeOut(duration: 0.08)) {
            contentOpacity = 0
            contentOffset = forward ? -24 : 24
        }
        switchTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            guard !Task.isCancelled else { return }
            feed = target
            contentOpacity = 0
            contentOffset = forward ? 36 : -36
            withAnimation(MotionToken.ui) {
                contentOpacity = 1
                contentOffset = 0
            }
        }
    }

    // MARK: - 分段内容

    @ViewBuilder
    private var feedContent: some View {
        switch feed {
        case .recommend, .popular:
            if isLoading && videos.isEmpty {
                loadingView
            } else if videos.isEmpty, !currentError.isEmpty {
                VStack(spacing: 12) {
                    EmptyStateView(
                        symbol: "wifi.exclamationmark",
                        title: feed == .popular ? "热门加载失败" : "推荐加载失败",
                        message: currentError
                    )
                    Button("重试") { Task { await load() } }
                        .buttonStyle(.glassProminent)
                        .accessibilityIdentifier("recommend-retry")
                }
            } else if videos.isEmpty {
                EmptyStateView(
                    symbol: "play.rectangle",
                    title: "暂无视频",
                    message: "下拉刷新或稍后再试"
                )
            } else {
                if feed == .popular { popularEntrances }
                videoGrid(videos)
                if isLoadingMore {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text("正在加载更多…").font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            }
        case .ranking:
            RankingFeedView(initialMode: rankingInitialMode)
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

    /// 热门页顶部入口（对齐 PiliPlus HotPage）：排行榜 / 每周必看 / 入站必刷为独立入口，
    /// 点击切到「分区」分段并直接打开对应子页；热门主列表仍只展示 `/x/web-interface/popular`。
    private var popularEntrances: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                popularEntrance("排行榜", symbol: "chart.bar.fill", mode: .ranking)
                popularEntrance("每周必看", symbol: "calendar.badge.clock", mode: .weekly)
                popularEntrance("入站必刷", symbol: "rosette", mode: .precious)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 2)
        }
    }

    private func popularEntrance(_ title: String, symbol: String, mode: RankingFeedView.Mode) -> some View {
        Button {
            rankingInitialMode = mode
            switchFeed(to: .ranking, forward: true)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                Text(title)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 3)
        }
        // 原生玻璃按钮：常态通透玻璃胶囊，按下有系统原生玻璃交互反馈；
        // 根视图 tint 为强调色，需给中性玻璃按钮 .tint(.primary) 才能保持黑字/白字中性标签（图标仍用强调色）
        .buttonStyle(.glass)
        .controlSize(.small)
        .tint(.primary)
        .accessibilityLabel(title)
        .accessibilityIdentifier("popular-entrance-\(mode.rawValue)")
    }

    @ViewBuilder
    private func videoGrid(_ items: [Video]) -> some View {
        if feed == .recommend, lastRefreshBoundary > 0, lastRefreshBoundary < items.count {
            let fresh = Array(items.prefix(lastRefreshBoundary))
            let old = Array(items.dropFirst(lastRefreshBoundary))
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: gridColumns, spacing: 16) {
                    ForEach(fresh) { video in
                        card(video, in: fresh)
                    }
                }
                refreshBoundaryTip
                LazyVGrid(columns: gridColumns, spacing: 16) {
                    ForEach(old) { video in
                        card(video, in: old)
                    }
                }
            }
        } else {
            LazyVGrid(columns: gridColumns, spacing: 16) {
                ForEach(items) { video in
                    card(video, in: items)
                }
            }
        }
    }

    private func card(_ video: Video, in items: [Video]) -> some View {
        VideoCard(video: video)
            .onAppear {
                guard video.id == items.last?.id else { return }
                Task { await loadMore() }
            }
    }

    private var refreshBoundaryTip: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Color(uiColor: .separator)).frame(height: 1)
            Label("上次看到这里", systemImage: "bookmark.fill")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .glassBadge(.capsule)
                .fixedSize()
            Rectangle().fill(Color(uiColor: .separator)).frame(height: 1)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("recommend-refresh-boundary")
        .accessibilityLabel("上次看到这里，以下是上次的内容")
    }

    // MARK: - 直播列表（与首页视频同款双列沉浸式卡片）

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
                Button("重试") { Task { await load() } }
                    .buttonStyle(.glassProminent)
            }
        } else if liveRooms.isEmpty {
            EmptyStateView(
                symbol: "dot.radiowaves.left.and.right",
                title: "暂无直播",
                message: "下拉刷新或稍后再试"
            )
        } else {
            LazyVGrid(columns: gridColumns, spacing: 16) {
                ForEach(liveRooms) { room in
                    NavigationLink(value: Route.live(room)) {
                        liveCard(room)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .onAppear {
                        guard room.id == liveRooms.last?.id else { return }
                        Task { await loadMoreLive() }
                    }
                }
            }
            if isLoadingMoreLive {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("正在加载更多直播…").font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
    }

    private func liveCard(_ room: LiveRoomItem) -> some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear
                .aspectRatio(1.26, contentMode: .fit)
                .overlay(
                    CoverImage(url: room.coverURL, cornerRadius: 14, expand: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                )
                .clipped()
            LinearGradient(
                colors: [Color.black.opacity(0.0), Color.black.opacity(0.38), Color.black.opacity(0.9)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 4) {
                Text(room.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                HStack(spacing: 5) {
                    Text(room.uname)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    if !room.watchedText.isEmpty {
                        Text("· \(room.watchedText)")
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.88))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack {
                HStack {
                    HStack(spacing: 3) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 8, weight: .bold))
                        Text("直播中").font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(SettingsStore.shared.accent.fillColor, in: Capsule())
                    Spacer()
                    if !room.areaName.isEmpty {
                        Text(room.areaName)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.45), in: Capsule())
                    }
                }
                Spacer()
            }
            .padding(8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 数据

    private func filteredRecommendations(_ list: [Video]) -> [Video] {
        RecommendFilter.apply(list, exemptMids: followedMids)
    }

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
    private func refreshCurrent() async {
        if feed == .popular {
            await loadPopular(reset: true)
        } else {
            await load(advance: true)
        }
    }

    @MainActor
    private func load(advance: Bool = false) async {
        if DemoData.isScreenshotDemoMode {
            isLoading = false
            isLoadingMore = false
            return
        }
        isLoading = true
        defer { isLoading = false }
        switch feed {
        case .recommend:
            await refreshFollowedMidsIfNeeded()
            if advance { recommendPage += 1 } else if recommendVideos.isEmpty { recommendPage = 1 }
            let page = recommendPage
            let outcome = await BiliService.shared.recommendedOutcome(page: page)
            recommendError = outcome.failed ? (outcome.message ?? "推荐接口请求失败") : ""
            if outcome.failed {
                NSLog("%@", "[Recommend] load failed source=\(outcome.source) message=\(outcome.message ?? "")")
                return
            }
            let newVideos = filteredRecommendations(outcome.videos)
            let existing = Set(recommendVideos.map(\.id))
            let fresh = newVideos.filter { !existing.contains($0.id) }
            if advance, SettingsStore.shared.recommendKeepRefresh, !recommendVideos.isEmpty {
                if !fresh.isEmpty {
                    recommendVideos = fresh + recommendVideos
                    lastRefreshBoundary = fresh.count
                }
                NSLog("%@", "[Recommend] refresh source=\(outcome.source) keepLast=true fresh=\(fresh.count) total=\(recommendVideos.count) boundary=\(lastRefreshBoundary)")
            } else {
                recommendVideos = fresh.isEmpty ? newVideos : fresh
                lastRefreshBoundary = 0
                NSLog("%@", "[Recommend] refresh source=\(outcome.source) keepLast=false fresh=\(fresh.count) replaced=\(recommendVideos.count)")
            }
            if newVideos.isEmpty { hasMoreRecommend = false }
        case .popular:
            await loadPopular(reset: true)
        case .live:
            isLoadingLive = true
            liveError = ""
            livePage = 1
            let outcome = await BiliService.shared.liveRecommendationsOutcome(page: 1)
            liveRooms = outcome.rooms
            liveHasMore = !outcome.rooms.isEmpty && !outcome.failed
            if outcome.failed { liveError = "网络异常或接口风控，请稍后重试" }
            isLoadingLive = false
        case .ranking, .bangumi, .movie:
            break
        }
    }

    /// 热门主列表：`/x/web-interface/popular` 按 pn/ps 翻页（对齐 PiliPlus HotController）。
    /// reset 重新拉第 1 页；否则追加下一页。失败时明确报错，不用推荐流或演示数据冒充。
    @MainActor
    private func loadPopular(reset: Bool) async {
        if reset {
            popularError = ""
            let outcome = await BiliService.shared.popularOutcome(page: 1)
            guard !outcome.failed else {
                popularError = outcome.message ?? "热门接口请求失败"
                NSLog("%@", "[Popular] load failed page=1 message=\(outcome.message ?? "")")
                return
            }
            popularVideos = outcome.videos
            popularPage = 1
            hasMorePopular = !outcome.videos.isEmpty
            NSLog("%@", "[Popular] load page=1 added=\(outcome.videos.count) total=\(popularVideos.count)")
            return
        }
        guard hasMorePopular, !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        let next = popularPage + 1
        let outcome = await BiliService.shared.popularOutcome(page: next)
        if outcome.failed {
            NSLog("%@", "[Popular] loadMore failed page=\(next) message=\(outcome.message ?? "")")
            return
        }
        let existing = Set(popularVideos.map(\.id))
        let fresh = outcome.videos.filter { !existing.contains($0.id) }
        if fresh.isEmpty {
            hasMorePopular = false
        } else {
            popularVideos.append(contentsOf: fresh)
            popularPage = next
            NSLog("%@", "[Popular] loadMore page=\(next) added=\(fresh.count) total=\(popularVideos.count)")
        }
    }

    /// 瀑布流触底自动加载：推荐翻页；热门按 pn 追加下一页。
    @MainActor
    private func loadMore() async {
        guard !isLoading, !isLoadingMore else { return }
        switch feed {
        case .recommend:
            guard hasMoreRecommend else { return }
            isLoadingMore = true
            defer { isLoadingMore = false }
            let next = recommendPage + 1
            let outcome = await BiliService.shared.recommendedOutcome(page: next)
            guard !outcome.failed else {
                NSLog("%@", "[Recommend] loadMore failed page=\(next) message=\(outcome.message ?? "")")
                return
            }
            let newVideos = filteredRecommendations(outcome.videos)
            let existing = Set(recommendVideos.map(\.id))
            let fresh = newVideos.filter { !existing.contains($0.id) }
            if fresh.isEmpty {
                hasMoreRecommend = false
            } else {
                recommendVideos.append(contentsOf: fresh)
                recommendPage = next
                NSLog("%@", "[Recommend] loadMore page=\(next) added=\(fresh.count) total=\(recommendVideos.count)")
            }
        case .popular:
            await loadPopular(reset: false)
        default:
            break
        }
    }

    @MainActor
    private func reloadForRecommendSource(_ source: String) async {
        NSLog("%@", "[Recommend] source changed to=\(source) feed=\(feed.rawValue)")
        recommendPage = 1
        hasMoreRecommend = true
        lastRefreshBoundary = 0
        recommendError = ""
        recommendVideos = []
        loadedFeeds.remove(.recommend)
        if feed == .recommend {
            await load()
            loadedFeeds.insert(.recommend)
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
