import SwiftUI

/// 仅被顶栏读取的滚动偏移：与列表 body 隔离，滚动每帧只重绘顶栏，不重建整份动态卡片树。
@MainActor
@Observable
private final class DynamicScrollMetrics {
    var offset: CGFloat = 0
}

/// 过滤结果的非观察缓存：避免滚动之外的状态刷新反复遍历整份动态列表。
private final class DynamicFilterCache {
    var version = -1
    var tag = ""
    var antiGoods = false
    var keywords = ""
    var items: [DynamicItem] = []
}

/// 让 content() 在自身 body 内求值，从而把 @Observable 读取隔离到这个小视图。
private struct ScrollMetricsReader<Content: View>: View {
    let metrics: DynamicScrollMetrics
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
    }
}

struct FollowView: View {
    private struct PendingFollow {
        let mid: Int
        let author: String
        let willFollow: Bool
    }

    /// 固定顶栏高度：上内边距 4 + 标题/图标行 48 + 间距 10 + 分段胶囊行 48 + 下内边距 10
    private let headerHeight: CGFloat = 4 + 48 + 10 + 48 + 10

    /// 默认分段读取设置「动态页默认显示」（综合 / 视频 / 追番）
    private static var initialKind: DynamicItem.Kind {
        DynamicItem.Kind(rawValue: SettingsStore.shared.dynDefaultKind) ?? .comprehensive
    }

    @State private var kind: DynamicItem.Kind = FollowView.initialKind
    /// 顶部胶囊选中态：立即响应切换，内容在 80ms 后替换，避免新旧内容叠放残留
    @State private var selectedKind: DynamicItem.Kind = FollowView.initialKind
    /// 左右滑动切换动态分段期间禁用按钮点击，且选中胶囊不跟手移动
    @State private var isSwipingFeed = false
    /// 当前动态页是否在屏幕上（用于角标已看标记）
    @State private var isOnScreen = false
    /// 滑动方向：决定分段内容的左右飞入方向
    @State private var swipeForward = true
    @State private var contentOpacity: Double = 1
    @State private var contentOffset: CGFloat = 0
    @State private var switchTask: Task<Void, Never>?
    @State private var pullDistance: CGFloat = 0
    @State private var isPullRefreshing = false
    /// 只有列表滚动到顶部时，向下拖动才触发下拉刷新（避免中途上滑回顶误触发）
    /// 本次下拉手势是否从顶部开始（中途滑到顶部的手势不算）
    @State private var pullEligible = false
    @State private var pullRejected = false
    @State private var headerMetrics = DynamicScrollMetrics()
    @State private var filterCache = DynamicFilterCache()
    @State private var followOverrides: [Int: Bool] = [:]
    @State private var likedIDs: Set<String> = []
    @State private var followConfirmation: PendingFollow?
    @State private var followBusy = false
    @State private var notice = ""
    @State private var showNotice = false
    @State private var showPublish = false
    @State private var watchLaterAdded: Set<String> = []
    /// 账号里已有的稍后再看 bvid 集合（进入动态页时拉取，用于让已加入的视频按钮直接高亮）
    @State private var watchLaterBVIDs: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var store: DynamicFeedStore { DynamicFeedStore.shared }

    private var confirmBinding: Binding<Bool> {
        let pending = $followConfirmation
        return Binding(
            get: { pending.wrappedValue != nil },
            set: { presented in
                if !presented { pending.wrappedValue = nil }
            }
        )
    }

    /// 应用动态设置里的筛选、关键词过滤，再按标签过滤。
    private var filteredItems: [DynamicItem] {
        let tag = SettingsStore.shared.dynFilterTag
        let antiGoods = SettingsStore.shared.antiGoodsDyn
        let keywords = SettingsStore.shared.dynKeywordFilter
        let version = store.itemsVersion
        if filterCache.version == version,
           filterCache.tag == tag,
           filterCache.antiGoods == antiGoods,
           filterCache.keywords == keywords {
            return filterCache.items
        }
        var list = store.items
        if tag == "video" { list = list.filter { $0.video != nil } }
        if tag == "image" { list = list.filter { !$0.imageURLs.isEmpty } }
        if antiGoods {
            list = list.filter { !$0.text.contains("带货") && !$0.text.contains("广告") }
        }
        let keywordList = keywords
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !keywordList.isEmpty {
            list = list.filter { item in
                !keywordList.contains { item.text.localizedCaseInsensitiveContains($0) }
            }
        }
        filterCache.version = version
        filterCache.tag = tag
        filterCache.antiGoods = antiGoods
        filterCache.keywords = keywords
        filterCache.items = list
        return list
    }

