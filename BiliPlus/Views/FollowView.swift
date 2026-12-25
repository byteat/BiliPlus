import SwiftUI

/// 下拉提示容器引用：由 UIKit 协调器直接改 UIView.alpha/transform，零 SwiftUI body 重算
@MainActor
private final class DynamicChromeRegistry {
    weak var pull: UIView?
}

/// 滚动上移距离（@Observable 隔离：只有读它的标题/胶囊子视图刷新，不触发整页 body 重算）
@MainActor
@Observable
private final class PillsLiftState {
    var offset: CGFloat = 0
}

/// 下拉刷新是否已过触发阈值：只在跨过阈值时翻转一次，避免每帧驱动 SwiftUI body 重算
@MainActor
@Observable
private final class DynamicPullHintState {
    var readyToRefresh = false
}

/// 下拉提示宿主：由 UIKit 协调器直接改外层 container 的 alpha/transform
private struct UIKitChromeHost<Content: View>: UIViewRepresentable {
    let registry: DynamicChromeRegistry
    let content: Content

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .clear
        container.clipsToBounds = false
        let host = context.coordinator.host
        host.view.backgroundColor = .clear
        host.view.clipsToBounds = false
        host.view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: container.topAnchor),
            host.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            host.view.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        registry.pull = container
        container.alpha = 0
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.host.rootView = content
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        if coordinator.registry.pull === uiView { coordinator.registry.pull = nil }
    }

    final class Coordinator {
        let host: UIHostingController<Content>
        let registry: DynamicChromeRegistry
        init(content: Content, registry: DynamicChromeRegistry) {
            host = UIHostingController(rootView: content)
            self.registry = registry
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(content: content, registry: registry) }
}

/// 过滤结果的非观察缓存：避免滚动之外的状态刷新反复遍历整份动态列表。
private final class DynamicFilterCache {
    var version = -1
    var tag = ""
    var antiGoods = false
    var keywords = ""
    var items: [DynamicItem] = []
}

struct FollowView: View {
    private struct PendingFollow: Identifiable {
        let id = UUID()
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
    /// 当前动态页是否在屏幕上（用于角标已看标记）
    @State private var isOnScreen = false
    /// 滑动方向：决定分段内容的左右飞入方向
    @State private var swipeForward = true
    @State private var contentOpacity: Double = 1
    @State private var contentOffset: CGFloat = 0
    @State private var switchTask: Task<Void, Never>?
    /// 只有列表滚动到顶部时，向下拖动才触发下拉刷新（避免中途上滑回顶误触发）
    /// 本次下拉手势是否从顶部开始（中途滑到顶部的手势不算）
    @State private var filterCache = DynamicFilterCache()
    @State private var followOverrides: [Int: Bool] = [:]
    @State private var likedIDs: Set<String> = FollowView.loadPersistedLikedIDs()
    @State private var followConfirmation: PendingFollow?
    @State private var followBusy = false
    @State private var notice = ""
    @State private var showNotice = false
    @State private var showPublish = false
    @State private var watchLaterAdded: Set<String> = []
    @State private var chrome = DynamicChromeRegistry()
    @State private var gestureGate = DynamicGestureGate()
    @State private var pillsLiftState = PillsLiftState()
    @State private var pullHint = DynamicPullHintState()
    @State private var isPullRefreshing = false
    /// 账号里已有的稍后再看 bvid 集合（进入动态页时拉取，用于让已加入的视频按钮直接高亮）
    @State private var watchLaterBVIDs: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var store: DynamicFeedStore { DynamicFeedStore.shared }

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
            if !AccountStore.shared.isSignedIn && !ProcessInfo.processInfo.arguments.contains("--demo-dynamics") && !DemoData.isScreenshotDemoMode {
                signedOutView
            } else {
                feed
            }
        }
        .sheet(isPresented: $showPublish) {
            PublishDynamicView()
        }
        // 底部原生 sheet 而非 confirmationDialog：后者在 iOS 26 弹成居中浮层（同 CommentsView 已验证写法）
        .sheet(item: $followConfirmation) { pending in
            NavigationStack {
                VStack(spacing: 12) {
                    Text(pending.willFollow
                         ? "关注后可以在动态页看到 \(pending.author) 的最新投稿。"
                         : "取消关注后将不再收到 \(pending.author) 的动态更新。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    Button(role: pending.willFollow ? nil : .destructive) {
                        applyFollowDecision(pending)
                    } label: {
                        Text(pending.willFollow ? "关注" : "取消关注")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier("follow-confirm-action")

                    Button {
                        followConfirmation = nil
                    } label: {
                        Text("再想想")
                            .font(.body)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .tint(.primary)
                    .accessibilityIdentifier("follow-confirm-cancel")
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .navigationTitle(pending.willFollow ? "关注这个 UP 主？" : "取消关注这个 UP 主？")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("取消") { followConfirmation = nil }
                    }
                }
            }
            .presentationDetents([.height(270)])
            .presentationDragIndicator(.visible)
            .accessibilityIdentifier("follow-confirm-sheet")
        }
        .glassBusyToast(isPresented: $isPullRefreshing, text: "正在刷新", bottomPadding: 108)
        .glassToast(Binding<String?>(
            get: { showNotice ? notice : nil },
            set: { newValue in if newValue == nil { showNotice = false } }
        ), bottomPadding: 108)
    }

