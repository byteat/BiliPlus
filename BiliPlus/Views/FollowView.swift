import SwiftUI

/// 顶栏三个视觉容器的共享引用：不依赖 SwiftUI @State 传递，协调器直接读取
@MainActor
private final class DynamicChromeRegistry {
    weak var title: UIView?
    weak var pills: UIView?
    weak var pull: UIView?
}

/// 横滑手势期间屏蔽下层视频卡点击，避免左右滑切分段误触播放
@MainActor
@Observable
private final class DynamicGestureGate {
    var isHorizontalSwiping = false
    var lastHorizontalSwipe: Date = .distantPast
}

private enum ChromeSlot {
    case title, pills, pull
}

/// 由 UIKit 协调器直接改 UIView.alpha / transform 的容器：连续逐帧、零 SwiftUI body 重算
private struct UIKitChromeHost<Content: View>: UIViewRepresentable {
    let registry: DynamicChromeRegistry
    let slot: ChromeSlot
    let content: Content

    func makeCoordinator() -> Coordinator { Coordinator(content: content, registry: registry, slot: slot) }

    func makeUIView(context: Context) -> UIView {
        // 外层容器由 SwiftUI 管理 frame，内层 UIHostingController 负责内容；
        // 协调器只改外层容器的 alpha/transform，不会被 SwiftUI 视图更新重置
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
        switch slot {
        case .title: registry.title = container
        case .pills: registry.pills = container
        case .pull:
            registry.pull = container
            container.alpha = 0
        }
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.host.rootView = content
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        switch coordinator.slot {
        case .title: coordinator.registry.title = nil
        case .pills: coordinator.registry.pills = nil
        case .pull: coordinator.registry.pull = nil
        }
    }

    final class Coordinator {
        let host: UIHostingController<Content>
        let registry: DynamicChromeRegistry
        let slot: ChromeSlot
        init(content: Content, registry: DynamicChromeRegistry, slot: ChromeSlot) {
            host = UIHostingController(rootView: content)
            self.registry = registry
            self.slot = slot
        }
    }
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
    @State private var likedIDs: Set<String> = []
    @State private var followConfirmation: PendingFollow?
    @State private var followBusy = false
    @State private var notice = ""
    @State private var showNotice = false
    @State private var showPublish = false
    @State private var watchLaterAdded: Set<String> = []
    @State private var chrome = DynamicChromeRegistry()
    @State private var gestureGate = DynamicGestureGate()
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

    /// 未登录态：与「稍后再看」共用同构布局，保证登录提示与按钮中心 Y 一致
    private var signedOutView: some View {
        SignedOutTabView(title: "动态", message: "登录后查看关注 UP 主的动态")
    }

