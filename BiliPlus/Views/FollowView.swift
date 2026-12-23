import SwiftUI

struct FollowView: View {
    private struct PendingFollow {
        let mid: Int
        let author: String
        let willFollow: Bool
    }

    /// UP 头像栏展开高度（40pt 头像 + 4pt 间距 + 13pt 名称 + 上下 6pt 内边距）
    private let avatarBarHeight: CGFloat = 70
    /// 固定顶栏高度：展开时 = 上内边距 4 + 顶栏 48 + 间距 10 + 标题 41 + 间距 10 + 头像栏 + 下内边距 10；
    /// 收起时「动态」大标题与 UP 头像栏一起隐藏，只保留顶栏。
    private var headerHeight: CGFloat {
        if avatarCollapsed { return 4 + 48 + 10 }
        return 4 + 48 + 10 + 41 + 10 + avatarBarHeight + 10
    }

    /// 默认分段读取设置「动态页默认显示」（综合 / 视频 / 追番）
    private static var initialKind: DynamicItem.Kind {
        DynamicItem.Kind(rawValue: SettingsStore.shared.dynDefaultKind) ?? .comprehensive
    }

    @State private var kind: DynamicItem.Kind = FollowView.initialKind
    /// 顶部胶囊选中态：立即响应切换，内容在 80ms 后替换，避免新旧内容叠放残留
    @State private var selectedKind: DynamicItem.Kind = FollowView.initialKind
    /// 左右滑动切换动态分段期间禁用按钮点击，且选中胶囊不跟手移动
    @State private var isSwipingFeed = false
    /// 滑动方向：决定分段内容的左右飞入方向
    @State private var swipeForward = true
    @State private var contentOpacity: Double = 1
    @State private var contentOffset: CGFloat = 0
    @State private var switchTask: Task<Void, Never>?
    @State private var pullDistance: CGFloat = 0
    @State private var isPullRefreshing = false
    /// 只有列表滚动到顶部时，向下拖动才触发下拉刷新（避免中途上滑回顶误触发）
    @State private var isScrolledAtTop = true
    /// 本次下拉手势是否从顶部开始（中途滑到顶部的手势不算）
    @State private var pullEligible = false
    @State private var pullRejected = false
    /// 向下浏览时收起 UP 头像栏，向上回滑时展开
    @State private var avatarCollapsed = false
    /// 上一次滚动偏移，用于判断滚动方向（向下浏览 / 向上回滑）
    @State private var lastScrollOffset: CGFloat = 0
    /// 头像栏刚切换后的短时间内忽略内容高度变化带来的偏移抖动
    @State private var lastAvatarToggle = Date.distantPast
    @Namespace private var tabNamespace
    @State private var followOverrides: [Int: Bool] = [:]
    @State private var likedIDs: Set<String> = []
    @State private var followConfirmation: PendingFollow?
    @State private var followBusy = false
    @State private var notice = ""
    @State private var showNotice = false
    @State private var showPublish = false
    @State private var selectedAuthorMid: Int?
    @State private var watchLaterAdded: Set<String> = []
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
        var list = store.items
        let tag = SettingsStore.shared.dynFilterTag
        if tag == "video" { list = list.filter { $0.video != nil } }
        if tag == "image" { list = list.filter { !$0.imageURLs.isEmpty } }
        if SettingsStore.shared.antiGoodsDyn {
            list = list.filter { !$0.text.contains("带货") && !$0.text.contains("广告") }
        }
        let keywords = SettingsStore.shared.dynKeywordFilter
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !keywords.isEmpty {
            list = list.filter { item in
                !keywords.contains { item.text.localizedCaseInsensitiveContains($0) }
            }
        }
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