    /// 未登录态：与「稍后再看」共用同构布局，保证登录提示与按钮中心 Y 一致
    private var signedOutView: some View {
        SignedOutTabView(title: "动态", message: "登录后查看关注 UP 主的动态")
    }

    private var feed: some View {
        ScrollView {
            feedList(for: kind)
                .opacity(contentOpacity)
                .offset(x: contentOffset)
                .allowsHitTesting(!gestureGate.isHorizontalSwiping)
            .padding(.horizontal, 12)
            // 顶栏固定悬浮：内容从顶栏下方开始，滚动时卡片从顶栏背后穿过
            .padding(.top, headerHeight + 6)
            .padding(.bottom, 104)
            .background(
                FeedHorizontalSwipeAnchor(
                    onSwipe: { forward in
                        let kinds = DynamicItem.Kind.allCases
                        guard let current = kinds.firstIndex(of: selectedKind) else { return }
                        let target = forward ? min(current + 1, kinds.count - 1) : max(current - 1, 0)
                        guard target != current else { return }
                        switchKind(to: kinds[target], forward: forward)
                    },
                    onPullRefresh: {
                        guard !isPullRefreshing else { return }
                        isPullRefreshing = true
                        AccountStore.shared.hasNewDynamics = false
                        Task { @MainActor in
                            defer { isPullRefreshing = false }
                            await store.refresh()
                        }
                    },
                    pullHint: pullHint,
                    gestureGate: gestureGate,
                    chrome: chrome
                )
                .allowsHitTesting(false)
            )
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { _, offset in
            pillsLiftState.offset = offset
        }
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .top) {
            VStack(spacing: 8) {
                fixedHeader
                UIKitChromeHost(registry: chrome, content:
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down")
                            .font(.caption.weight(.semibold))
                            .rotationEffect(.degrees(pullHint.readyToRefresh ? 180 : 0))
                        Text(pullHint.readyToRefresh ? "松手刷新" : "下拉刷新")
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .frame(height: 36)
                )
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .allowsHitTesting(false)
                if AccountStore.shared.hasNewDynamics && store.loaded {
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
            // 进入动态页即清除「有新动态」提示，避免常驻
            AccountStore.shared.hasNewDynamics = false
            guard store.loaded else { return }
            // 从 Dock 进入动态页：自动刷新为最新内容并清除「有新动态」提示（不再要求用户手动点刷新）
            // 进入动态页即视为看过当前动态里的视频，Dock 动态角标清零；之后有新视频才会重新出现
            AccountStore.shared.markDynamicVideosSeen()
            Task { await store.refresh() }
        }
        .onDisappear {
            isOnScreen = false
            isPullRefreshing = false
        }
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
                        GatedRouteLink(route: Route.bangumi(BangumiItem(
                            id: update.id,
                            title: update.title,
                            coverURL: update.coverURL,
                            indexShow: update.indexShow,
                            badge: update.seasonTypeName
                        )), gate: gestureGate) {
                            HStack(spacing: 12) {
                                Color.clear
                                    .frame(width: 118, height: 70)
                                    .overlay {
                                        CoverImage(url: update.coverURL, cornerRadius: 10)
                                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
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
            if result.failed {
                NSLog("%@", "[Follow] watchLater seed stopped on failed page=\(page)")
                break
            }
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
            HStack(spacing: TopChromeMetrics.buttonSpacing) {
                DynamicTitleLabel(state: pillsLiftState)
                    .padding(.leading, 4)
                Spacer(minLength: 0)
                NavigationLink(value: Route.search) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: TopChromeMetrics.buttonSize, height: TopChromeMetrics.buttonSize)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
                .appGlass(.circle, chrome: true)
                .hitArea44()
                .accessibilityLabel("搜索")
                .accessibilityIdentifier("top-search-button")

                Button {
                    showPublish = true
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                        .frame(width: TopChromeMetrics.buttonSize, height: TopChromeMetrics.buttonSize)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
                .appGlass(.circle, chrome: true)
                .hitArea44()
                .accessibilityLabel("发布动态")
            }
            .padding(.horizontal, TopChromeMetrics.rightInset)
            .padding(.top, 5)
            .frame(height: 4 + 48, alignment: .top)

            DynamicLiftedPills(state: pillsLiftState, content: pillsRow)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: headerHeight, maxHeight: headerHeight, alignment: .topLeading)
        .background {
            GlassBarBackground(edge: .top, fadeRatio: 0.30)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }

    // MARK: - 顶部：玻璃胶囊分段

    private var pillsRow: some View {
        HStack(spacing: 10) {
            // 与原生玻璃按钮组一致：各分段是独立系统玻璃按钮，选中=prominent 强调色玻璃，按下/长按由系统放大并融合
            GlassEffectContainer(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(DynamicItem.Kind.allCases) { item in
                        GlassTabButton(selected: selectedKind == item, action: {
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
                gestureGate: gestureGate,
                following: following,
                followBusy: followBusy,
                onFollowTap: {
                    guard !gestureGate.tapBlocked else { return }
                    followConfirmation = PendingFollow(
                        mid: item.authorMid,
                        author: item.author,
                        willFollow: !following
                    )
                }
            )

            DynamicContentView(item: item, textLineLimit: 6, gestureGate: gestureGate)

            if SettingsStore.shared.showDynActionBar {
                // 四枚胶囊等宽：去掉 Spacer，统一 HStack(spacing: 8)，Button 与胶囊都铺满各自等宽列
                HStack(spacing: 8) {
                    Button {
                        guard !gestureGate.tapBlocked else { return }
                        toggleLike(item)
                    } label: {
                        capsuleLabel(
                            symbol: liked ? "heart.fill" : "heart",
                            text: compactNumber(item.likes + (liked ? 1 : 0)),
                            active: liked
                        )
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .tint(liked ? accentColor : Color.primary)
                    .accessibilityLabel(liked ? "已点赞 \(item.likes)" : "点赞 \(item.likes)")
                    .accessibilityAddTraits(liked ? .isSelected : [])
                    .accessibilityIdentifier("dyn-like-\(item.id)")

                    GatedRouteLink(route: Route.dynamic(item), gate: gestureGate, glassCapsule: true) {
                        capsuleLabel(symbol: "bubble.left", text: compactNumber(item.comments), active: false)
                    }
                    .accessibilityLabel("评论 \(item.comments)")
                    .accessibilityIdentifier("dyn-comment-\(item.id)")

                    Button {
                        guard !gestureGate.tapBlocked else { return }
                        toggleWatchLater(item)
                    } label: {
                        capsuleLabel(
                            symbol: inWatchLater ? "clock.fill" : "clock",
                            text: nil,
                            active: inWatchLater
                        )
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .tint(inWatchLater ? accentColor : Color.primary)
                    .accessibilityLabel(inWatchLater ? "已加入稍后再看，点击移出" : "添加到稍后再看")
                    .accessibilityIdentifier("dyn-watchlater-\(item.id)")

                    if let shareURL {
                        ShareLink(item: shareURL) {
                            capsuleLabel(symbol: "arrowshape.turn.up.right", text: nil, active: false)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .tint(.primary)
                        .accessibilityLabel("分享动态")
                        .accessibilityIdentifier("dyn-share-\(item.id)")
                        .allowsHitTesting(!gestureGate.isHorizontalSwiping)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ListGlassCardSurface(shape: cardShape)
        }
        .overlay(cardShape.stroke(Color(uiColor: .separator), lineWidth: 0.5))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dyn-card-\(item.id)")
    }

    private func capsuleLabel(
        symbol: String,
        text: String?,
        active: Bool
    ) -> some View {
        return HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
            if let text {
                Text(text)
                    .font(.caption.weight(.medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(active ? (colorScheme == .dark ? Color.white : accentColor) : Color.primary)
        .padding(.horizontal, 4)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .contentShape(Capsule())
    }

    private var accentColor: Color { SettingsStore.shared.accent.color }

    private static let likedIDsDefaultsKey = "biliplus.likedDynamicIDs"

    static func loadPersistedLikedIDs() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: likedIDsDefaultsKey) ?? [])
    }

    private func persistLikedIDs() {
        UserDefaults.standard.set(Array(likedIDs), forKey: Self.likedIDsDefaultsKey)
    }

    /// 点赞与稍后再看一致：点击立即切换激活态（heart.fill + 强调色 tint），失败回滚；ID 持久化到本地，
    /// 下次进入动态流时仍保持已赞样式（公开动态接口本身不返回当前用户是否已赞）。
    private func toggleLike(_ item: DynamicItem) {
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后点赞"
            showNotice = true
            return
        }
        let target = !likedIDs.contains(item.id)
        if target { likedIDs.insert(item.id) } else { likedIDs.remove(item.id) }
        persistLikedIDs()
        Task {
            let result = await BiliService.shared.thumbDynamic(dynamicID: item.id, like: target)
            if !result.ok {
                // 回滚未生效的本地乐观状态
                if target { likedIDs.remove(item.id) } else { likedIDs.insert(item.id) }
                persistLikedIDs()
                notice = result.message
                showNotice = true
            }
        }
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

    private func applyFollowDecision(_ pending: PendingFollow) {
        guard !followBusy else { return }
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
    let gestureGate: DynamicGestureGate
    let following: Bool
    let followBusy: Bool
    let onFollowTap: () -> Void
    @State private var badge: AuthorBadge?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if item.authorMid > 0 {
                    GatedRouteLink(route: Route.user(Uploader(id: item.authorMid, name: item.author, face: item.avatar)), gate: gestureGate, plainStyle: true) {
                        authorIdentity
                    }
                } else {
                    authorIdentity
                }
            }
            .layoutPriority(1)
            Spacer(minLength: 4)
            if SettingsStore.shared.showFollowStatus && item.authorMid > 0 {
                Button {
                    guard !gestureGate.tapBlocked else { return }
                    onFollowTap()
                } label: {
                    Text(following ? "已关注" : "+ 关注")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background {
                            ListGlassPillSurface(
                                shape: Capsule(),
                                selected: following,
                                accent: SettingsStore.shared.accent.color,
                                tintAlpha: 0.08,
                                lightLift: 0.85
                            )
                            .padding(.vertical, 6)
                        }
                        .animation(reduceMotion ? nil : MotionToken.lens, value: following)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(followBusy)
                .accessibilityIdentifier("dyn-follow-\(item.authorMid)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dyn-author-header-\(item.authorMid)")
        .task(id: item.authorMid) {
            if DemoData.isScreenshotDemoMode {
                badge = AuthorBadge(level: min(max(item.authorMid - 8999996, 3), 6), isVip: item.authorMid == 9000001)
                return
            }
            await AuthorBadgeStore.shared.load(mid: item.authorMid)
            badge = AuthorBadgeStore.shared.badge(for: item.authorMid)
        }
    }

    /// 头像 + 昵称/徽标/时间列：点击直接进入 UP 主空间
    private var authorIdentity: some View {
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
        }
    }
}

/// 「动态」大标题：随列表下滑淡出（独立子视图读取 PillsLiftState，避免整页 body 重算）
private struct DynamicTitleLabel: View {
    let state: PillsLiftState
    var body: some View {
        let y = min(max(state.offset, 0), 40)
        Text("动态")
            .font(.system(size: 34, weight: .bold))
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            .lineLimit(1)
            .opacity(1 - Double(y) / 40.0)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 综合 / 视频 / 追番分段胶囊：随列表下滑连续上移 58pt 吸顶（与搜索/发布同排），回滑恢复
private struct DynamicLiftedPills<Content: View>: View {
    let state: PillsLiftState
    let content: Content
    var body: some View {
        content
            .padding(.leading, 12)
            .padding(.top, 62)
            .offset(y: -min(max(state.offset, 0), 52))
    }
}

// MARK: - 动态页手势协调（UIKit 直接驱动顶栏动画与下拉刷新，零 SwiftUI body 重算）

private struct FeedHorizontalSwipeAnchor: UIViewRepresentable {
    let onSwipe: (Bool) -> Void
    let onPullRefresh: () -> Void
    let pullHint: DynamicPullHintState
    let gestureGate: DynamicGestureGate
    let chrome: DynamicChromeRegistry

    func makeCoordinator() -> Coordinator { Coordinator(onSwipe: onSwipe, onPullRefresh: onPullRefresh, pullHint: pullHint, gestureGate: gestureGate, chrome: chrome) }

    func makeUIView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.isUserInteractionEnabled = false
        view.onMoveToWindow = { [weak coordinator = context.coordinator] anchor in
            coordinator?.attach(from: anchor)
        }
        return view
    }

    func updateUIView(_ uiView: AnchorView, context: Context) {
        context.coordinator.onSwipe = onSwipe
        context.coordinator.onPullRefresh = onPullRefresh
        context.coordinator.pullHint = pullHint
        context.coordinator.gestureGate = gestureGate
        context.coordinator.chrome = chrome
        if context.coordinator.pullOffset <= 0 {
            context.coordinator.chrome.pull?.alpha = 0
            context.coordinator.chrome.pull?.transform = .identity
        }
        context.coordinator.attach(from: uiView)
    }

    static func dismantleUIView(_ uiView: AnchorView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onSwipe: (Bool) -> Void
        var onPullRefresh: () -> Void
        var pullHint: DynamicPullHintState
        var gestureGate: DynamicGestureGate
        var chrome: DynamicChromeRegistry
        private weak var installedView: UIView?
        private weak var scrollView: UIScrollView?
        private var recognizer: UIPanGestureRecognizer?
        private var offsetObservation: NSKeyValueObservation?
        private var baseTopInset: CGFloat = 0
        private var gestureHadHorizontal = false
        private var horizontalResetToken = 0
        var pullOffset: CGFloat = 0

        init(onSwipe: @escaping (Bool) -> Void, onPullRefresh: @escaping () -> Void, pullHint: DynamicPullHintState, gestureGate: DynamicGestureGate, chrome: DynamicChromeRegistry) {
            self.onSwipe = onSwipe
            self.onPullRefresh = onPullRefresh
            self.pullHint = pullHint
            self.gestureGate = gestureGate
            self.chrome = chrome
        }

        func attach(from view: UIView) {
            guard installedView == nil else { return }
            DispatchQueue.main.async { [weak self, weak view] in
                guard let self, let view, view.window != nil else { return }
                // Anchor 挂在动态页 ScrollView 内部，沿 superview 向上找第一个 UIScrollView，绝不全局按高度猜
                var candidate: UIView? = view.superview
                var scroll: UIScrollView?
                while let current = candidate {
                    if let found = current as? UIScrollView { scroll = found; break }
                    candidate = current.superview
                }
                guard let scroll else { return }
                // SwiftUI 初次布局可能瞬时创建多个 AnchorView，接管同一 ScrollView 上已有的协调器，确保只有一条自定义 pan
                for gesture in scroll.gestureRecognizers ?? [] {
                    guard let old = gesture as? UIPanGestureRecognizer, let oldCoord = old.delegate as? Coordinator else { continue }
                    scroll.removeGestureRecognizer(old)
                    oldCoord.offsetObservation?.invalidate()
                    oldCoord.offsetObservation = nil
                    oldCoord.recognizer = nil
                    oldCoord.installedView = nil
                    oldCoord.scrollView = nil
                }
                // 推迟内容触摸：横向滑动时按钮不先进入按压态，pan 识别成功后统一 cancel 触摸
                scroll.delaysContentTouches = true
                scroll.canCancelContentTouches = true
                let pan = UIPanGestureRecognizer(target: self, action: #selector(self.handle(_:)))
                pan.delegate = self
                pan.cancelsTouchesInView = true
                scroll.addGestureRecognizer(pan)
                self.scrollView = scroll
                self.baseTopInset = scroll.adjustedContentInset.top
                self.offsetObservation = scroll.observe(\.contentOffset, options: [.new]) { [weak self] _, _ in
                    Task { @MainActor [weak self] in self?.syncScroll() }
                }
                self.syncScroll()
                self.installedView = scroll
                self.recognizer = pan


            }
        }

        func detach() {
            offsetObservation?.invalidate()
            offsetObservation = nil
            recognizer?.view?.removeGestureRecognizer(recognizer!)
            recognizer = nil
            installedView = nil
            scrollView = nil
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer, pan.numberOfTouches == 1 else { return false }
            // 单指 pan 保持跟踪并允许取消子视图触摸；横滑门禁只在 .began/.changed 确认横向占优后开启，
            // 不在 shouldBegin 直接置位，避免纯纵向滚动/点按被误伤
            pan.cancelsTouchesInView = true
            return true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        @objc func handle(_ pan: UIPanGestureRecognizer) {
            guard let view = pan.view else { return }
            switch pan.state {
            case .began, .changed:
                if pan.state == .began {
                    horizontalResetToken &+= 1
                    gestureHadHorizontal = false
                    gestureGate.isHorizontalSwiping = false
                }
                let t = pan.translation(in: view)
                let v = pan.velocity(in: view)
                // 单次手势锁存：一旦出现过横向占优（累计位移或瞬时速度），本次手势直到手指抬起都锁定横滑态，
                // 绝不因中途/终点画弧转为纵向分量而提前放行下层点击
                let horizontalByTranslation = abs(t.x) > 10 && abs(t.x) > abs(t.y) * 1.2
                let horizontalByVelocity = abs(v.x) > 120 && abs(v.x) > abs(v.y) * 1.5
                if horizontalByTranslation || horizontalByVelocity {
                    gestureHadHorizontal = true
                }
                if gestureHadHorizontal {
                    gestureGate.isHorizontalSwiping = true
                    gestureGate.lastHorizontalSwipe = Date()
                }
            case .ended, .cancelled:
                let t = pan.translation(in: view)
                let v = pan.velocity(in: view)
                if gestureHadHorizontal {
                    gestureGate.lastHorizontalSwipe = Date()
                    gestureGate.isHorizontalSwiping = true
                } else {
                    self.gestureGate.isHorizontalSwiping = false
                }
                horizontalResetToken &+= 1
                let resetToken = horizontalResetToken
                // 延迟清零与门禁窗口对齐（0.4s），token 校验防止旧计时器误清新一轮手势的标志
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                    guard let self else { return }
                    guard self.horizontalResetToken == resetToken else { return }
                    self.gestureGate.isHorizontalSwiping = false
                }
                self.syncScroll(forceRelease: pan.state == .ended)
                guard pan.state == .ended else { return }
                guard abs(t.x) > 40, abs(t.x) > abs(t.y) * 1.2, abs(v.x) > 30, gestureHadHorizontal else { return }
                onSwipe(t.x < 0)
            default:
                break
            }
        }

        /// 下拉刷新监听：KVO 监听真实滚动偏移驱动内容 inset 跟手与松手刷新；标题/胶囊由 SwiftUI onScrollGeometryChange 驱动。
        @MainActor
        func syncScroll(forceRelease: Bool = false) {
            guard let scroll = scrollView, let window = scroll.window else { return }
            if pullOffset <= 0 { baseTopInset = scroll.adjustedContentInset.top }
            let base = baseTopInset
            let y = scroll.contentOffset.y + base

            let pan = scroll.panGestureRecognizer
            let panActive = pan.state == .began || pan.state == .changed
            let translation = pan.translation(in: scroll)
            let verticalPull = panActive ? (translation.y > 0 && translation.y > abs(translation.x)) : false
            let threshold = window.bounds.height * 0.15

            if !forceRelease && verticalPull && y < -2 {
                let pull = min(-y, threshold + 54)
                pullOffset = pull
                let ready = pull >= threshold
                if pullHint.readyToRefresh != ready {
                    pullHint.readyToRefresh = ready
                }
                chrome.pull?.alpha = min(pull / 30, 1)
                chrome.pull?.transform = CGAffineTransform(translationX: 0, y: pull / 2 - 26)
            } else if !panActive || y >= -2 || forceRelease, pullOffset > 0 || forceRelease {
                // forceRelease 分支优先于上方下拉分支：松手时消费一次 pullOffset 并立即清零，
                // 后续 KVO contentOffset 回调因 pullOffset 已为 0 不会重复触发刷新
                let shouldRefresh = pullOffset >= threshold && forceRelease
                pullOffset = 0
                pullHint.readyToRefresh = false
                chrome.pull?.alpha = 0
                chrome.pull?.transform = .identity
                if shouldRefresh {
                    NSLog("%@", "[DynamicFeed] pull-to-refresh release threshold reached")
                    onPullRefresh()
                }
            } else {
                pullHint.readyToRefresh = false
                chrome.pull?.alpha = 0
                chrome.pull?.transform = .identity
            }
        }

    }

    final class AnchorView: UIView {
        var onMoveToWindow: ((AnchorView) -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { onMoveToWindow?(self) }
        }
    }
}