    private var feed: some View {
        ScrollView {
            feedList(for: kind)
                .opacity(contentOpacity)
                .offset(x: contentOffset)
                .allowsHitTesting(!gestureGate.isHorizontalSwiping && Date().timeIntervalSince(gestureGate.lastHorizontalSwipe) > 0.3)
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
                        AccountStore.shared.hasNewDynamics = false
                        Task { await store.refresh() }
                    },
                    gestureGate: gestureGate,
                    chrome: chrome
                )
                .allowsHitTesting(false)
            )
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .top) {
            VStack(spacing: 8) {
                fixedHeader
                UIKitChromeHost(registry: chrome, slot: .pull, content:
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down")
                            .font(.caption.weight(.semibold))
                        Text("下拉刷新")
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
            // 固定在顶部的第一行：左侧「动态」大标题与右侧搜索/发布图标居中对齐
            HStack(spacing: 10) {
                UIKitChromeHost(registry: chrome, slot: .title, content:
                    Text("动态")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.primary)
                        .padding(.leading, 4)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .frame(maxWidth: .infinity, alignment: .leading)
                )
                .frame(height: 48)
                Spacer(minLength: 0)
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

                Button {
                    showPublish = true
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
                .appGlass(.circle, chrome: true)
                .hitArea44()
                .accessibilityLabel("发布动态")
            }
            .padding(.horizontal, 14)
            .padding(.top, 3)
            .frame(height: 4 + 48, alignment: .top)

            // 第二行：综合 / 视频 / 追番分段胶囊随滚动上移最多 58pt 吸顶，回滑时回落
            UIKitChromeHost(registry: chrome, slot: .pills, content:
                pillsRow
                    .frame(height: 48)
                    .padding(.horizontal, 12)
                    .padding(.top, 4 + 48 + 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            )
            .frame(height: 48 + 4 + 48 + 10)
        }
        .frame(maxWidth: .infinity, minHeight: headerHeight, maxHeight: headerHeight, alignment: .topLeading)
        // 顶栏吸边玻璃（原生 scroll edge effect 同款）：内容从标题/胶囊背后穿过时被模糊提亮，向内容侧渐隐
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
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .frame(minHeight: 44)
                    .tint(liked ? accentColor : Color.primary)
                    .accessibilityLabel("点赞 \(item.likes)")
                    .accessibilityIdentifier("dyn-like-\(item.id)")

                    Spacer(minLength: 0)

                    NavigationLink(value: Route.dynamic(item)) {
                        capsuleLabel(symbol: "bubble.left", text: compactNumber(item.comments), active: false)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .frame(minHeight: 44)
                    .tint(.primary)
                    .accessibilityLabel("评论 \(item.comments)")
                    .accessibilityIdentifier("dyn-comment-\(item.id)")

                    Spacer(minLength: 0)

                    Button {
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
                    .frame(minHeight: 44)
                    .tint(inWatchLater ? accentColor : Color.primary)
                    .accessibilityLabel(inWatchLater ? "已加入稍后再看，点击移出" : "添加到稍后再看")
                    .accessibilityIdentifier("dyn-watchlater-\(item.id)")

                    if let shareURL {
                        Spacer(minLength: 0)
                        ShareLink(item: shareURL) {
                            capsuleLabel(symbol: "arrowshape.turn.up.right", text: nil, active: false)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                        .frame(minHeight: 44)
                        .tint(.primary)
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
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .fixedSize(horizontal: true, vertical: false)
        .contentShape(Capsule())
    }

    private var accentColor: Color { SettingsStore.shared.accent.color }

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
            Group {
                if item.authorMid > 0 {
                    NavigationLink(value: Route.user(Uploader(id: item.authorMid, name: item.author, face: item.avatar))) {
                        authorIdentity
                    }
                    .buttonStyle(.plain)
                } else {
                    authorIdentity
                }
            }
            .layoutPriority(1)
            Spacer(minLength: 4)
            if SettingsStore.shared.showFollowStatus && item.authorMid > 0 {
                Button(action: onFollowTap) {
                    Text(following ? "已关注" : "+ 关注")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(following ? Color.secondary : (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background {
                            ListGlassPillSurface(
                                shape: Capsule(),
                                selected: following,
                                accent: SettingsStore.shared.accent.color
                            )
                            .padding(.vertical, 6)
                            // 已关注态仅保留纯文字，无底色与描边；未关注态保留玻璃胶囊
                            .opacity(following ? 0 : 1)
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

// MARK: - 动态页手势协调（UIKit 直接驱动顶栏动画与下拉刷新，零 SwiftUI body 重算）

private struct FeedHorizontalSwipeAnchor: UIViewRepresentable {
    let onSwipe: (Bool) -> Void
    let onPullRefresh: () -> Void
    let gestureGate: DynamicGestureGate
    let chrome: DynamicChromeRegistry

    func makeCoordinator() -> Coordinator { Coordinator(onSwipe: onSwipe, onPullRefresh: onPullRefresh, gestureGate: gestureGate, chrome: chrome) }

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
        var gestureGate: DynamicGestureGate
        var chrome: DynamicChromeRegistry
        private weak var installedView: UIView?
        private weak var scrollView: UIScrollView?
        private var recognizer: UIPanGestureRecognizer?
        private var displayLink: CADisplayLink?
        private var baseTopInset: CGFloat = 0
        var pullOffset: CGFloat = 0
        private var lastY: CGFloat = -.greatestFiniteMagnitude
        private let headerHeight: CGFloat = 120

        init(onSwipe: @escaping (Bool) -> Void, onPullRefresh: @escaping () -> Void, gestureGate: DynamicGestureGate, chrome: DynamicChromeRegistry) {
            self.onSwipe = onSwipe
            self.onPullRefresh = onPullRefresh
            self.gestureGate = gestureGate
            self.chrome = chrome
        }

        func attach(from view: UIView) {
            guard installedView == nil else { return }
            DispatchQueue.main.async { [weak self, weak view] in
                guard let self, let view, view.window != nil else { return }
                // Anchor 挂在动态页 ScrollView 内部，向上找第一个 UIScrollView 即动态列表本身；
                // 绝不在整个 RootTabView 视图树里按高度猜，避免挂到首页 Tab 的滚动视图
                var candidate: UIView? = view.superview
                var scroll: UIScrollView?
                while let current = candidate {
                    if let found = current as? UIScrollView { scroll = found; break }
                    candidate = current.superview
                }
                guard let scroll else { return }
                // SwiftUI 初次布局可能瞬时创建多个 AnchorView，被丢弃实例的异步 attach 也会到达这里；
                // 接管同一个 ScrollView 上已有的 pan/displayLink，确保始终只有一个手势协调器
                for gesture in scroll.gestureRecognizers ?? [] {
                    guard let old = gesture as? UIPanGestureRecognizer, let oldCoord = old.delegate as? Coordinator else { continue }
                    scroll.removeGestureRecognizer(old)
                    oldCoord.displayLink?.invalidate()
                    oldCoord.displayLink = nil
                    oldCoord.recognizer = nil
                    oldCoord.installedView = nil
                    oldCoord.scrollView = nil
                }
                let pan = UIPanGestureRecognizer(target: self, action: #selector(self.handle(_:)))
                pan.delegate = self
                pan.cancelsTouchesInView = true
                scroll.addGestureRecognizer(pan)
                self.scrollView = scroll
                self.baseTopInset = scroll.adjustedContentInset.top
                let link = CADisplayLink(target: self, selector: #selector(self.syncFromDisplayLink))
                link.add(to: .main, forMode: .common)
                self.displayLink = link
                self.syncScroll()
                self.installedView = scroll
                self.recognizer = pan
            }
        }

        func detach() {
            displayLink?.invalidate()
            displayLink = nil
            recognizer?.view?.removeGestureRecognizer(recognizer!)
            recognizer = nil
            installedView = nil
            scrollView = nil
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer, pan.numberOfTouches == 1 else { return false }
            // 单指 pan 一律允许启动（纯点击位移 <8pt 不会触发 pan，点击照常），
            // 由 .changed 判定水平占优并屏蔽视频卡点击，避免初始略斜的横滑被拒
            pan.cancelsTouchesInView = true
            return true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        @objc func handle(_ pan: UIPanGestureRecognizer) {
            guard let view = pan.view else { return }
            switch pan.state {
            case .changed:
                let t = pan.translation(in: view)
                if abs(t.x) > 10 && abs(t.x) > abs(t.y) * 1.2 {
                    gestureGate.isHorizontalSwiping = true
                    gestureGate.lastHorizontalSwipe = Date()
                }
            case .ended, .cancelled:
                defer {
                    // 松手后延迟 0.25s 恢复点击，避开松手瞬间派发到下层 NavigationLink 的触摸
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                        self?.gestureGate.isHorizontalSwiping = false
                        self?.gestureGate.lastHorizontalSwipe = .distantPast
                    }
                }
                guard pan.state == .ended else { return }
                let t = pan.translation(in: view)
                let v = pan.velocity(in: view)
                guard abs(t.x) > 40, abs(t.x) > abs(t.y) * 1.2, abs(v.x) > 30 else { return }
                onSwipe(t.x < 0)
            default:
                break
            }
        }

        @objc private func syncFromDisplayLink() {
            syncScroll()
        }

        /// 每帧轻量轮询：标题/胶囊/下拉提示全部由 UIKit 直接改 UIView.alpha/transform/inset，
        /// 连续逐帧、零 SwiftUI body 重算；下拉超过 15% 屏高松手即刷新并立即隐藏提示。
        @MainActor
        func syncScroll() {
            guard let scroll = scrollView, let window = scroll.window else { return }
            let pan = scroll.panGestureRecognizer
            if baseTopInset == 0 { baseTopInset = scroll.adjustedContentInset.top }
            let y = scroll.contentOffset.y + baseTopInset
            guard abs(y - lastY) > 0.05 || pan.state == .changed || pan.state == .ended || pan.state == .cancelled else { return }
            lastY = y

            chrome.title?.alpha = max(0, 1 - Double(min(max(y, 0), 40)) / 40)
            chrome.pills?.transform = CGAffineTransform(translationX: 0, y: -min(max(y, 0), 58))
            if pullOffset <= 0 || y >= -2 {
                pullOffset = 0
                chrome.pull?.alpha = 0
                chrome.pull?.transform = .identity
            }


            let threshold = window.bounds.height * 0.15
            let translation = pan.translation(in: scroll)
            let verticalPull = pan.state == .began || pan.state == .changed
                ? translation.y > 0 && translation.y > abs(translation.x) * 1.2
                : false

            if verticalPull && y < -2 {
                // 连续跟手下拉：动态增加 contentInset.top 让出空白区域，内容平滑下移
                let pull = min(-y, threshold + 54)
                pullOffset = pull
                scroll.contentInset.top = baseTopInset + pull
                scroll.contentOffset.y = -baseTopInset - pull
                chrome.pull?.alpha = min(pull / 30, 1)
                // 自然位置在 headerHeight + 8，居中于 [headerHeight, headerHeight + pull] 空白区
                chrome.pull?.transform = CGAffineTransform(translationX: 0, y: pull / 2 - 26)
            } else if pan.state == .ended || pan.state == .cancelled, pullOffset > 0 {
                let shouldRefresh = pullOffset > threshold
                pullOffset = 0
                // 提示立即消失，不残留「正在刷新…」覆盖界面
                chrome.pull?.alpha = 0
                chrome.pull?.transform = .identity
                UIView.animate(withDuration: 0.28, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
                    scroll.contentInset.top = self.baseTopInset
                    scroll.contentOffset.y = -self.baseTopInset
                }
                if shouldRefresh { onPullRefresh() }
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