    /// 「综合」显示全部动态，其余按类型筛选。
    private func items(for target: DynamicItem.Kind) -> [DynamicItem] {
        switch target {
        case .comprehensive: return filteredItems
        case .video: return filteredItems.filter { $0.video != nil }
        case .bangumi: return filteredItems.filter { $0.kind == .bangumi }
        }
    }

    private var visibleItems: [DynamicItem] { items(for: kind) }

    /// 收集一组动态里会显示的全部图片地址（头像、正文配图、视频封面、转发原动态），用于切换前预取
    private func mediaURLs(for list: [DynamicItem]) -> [String] {
        var urls: [String] = []
        for item in list {
            if !item.avatar.isEmpty { urls.append(item.avatar) }
            urls.append(contentsOf: item.imageURLs)
            if let cover = item.video?.coverURL, !cover.isEmpty { urls.append(cover) }
            if let liveCover = item.liveCoverURL, !liveCover.isEmpty { urls.append(liveCover) }
            if let articleCover = item.articleCoverURL, !articleCover.isEmpty { urls.append(articleCover) }
            if let origin = item.origin {
                if !origin.avatar.isEmpty { urls.append(origin.avatar) }
                urls.append(contentsOf: origin.imageURLs)
                if let cover = origin.video?.coverURL, !cover.isEmpty { urls.append(cover) }
            }
        }
        return urls
    }

    /// 预取徽标与图片：列表更新后在后台执行；切换分段时等待它完成再整块替换内容
    private func prefetch(_ list: [DynamicItem]) async {
        async let badges: Void = AuthorBadgeStore.shared.prefetch(mids: list.map(\.authorMid))
        async let images: Void = RemoteImageLoader.shared.prefetch(mediaURLs(for: list))
        _ = await (badges, images)
    }