    /// 当前列表里出现过的 UP 主（去重、保持出现顺序），用于头像栏。
    private var followedAuthors: [(mid: Int, name: String, face: String)] {
        var seen = Set<Int>()
        var result: [(mid: Int, name: String, face: String)] = []
        for item in store.items where item.authorMid > 0 && !seen.contains(item.authorMid) {
            seen.insert(item.authorMid)
            result.append((item.authorMid, item.author, item.avatar))
            if result.count >= 12 { break }
        }
        return result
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
            HStack {
                Spacer(minLength: 0)
                NavigationLink(value: Route.search) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .hitArea44()
                .appGlass(.circle)
                .accessibilityLabel("搜索")
                .accessibilityIdentifier("top-search-button")
            }
            Text("动态")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.primary)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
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
            .animation(reduceMotion ? nil : MotionToken.ui, value: avatarCollapsed)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { _, offset in
            isScrolledAtTop = offset <= 2
            let now = Date()
            let settled = now.timeIntervalSince(lastAvatarToggle) > 0.25
            if offset <= 2 {
                if avatarCollapsed, settled {
                    lastAvatarToggle = now
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { avatarCollapsed = false }
                }
            } else if offset > lastScrollOffset + 8, offset > 24 {
                // 向下浏览（内容上移）：收起 UP 头像栏
                if !avatarCollapsed, settled {
                    lastAvatarToggle = now
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { avatarCollapsed = true }
                }
            } else if offset < lastScrollOffset - 8 {
                // 向上回滑（内容下移）：重新展开 UP 头像栏
                if avatarCollapsed, settled {
                    lastAvatarToggle = now
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { avatarCollapsed = false }
                }
            }
            lastScrollOffset = offset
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
                    guard let current = kinds.firstIndex(of: kind) else { return }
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
                        await store.refresh()
                        isPullRefreshing = false
                    }
                }
        )
        .overlay(alignment: .top) {
            VStack(spacing: 8) {
                fixedHeader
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
                    // 后台轮询发现新动态：提示用户主动刷新，不自动重载当前列表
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
                        .background(
                            Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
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
        // 本次启动周期内只加载一次；重复点击 Dock 不重新请求
        .task(id: AccountStore.shared.profile.mid) {
            store.resetIfAccountChanged(mid: AccountStore.shared.profile.mid)
            await store.loadIfNeeded()
        }
        // 列表更新后后台预取徽标与图片，切换分段时可直接整块显示
        .task(id: store.items.count) {
            guard !store.items.isEmpty else { return }
            await prefetch(store.items)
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
                .buttonStyle(.borderedProminent)
                .tint(SettingsStore.shared.accent.fillColor)
            }
            .frame(maxWidth: .infinity)
        } else if list.isEmpty {
            EmptyStateView(
                symbol: "flower",
                title: selectedAuthorMid == nil ? "这里还没有动态" : "这位 UP 主暂时没有符合条件的动态",
                message: selectedAuthorMid == nil ? "关注喜欢的 UP 主后，最新动态会出现在这里" : "点上方「全部」查看其他 UP 主的动态"
            )
            .frame(maxWidth: .infinity)
        } else {
            LazyVStack(alignment: .leading, spacing: 14) {
                ForEach(Array(list.enumerated()), id: \.element.id) { index, item in
                    dynamicCard(item)
                        // 距底部还剩 3 条时预取下一页，滑到接近底部时无感续载
                        .task(id: "\(item.id)-\(store.items.count)") {
                            if index >= list.count - 3 {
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

    // MARK: - 固定顶栏（滚动时不动，下方列表从顶栏背后穿过）

    private var fixedHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            topBar
                .frame(height: 48)
            if !avatarCollapsed {
                Text("动态")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.primary)
                    .padding(.leading, 4)
                    .frame(height: 41, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .transition(.opacity)
                avatarBar
                    .frame(height: avatarBarHeight)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .animation(reduceMotion ? nil : MotionToken.ui, value: avatarCollapsed)
        .background(
            LinearGradient(
                stops: [
                    .init(color: headerBaseColor.opacity(0.92), location: 0),
                    .init(color: headerBaseColor.opacity(0.72), location: 0.72),
                    .init(color: headerBaseColor.opacity(0), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
        )
    }

    private var headerBaseColor: Color {
        colorScheme == .dark
            ? Color.black
            : Color(red: 239.0 / 255.0, green: 239.0 / 255.0, blue: 244.0 / 255.0)
    }

    // MARK: - 顶部：玻璃胶囊分段 + 发布圆钮

    private var topBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                ForEach(DynamicItem.Kind.allCases) { item in
                    Button {
                        guard !isSwipingFeed else { return }
                        let from = DynamicItem.Kind.allCases.firstIndex(of: selectedKind) ?? 0
                        let to = DynamicItem.Kind.allCases.firstIndex(of: item) ?? 0
                        switchKind(to: item, forward: to > from)
                    } label: {
                        Text(item.rawValue)
                            .font(.subheadline.weight(selectedKind == item ? .semibold : .regular))
                            .foregroundStyle(selectedKind == item ? SettingsStore.shared.accent.color : Color.primary)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .background {
                                if selectedKind == item {
                                    Group {
                                        if reduceMotion {
                                            Capsule().fill(SelectionToken.fill(SettingsStore.shared.accent.fillColor))
                                        } else {
                                            Capsule()
                                                .fill(SelectionToken.fill(SettingsStore.shared.accent.fillColor))
                                                .matchedGeometryEffect(id: "followTab", in: tabNamespace)
                                        }
                                    }
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selectedKind == item ? .isSelected : [])
                }
            }
            .padding(4)
            .appGlass(.capsule, chrome: true)

            Spacer(minLength: 0)

            NavigationLink(value: Route.search) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 40, height: 40)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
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
    }

    /// 旧内容先快速退出；同时预取目标分段的徽标与图片，就绪后整块替换并从对侧飞入，
    /// 保证头像、昵称、等级、会员、文字、图片在同一帧一起出现，不会先后弹出。
    private func switchKind(to target: DynamicItem.Kind, forward: Bool) {
        switchTask?.cancel()
        guard target != kind || target != selectedKind else { return }
        swipeForward = forward
        if selectedKind != target {
            withAnimation(reduceMotion ? nil : MotionToken.selection) {
                selectedKind = target
            }
        }
        if reduceMotion {
            kind = target
            contentOpacity = 1
            contentOffset = 0
            return
        }
        let targetItems = items(for: target)
        withAnimation(.easeOut(duration: 0.08)) {
            contentOpacity = 0
            contentOffset = forward ? -24 : 24
        }
        switchTask = Task { @MainActor in
            // 退出动画（80ms）与预取并行；预取完成后确保退出动画已结束再替换内容
            await prefetch(targetItems)
            try? await Task.sleep(for: .milliseconds(80))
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

    // MARK: - 横向头像栏（全部 + 已关注 UP 头像；最新一位有未读时显示红点）

    private var avatarBar: some View {
        GeometryReader { geo in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 6) {
                Button {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { selectedAuthorMid = nil }
                } label: {
                    VStack(spacing: 4) {
                        ZStack {
                            Circle()
                                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                                .frame(width: 40, height: 40)
                            Image(systemName: "play.tv.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(SettingsStore.shared.accent.color)
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if selectedAuthorMid == nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(SettingsStore.shared.accent.color)
                                    .background(Circle().fill(.white))
                                    .offset(x: 1, y: 1)
                            }
                        }
                        Text("全部")
                            .font(.caption2.weight(selectedAuthorMid == nil ? .semibold : .regular))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    .frame(width: 46)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("全部动态")
                .accessibilityAddTraits(selectedAuthorMid == nil ? .isSelected : [])

                ForEach(followedAuthors, id: \.mid) { author in
                    Button {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) {
                            selectedAuthorMid = selectedAuthorMid == author.mid ? nil : author.mid
                        }
                    } label: {
                        VStack(spacing: 4) {
                            AsyncAvatar(url: author.face, size: 40)
                                .overlay(
                                    Circle().stroke(
                                        selectedAuthorMid == author.mid
                                            ? SettingsStore.shared.accent.color
                                            : Color.clear,
                                        lineWidth: 2
                                    )
                                )
                                .overlay(alignment: .topTrailing) {
                                    if AccountStore.shared.hasNewDynamics,
                                       followedAuthors.first?.mid == author.mid,
                                       selectedAuthorMid != author.mid {
                                        Circle()
                                            .fill(Color(uiColor: .systemRed))
                                            .frame(width: 7, height: 7)
                                            .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 1.2))
                                            .offset(x: 1, y: -1)
                                    }
                                }
                            Text(author.name)
                                .font(.caption2.weight(selectedAuthorMid == author.mid ? .semibold : .regular))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .frame(width: 46)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(author.name) 的动态")
                    .accessibilityAddTraits(selectedAuthorMid == author.mid ? .isSelected : [])
                }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                // 内容不足一屏时在胶囊内水平居中；超过一屏时可横向滚动
                .frame(minWidth: geo.size.width, alignment: .center)
            }
            // 滚动内容裁切在胶囊内，右侧不再溢出胶囊边缘
            .clipShape(Capsule())
            .appGlass(.capsule, chrome: true)
        }
    }

    // MARK: - 动态卡片（内容卡片用系统分组底色，不放逐卡片实时模糊，保证滚动帧率）

    private func dynamicCard(_ item: DynamicItem) -> some View {
        let following = followOverrides[item.authorMid] ?? item.followed
        let liked = likedIDs.contains(item.id)
        let shareURL = URL(string: "https://t.bilibili.com/\(item.id)")
        let cardShape = RoundedRectangle(cornerRadius: 24, style: .continuous)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                AsyncAvatar(url: item.avatar, size: 44)
                    .overlay(Circle().stroke(Color(uiColor: .separator), lineWidth: 0.8))
                    .task(id: item.authorMid) {
                        await AuthorBadgeStore.shared.load(mid: item.authorMid)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.author)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(SettingsStore.shared.accent.color)
                            .lineLimit(1)
                        if let badge = AuthorBadgeStore.shared.badge(for: item.authorMid) {
                            LevelBadge(level: badge.level, isVip: badge.isVip)
                        }
                    }
                    Text(item.timeText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if SettingsStore.shared.showFollowStatus && item.authorMid > 0 {
                    Button {
                        followConfirmation = PendingFollow(
                            mid: item.authorMid,
                            author: item.author,
                            willFollow: !following
                        )
                    } label: {
                        Text(following ? "已关注" : "+ 关注")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(following ? .secondary : SettingsStore.shared.accent.color)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .disabled(followBusy)
                }
            }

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
                        addToWatchLater(item)
                    } label: {
                        capsuleLabel(
                            symbol: watchLaterAdded.contains(item.id) ? "clock.fill" : "clock",
                            text: nil,
                            active: watchLaterAdded.contains(item.id)
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel(watchLaterAdded.contains(item.id) ? "已加入稍后再看" : "添加到稍后再看")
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
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: cardShape)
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
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .foregroundStyle(active ? Color.white : accent)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 40)
        .background(
            active ? AnyShapeStyle(accent) : AnyShapeStyle(Color(uiColor: .tertiarySystemFill)),
            in: Capsule()
        )
        .contentShape(Capsule())
    }

    private func addToWatchLater(_ item: DynamicItem) {
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后加入稍后再看"
            showNotice = true
            return
        }
        guard let video = item.video else {
            notice = "这条动态没有可加入稍后再看的视频"
            showNotice = true
            return
        }
        if watchLaterAdded.contains(item.id) { return }
        Task {
            let result = await BiliService.shared.addToWatchLater(aid: video.aid, bvid: video.bvid)
            if result.ok {
                watchLaterAdded.insert(item.id)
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