    var body: some View {
        Group {
            if !AccountStore.shared.isSignedIn && !ProcessInfo.processInfo.arguments.contains("--demo-dynamics") {
                signedOutView
            } else {
                feed
            }
        }
        .sheet(isPresented: $showPublish) {
            PublishDynamicView()
        }
        .confirmationDialog(
            followConfirmation?.willFollow == true ? "关注这个 UP 主？" : "取消关注这个 UP 主？",
            isPresented: confirmBinding,
            titleVisibility: .visible
        ) {
            if followConfirmation?.willFollow == true {
                Button("关注") { applyFollowDecision() }
            } else {
                Button("取消关注", role: .destructive) { applyFollowDecision() }
            }
            Button("再想想", role: .cancel) { followConfirmation = nil }
        } message: {
            Text(followConfirmation?.willFollow == true
                 ? "关注后可以在动态页看到 TA 的最新投稿。"
                 : "取消关注后将不再收到 TA 的动态更新。")
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
    }

    /// 未登录态：与「稍后再看」一致的玻璃顶栏 + 大标题 + 垂直居中的登录提示，不再使用系统导航栏
    private var signedOutView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Text("动态")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.primary)
                    .padding(.leading, 4)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                NavigationLink(value: Route.search) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
                .hitArea44()
                .appGlass(.circle, chrome: true)
                .accessibilityLabel("搜索")
                .accessibilityIdentifier("top-search-button")
            }
            Spacer(minLength: 0)
            SignInRequiredView(message: "登录后查看关注 UP 主的动态")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 104)
        .ignoresSafeArea(.container, edges: .bottom)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var feed: some View {
        ScrollView {
            feedList(for: kind)
                .opacity(contentOpacity)
                .offset(x: contentOffset)
            .padding(.horizontal, 12)
            // 顶栏固定悬浮：内容从顶栏下方开始，滚动时卡片从顶栏背后穿过
            .padding(.top, headerHeight + 6 + (isPullRefreshing ? 30 : pullDistance * 0.5))
            .padding(.bottom, 104)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { _, offset in
            headerMetrics.offset = offset
        }
        .toolbar(.hidden, for: .navigationBar)
        // 左右滑切换顶部综合/视频/追番，不切换底部 Dock；按钮在滑动期间不响应
        .highPriorityGesture(
            DragGesture(minimumDistance: 60)
                .onChanged { value in
                    if abs(value.translation.width) > abs(value.translation.height) * 1.5 {
                        isSwipingFeed = true
                    }
                }
                .onEnded { value in
                    defer { isSwipingFeed = false }
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.5,
                          abs(value.translation.width) > 40 else { return }
                    let kinds = DynamicItem.Kind.allCases
                    // 以「当前选中分段」为基准计算相邻目标：手动切到综合后，kind 可能尚在过渡，
                    // 用旧 kind 计算会从「视频」的左滑直接跳到「追番」。
                    guard let current = kinds.firstIndex(of: selectedKind) else { return }
                    let target: Int
                    if value.translation.width < 0 {
                        target = min(current + 1, kinds.count - 1)
                    } else {
                        target = max(current - 1, 0)
                    }
                    guard target != current else { return }
                    switchKind(to: kinds[target], forward: target > current)
                }
        )
        // 主动下拉刷新：图标位于顶栏下方的下拉空白处，不与悬浮顶栏重叠
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onChanged { value in
                    guard value.translation.height > 0,
                          value.translation.height > abs(value.translation.width) * 1.5 else { return }
                    if !pullEligible, !pullRejected {
                        if headerMetrics.offset <= 2 { pullEligible = true } else { pullRejected = true }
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
                        await store.refresh()
                        isPullRefreshing = false
                    }
                }
        )
        .overlay(alignment: .top) {
            VStack(spacing: 8) {
                ScrollMetricsReader(metrics: headerMetrics) {
                    fixedHeader
                }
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
                } else if AccountStore.shared.hasNewDynamics && store.loaded {
                    // 仅当用户停留在当前动态页期间后台轮询发现新动态才提示；
                    // 从 Dock 进入或切换综合/视频/追番会自动刷新并清除此提示（见 onAppear / switchKind / refresh）
                    Button {
                        Task { await store.refresh() }
                    } label: {
                        HStack(spacing: 6) {
                            Circle().fill(Color(uiColor: .systemRed)).frame(width: 6, height: 6)
                            Text("有新动态，点击刷新")
                                .font(.caption2.weight(.semibold))
                            Image(systemName: "arrow.clockwise")
                                .font(.caption2.weight(.semibold))
                        }
                        .foregroundStyle(SettingsStore.shared.accent.color)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .liquidGlassButton(.capsule, accent: SettingsStore.shared.accent.color)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("有新动态，点击刷新")
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : MotionToken.fade, value: AccountStore.shared.hasNewDynamics)
        }
        .sensoryFeedback(.selection, trigger: selectedKind) { _, _ in
            SettingsStore.shared.vibrationFeedback
        }
        .onAppear {
            isOnScreen = true
            guard store.loaded else { return }
            // 从 Dock 进入动态页：自动刷新为最新内容并清除「有新动态」提示（不再要求用户手动点刷新）
            AccountStore.shared.hasNewDynamics = false
            // 进入动态页即视为看过当前动态里的视频，Dock 动态角标清零；之后有新视频才会重新出现
            AccountStore.shared.markDynamicVideosSeen()
            Task { await store.refresh() }
        }
        .onDisappear { isOnScreen = false }
        .onChange(of: AccountStore.shared.unseenDynamicVideoCount) { _, count in
            // 正在浏览动态页时后台轮询发现新视频：已在眼前，直接标记已看，不让角标滞留
            if isOnScreen && count > 0 { AccountStore.shared.markDynamicVideosSeen() }
        }
        // 本次启动周期内只加载一次；重复点击 Dock 不重新请求
        .task(id: AccountStore.shared.profile.mid) {
            store.resetIfAccountChanged(mid: AccountStore.shared.profile.mid)
            await loadWatchLaterSeed()
            await store.loadIfNeeded()
            // 首次从 Dock 进入动态页：loadIfNeeded 已拉到最新内容，同样清掉「有新动态」提示并更新已读基线
            if isOnScreen, store.loaded {
                AccountStore.shared.hasNewDynamics = false
                if let topID = store.items.first?.id {
                    AccountStore.shared.markDynamicsSeen(topID: topID)
                }
            }
        }
        // 列表更新后后台预取徽标与图片，切换分段时可直接整块显示
        .task(id: store.items.count) {
            guard !store.items.isEmpty else { return }
            await prefetch(store.items)
        }
        // 追番分段没有动态内容（当前周期无更新）时，回退到已订阅番剧/影视的最近更新
        .task(id: kind) {
            guard kind == .bangumi, items(for: .bangumi).isEmpty, store.loaded else { return }
            await store.loadBangumiFallbackIfNeeded()
        }
    }

    @ViewBuilder
    private func feedList(for selectedKind: DynamicItem.Kind) -> some View {
        let list = selectedKind == .comprehensive ? filteredItems : visibleItems
        if store.isLoading && list.isEmpty {
            ProgressView("正在加载动态…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
                .frame(maxWidth: .infinity)
        } else if store.loadFailed && list.isEmpty {
            VStack(spacing: 12) {
                EmptyStateView(
                    symbol: "wifi.exclamationmark",
                    title: "动态加载失败",
                    message: "网络异常或接口风控，请稍后重试"
                )
                Button {
                    Task { await store.refresh() }
                } label: {
                    Label("重试", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.glassProminent)
                .tint(SettingsStore.shared.accent.fillColor)
            }
            .frame(maxWidth: .infinity)
        } else if list.isEmpty {
            if selectedKind == .bangumi {
                bangumiFallbackList
            } else {
                EmptyStateView(
                    symbol: "flower",
                    title: "这里还没有动态",
                    message: "关注喜欢的 UP 主后，最新动态会出现在这里"
                )
                .frame(maxWidth: .infinity)
            }
        } else {
            LazyVStack(alignment: .leading, spacing: 14) {
                let tailIDs = Set(list.suffix(3).map(\.id))
                ForEach(list, id: \.id) { item in
                    dynamicCard(item)
                        // 距底部还剩 3 条时预取下一页，滑到接近底部时无感续载
                        // 只对末尾 3 条挂预取任务，避免每张卡都创建并反复重启任务
                        .task(id: tailIDs.contains(item.id) ? "\(item.id)-\(store.itemsVersion)" : "none") {
                            if tailIDs.contains(item.id) {
                                await store.loadMore()
                            }
                        }
                    }
                if store.isLoadingMore {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text("正在加载更多…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    // MARK: - 追番兜底列表（当前周期没有追番动态时展示已订阅的最近更新）

    @ViewBuilder
    private var bangumiFallbackList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                Text("当前没有新的追番动态，以下是已订阅番剧 / 影视的最近更新")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
            .padding(.top, 4)

            if store.isLoadingBangumiFallback && store.bangumiFallback.isEmpty {
                ProgressView("正在加载已订阅的最近更新…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else if store.bangumiFallback.isEmpty {
                EmptyStateView(
                    symbol: "tv",
                    title: "暂无追番更新",
                    message: "已订阅的番剧或影视最近没有新更新"
                )
                .frame(maxWidth: .infinity)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(store.bangumiFallback) { update in
                        NavigationLink(value: Route.bangumi(BangumiItem(
                            id: update.id,
                            title: update.title,
                            coverURL: update.coverURL,
                            indexShow: update.indexShow,
                            badge: update.seasonTypeName
                        ))) {
                            HStack(spacing: 12) {
                                CoverImage(url: update.coverURL, cornerRadius: 10)
                                    .frame(width: 118, height: 70)
                                    .clipped()
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(update.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                            .lineLimit(nil)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Text(update.seasonTypeName)
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(SettingsStore.shared.accent.color)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .glassBadge(.capsule)
                                    }
                                    Text(update.updateLine)
                                        .font(.caption)
                                        .foregroundStyle(.primary)
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(nil)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(update.relativeTimeText)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background {
                                ListGlassCardSurface(shape: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(Color(uiColor: .separator).opacity(0.7), lineWidth: 0.5)
                            )
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityIdentifier("follow-bangumi-fallback-\(update.id)")
                    }
                }
            }
        }
    }

    /// 拉取账号稍后再看 bvid（分页最多 10 页），用于已加入条目的按钮高亮
    private func loadWatchLaterSeed() async {
        guard AccountStore.shared.isSignedIn else {
            watchLaterBVIDs = []
            return
        }
        var collected = Set<String>()
        var page = 1
        while page <= 10 {
            let result = await BiliService.shared.watchLaterPage(page: page, pageSize: 20)
            for video in result.videos where !video.bvid.isEmpty {
                collected.insert(video.bvid)
            }
            if !result.hasMore || result.videos.isEmpty { break }
            page += 1
        }
        watchLaterBVIDs = collected
        NSLog("%@", "[Follow] watchLater seed count=\(collected.count)")
    }

    private func isInWatchLater(_ item: DynamicItem) -> Bool {
        if watchLaterAdded.contains(item.id) { return true }
        if let bvid = item.video?.bvid, !bvid.isEmpty, watchLaterBVIDs.contains(bvid) { return true }
        return false
    }

    // MARK: - 固定顶栏（滚动时不动，下方列表从顶栏背后穿过）

    private var fixedHeader: some View {
        ZStack(alignment: .topLeading) {
            // 固定在顶部的第一行：左侧「动态」大标题与右侧搜索/发布图标居中对齐；滚动时标题淡出
            HStack(spacing: 10) {
                if titleOpacity > 0.05 {
                    Text("动态")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.primary)
                        .padding(.leading, 4)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(titleOpacity)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                NavigationLink(value: Route.search) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
                .hitArea44()
                .appGlass(.circle, chrome: true)
                .accessibilityLabel("搜索")
                .accessibilityIdentifier("top-search-button")

                Button {
                    showPublish = true
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                        .frame(width: 46, height: 46)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
                .appGlass(.circle, chrome: true)
                .accessibilityLabel("发布动态")
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .frame(height: 4 + 48, alignment: .top)

            // 第二行：综合 / 视频 / 追番分段胶囊，随内容同步上移，到顶后吸顶不再移动；
            // 向下回滑时在接近顶部时随之向下，回到顶部正好停在初始位置。
            pillsRow
                .frame(height: 48)
                .padding(.horizontal, 12)
                .padding(.top, 4 + 48 + 10)
                .offset(y: -pillsLift)
        }
        .frame(maxWidth: .infinity, minHeight: headerHeight, maxHeight: headerHeight, alignment: .topLeading)
        // 顶栏吸边玻璃（原生 scroll edge effect 同款）：内容从标题/胶囊背后穿过时被模糊提亮，向内容侧渐隐
        .background {
            GlassBarBackground(edge: .top, fadeRatio: 0.30)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }

    /// 分段胶囊可上移的最大距离：标题行 48 + 行间距 10
    private var pillsLift: CGFloat {
        min(max(headerMetrics.offset, 0), 58)
    }

    /// 标题随滚动在 0…40pt 内淡出
    private var titleOpacity: Double {
        max(0, 1 - Double(min(max(headerMetrics.offset, 0), 40)) / 40)
    }

    // MARK: - 顶部：玻璃胶囊分段

    private var pillsRow: some View {
        HStack(spacing: 10) {
            // 与原生玻璃按钮组一致：各分段是独立系统玻璃按钮，选中=prominent 强调色玻璃，按下/长按由系统放大并融合
            GlassEffectContainer(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(DynamicItem.Kind.allCases) { item in
                        GlassTabButton(selected: selectedKind == item, action: {
                            guard !isSwipingFeed else { return }
                            let from = DynamicItem.Kind.allCases.firstIndex(of: selectedKind) ?? 0
                            let to = DynamicItem.Kind.allCases.firstIndex(of: item) ?? 0
                            switchKind(to: item, forward: to > from)
                        }) {
                            Text(item.rawValue)
                                // 字重/字号不随选中变化：切换时文字保持不动，仅颜色变为强调色
                                .font(.subheadline.weight(.medium))
                                .multilineTextAlignment(.center)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .contentShape(Capsule())
                        }
                        .accessibilityAddTraits(selectedKind == item ? .isSelected : [])
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    /// 旧内容快速退出（约 70ms）后立即单层替换为目标分段并飞入。
    /// 不再等待整批图片/徽标预取完成（之前综合分段要等所有网络预取，经常等半天甚至空白，
    /// 期间 kind 仍是旧分段，手动切综合后马上左滑还会误跳到追番）。预取已在 store.items 更新时后台进行，
    /// 单个封面/徽标未命中缓存时各自异步补齐。
    private func switchKind(to target: DynamicItem.Kind, forward: Bool) {
        switchTask?.cancel()
        guard target != selectedKind || target != kind else { return }
        swipeForward = forward
        // 三个分段之间点击或左右滑动切换时：自动拉取最新内容并立即收起「有新动态」提示
        // （若当前仍在初次加载中，refresh() 会跳过，初次加载本身就是最新内容）
        AccountStore.shared.hasNewDynamics = false
        Task { await store.refresh() }
        if selectedKind != target {
            withAnimation(reduceMotion ? nil : MotionToken.lens) {
                selectedKind = target
            }
        }
        if reduceMotion {
            kind = target
            contentOpacity = 1
            contentOffset = 0
            return
        }
        withAnimation(.easeOut(duration: 0.07)) {
            contentOpacity = 0
            contentOffset = forward ? -24 : 24
        }
        switchTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(70))
            guard !Task.isCancelled else { return }
            kind = target
            contentOpacity = 0
            contentOffset = forward ? 36 : -36
            withAnimation(MotionToken.ui) {
                contentOpacity = 1
                contentOffset = 0
            }
        }
    }

    // MARK: - 动态卡片（内容卡片用系统分组底色，不放逐卡片实时模糊，保证滚动帧率）

    private func dynamicCard(_ item: DynamicItem) -> some View {
        let following = followOverrides[item.authorMid] ?? item.followed
        let liked = likedIDs.contains(item.id)
        let inWatchLater = isInWatchLater(item)
        let shareURL = URL(string: "https://t.bilibili.com/\(item.id)")
        let cardShape = RoundedRectangle(cornerRadius: 24, style: .continuous)

        return VStack(alignment: .leading, spacing: 12) {
            DynamicAuthorHeader(
                item: item,
                following: following,
                followBusy: followBusy,
                onFollowTap: {
                    followConfirmation = PendingFollow(
                        mid: item.authorMid,
                        author: item.author,
                        willFollow: !following
                    )
                }
            )

            DynamicContentView(item: item, textLineLimit: 6)

            if SettingsStore.shared.showDynActionBar {
                // 四个操作等宽均分、间距一致；后两个（稍后再看、分享）只显示图标
                HStack(spacing: 8) {
                    Button {
                        guard AccountStore.shared.isSignedIn else {
                            notice = "请先登录后点赞"
                            showNotice = true
                            return
                        }
                        let target = !liked
                        Task {
                            let result = await BiliService.shared.thumbDynamic(dynamicID: item.id, like: target)
                            if result.ok {
                                if target {
                                    likedIDs.insert(item.id)
                                } else {
                                    likedIDs.remove(item.id)
                                }
                            } else {
                                notice = result.message
                                showNotice = true
                            }
                        }
                    } label: {
                        capsuleLabel(
                            symbol: liked ? "heart.fill" : "heart",
                            text: compactNumber(item.likes + (liked ? 1 : 0)),
                            active: liked
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("点赞 \(item.likes)")
                    .accessibilityIdentifier("dyn-like-\(item.id)")

                    NavigationLink(value: Route.dynamic(item)) {
                        capsuleLabel(symbol: "bubble.left", text: compactNumber(item.comments), active: false)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("评论 \(item.comments)")
                    .accessibilityIdentifier("dyn-comment-\(item.id)")

                    Button {
                        toggleWatchLater(item)
                    } label: {
                        capsuleLabel(
                            symbol: inWatchLater ? "clock.fill" : "clock",
                            text: nil,
                            active: inWatchLater
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel(inWatchLater ? "已加入稍后再看，点击移出" : "添加到稍后再看")
                    .accessibilityIdentifier("dyn-watchlater-\(item.id)")

                    if let shareURL {
                        ShareLink(item: shareURL) {
                            capsuleLabel(symbol: "arrowshape.turn.up.right", text: nil, active: false)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel("分享动态")
                        .accessibilityIdentifier("dyn-share-\(item.id)")
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        // 动态卡片：轻量玻璃质感底（半透明 + 微高光 + 描边），不做逐卡实时背景采样，避免滑动掉帧
        .background {
            ListGlassCardSurface(shape: cardShape)
        }
        .overlay(cardShape.stroke(Color(uiColor: .separator), lineWidth: 0.5))
    }

    private func capsuleLabel(
        symbol: String,
        text: String?,
        active: Bool
    ) -> some View {
        let accent = SettingsStore.shared.accent.color
        return HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
            if let text {
                Text(text)
                    .font(.footnote.weight(.medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(active ? (colorScheme == .dark ? Color.white : accent) : Color.primary)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 40)
        .background {
            ListGlassPillSurface(shape: Capsule(), selected: active, accent: accent)
                .padding(.vertical, 4)
        }
        .scaleEffect(reduceMotion ? 1 : (active ? 1.05 : 1))
        .animation(reduceMotion ? nil : MotionToken.lens, value: active)
        .contentShape(Capsule())
    }

    /// 动态页稍后再看：支持再次点击移出，点击当下即给轻震动反馈（不等待网络结果）
    private func toggleWatchLater(_ item: DynamicItem) {
        if SettingsStore.shared.vibrationFeedback {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后操作稍后再看"
            showNotice = true
            return
        }
        guard let video = item.video else {
            notice = "这条动态没有可加入稍后再看的视频"
            showNotice = true
            return
        }
        let alreadyAdded = isInWatchLater(item)
        let bvid = video.bvid
        Task {
            let result: ActionResult
            if alreadyAdded {
                result = await BiliService.shared.removeFromWatchLater(aid: video.aid)
            } else {
                result = await BiliService.shared.addToWatchLater(aid: video.aid, bvid: bvid)
            }
            if result.ok {
                if alreadyAdded {
                    watchLaterAdded.remove(item.id)
                    if !bvid.isEmpty { watchLaterBVIDs.remove(bvid) }
                    notice = "已移出稍后再看"
                } else {
                    watchLaterAdded.insert(item.id)
                    if !bvid.isEmpty { watchLaterBVIDs.insert(bvid) }
                    notice = "已加入稍后再看"
                }
                showNotice = true
            } else {
                notice = result.message
                showNotice = true
            }
        }
    }

    private func applyFollowDecision() {
        guard let pending = followConfirmation, !followBusy else { return }
        followConfirmation = nil
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后关注 UP 主"
            showNotice = true
            return
        }
        followBusy = true
        Task {
            let result = await BiliService.shared.followUser(mid: pending.mid, follow: pending.willFollow)
            if result.ok {
                followOverrides[pending.mid] = pending.willFollow
            } else {
                notice = result.message
                showNotice = true
            }
            followBusy = false
        }
    }
}

/// 作者行独立成子视图：徽标从全局缓存按需读取并写入本地 @State，
/// 避免 AuthorBadgeStore 每次新增一个 mid 就触发所有可见动态卡重绘。
private struct DynamicAuthorHeader: View {
    let item: DynamicItem
    let following: Bool
    let followBusy: Bool
    let onFollowTap: () -> Void
    @State private var badge: AuthorBadge?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 10) {
            AsyncAvatar(url: item.avatar, size: 44)
                .overlay(Circle().stroke(Color(uiColor: .separator), lineWidth: 0.8))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.author)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    if let badge {
                        if let official = badge.officialVerify, official.isVerified {
                            OfficialVerifyBadge(type: official.type, size: 14)
                        }
                        LevelBadge(level: badge.level, isVip: badge.isVip)
                    }
                }
                Text(item.timeText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if SettingsStore.shared.showFollowStatus && item.authorMid > 0 {
                Button(action: onFollowTap) {
                    Text(following ? "已关注" : "+ 关注")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(following ? (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color) : Color.primary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background {
                            ListGlassPillSurface(
                                shape: Capsule(),
                                selected: following,
                                accent: SettingsStore.shared.accent.color
                            )
                            .padding(.vertical, 6)
                        }
                        .animation(reduceMotion ? nil : MotionToken.lens, value: following)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(followBusy)
            }
        }
        .task(id: item.authorMid) {
            await AuthorBadgeStore.shared.load(mid: item.authorMid)
            badge = AuthorBadgeStore.shared.badge(for: item.authorMid)
        }
    }
}
