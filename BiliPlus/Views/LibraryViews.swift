import SwiftUI

/// 未登录时的统一提示
struct SignInRequiredView: View {
    let message: String
    @State private var showLogin = false

    var body: some View {
        VStack(spacing: 14) {
            EmptyStateView(
                symbol: "person.crop.circle.badge.exclamationmark",
                title: "需要登录",
                message: message
            )
            Button("登录 / 注册") { showLogin = true }
                .buttonStyle(.glassProminent)
        }
        .frame(maxWidth: .infinity)
        .fullScreenCover(isPresented: $showLogin) {
            LoginView()
        }
    }
}

// MARK: - 稍后再看

/// 未登录态 Dock 页统一布局：动态与稍后再看共用，保证标题工具行与「需要登录」卡片/按钮中心 Y 完全一致
struct SignedOutTabView: View {
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Text(title)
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
            SignInRequiredView(message: message)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 104)
        .ignoresSafeArea(.container, edges: .bottom)
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct WatchLaterView: View {
    /// 自绘下拉刷新常量：阈值 64pt，松手刷新期间额外保持 56pt 顶留白容纳菊花
    fileprivate enum PullMetrics {
        static let threshold: CGFloat = 64
        static let holdExtra: CGFloat = 56
        static let baseTopPadding: CGFloat = 70
        static let indicatorSize: CGFloat = 28
    }

    /// 作为底部标签页嵌入时隐藏返回按钮，背景由 RootTabView 统一铺底
    var embeddedInTab: Bool = false
    @State private var videos: [Video] = []
    @State private var page = 1
    @State private var hasMore = false
    @State private var total = 0
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var loadGeneration = 0
    @State private var initialLoadFailed = false
    @State private var loadErrorToast: String?
    @State private var pullState = WatchLaterPullState()
    @State private var isPullRefreshing = false
    @State private var editing = false
    @State private var searchText = ""
    @State private var notice = ""
    @State private var showNotice = false
    @State private var showClearConfirm = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var keyword: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double: return [GridItem(.adaptive(minimum: 165), spacing: 12)]
        case .single, .compactSingle: return [GridItem(.flexible())]
        }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var sort: WatchSort = .defaultOrder
    @State private var showSearch = false
    @State private var gridMode = true

    enum WatchSort: String, CaseIterable, Identifiable {
        case defaultOrder = "默认顺序"
        case title = "按标题"
        case duration = "按时长"
        case views = "按播放量"
        var id: String { rawValue }
    }

    /// 排序只作用于当前已加载的结果；顺序由接口返回顺序决定。
    private var sortedVideos: [Video] {
        switch sort {
        case .defaultOrder: return videos
        case .title: return videos.sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
        case .duration: return videos.sorted { $0.duration > $1.duration }
        case .views: return videos.sorted { $0.stats.view > $1.stats.view }
        }
    }

    private var refColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double: return [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        case .single, .compactSingle: return [GridItem(.flexible())]
        }
    }

    var body: some View {
        Group {
            if embeddedInTab && !AccountStore.shared.isSignedIn && !DemoData.isScreenshotDemoMode {
                SignedOutTabView(title: "稍后再看", message: "登录后即可查看稍后再看列表")
            } else {
                signedInOrPushedContent
            }
        }
    }

    @ViewBuilder
    private var signedInOrPushedContent: some View {
        GeometryReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if showSearch && (AccountStore.shared.isSignedIn || DemoData.isScreenshotDemoMode) {
                    searchField
                }

                if !AccountStore.shared.isSignedIn && !DemoData.isScreenshotDemoMode {
                    Spacer(minLength: 0)
                    SignInRequiredView(message: "登录后即可查看稍后再看列表")
                        .frame(maxWidth: .infinity)
                    Spacer(minLength: 0)
                } else if isLoading && videos.isEmpty {
                    ProgressView("正在加载稍后再看…")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                } else if videos.isEmpty && initialLoadFailed {
                    VStack(spacing: 12) {
                        EmptyStateView(
                            symbol: "wifi.exclamationmark",
                            title: "稍后再看加载失败",
                            message: "网络异常或接口风控，请稍后重试"
                        )
                        Button {
                            Task { await load(reset: true) }
                        } label: {
                            Label("重试", systemImage: "arrow.clockwise")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(SettingsStore.shared.accent.fillColor)
                        .accessibilityIdentifier("watchlater-retry")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                } else if videos.isEmpty {
                    EmptyStateView(
                        symbol: "bookmark",
                        title: keyword.isEmpty ? "稍后再看是空的" : "没有匹配的视频",
                        message: keyword.isEmpty ? "在视频播放页点击更多菜单加入稍后再看" : "换个关键词再试"
                    )
                    .padding(.top, 50)
                    if hasMore {
                        loadMoreButton
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
                    }
                } else {
                    if !gridMode {
                        LazyVStack(spacing: 10) {
                            ForEach(sortedVideos) { video in
                                HStack(spacing: 8) {
                                    watchLaterRow(video)
                                    Button(role: .destructive) {
                                        delete(video)
                                    } label: {
                                        Image(systemName: "trash.circle.fill")
                                            .font(.title3)
                                            .frame(width: 44, height: 44)
                                    }
                                    .buttonStyle(PressableButtonStyle())
                                    .appGlass(.circle)
                                    .accessibilityLabel("从稍后再看移除 \(video.title)")
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    } else {
                        LazyVGrid(columns: refColumns, spacing: 12) {
                            ForEach(sortedVideos) { video in
                                VideoCard(video: video, onRemoveFromWatchLater: { delete(video) })
                                    .accessibilityIdentifier("watchlater-item-\(video.bvid)")
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    if hasMore {
                        loadMoreButton
                            .frame(maxWidth: .infinity)
                            .padding(.top, 4)
                            .padding(.bottom, 24)
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.frame(in: .global).minY
            } action: { _, newValue in
                pullState.firstContentTopGlobal = newValue
            }
            .padding(.horizontal, 14)
            .padding(.top, PullMetrics.baseTopPadding + (isPullRefreshing ? PullMetrics.holdExtra : 0))
            .padding(.bottom, 104)
            .frame(minHeight: proxy.size.height, alignment: .top)
            .background {
                WatchLaterPullAnchor(pullState: pullState) {
                    startPullRefresh()
                }
            }
        }
        .coordinateSpace(name: "watchLaterOverlay")
        .glassToast($loadErrorToast, bottomPadding: 108)
        // 顶栏悬浮在列表之上：内容可滚动穿过顶栏与状态栏，标题与右上角按钮固定不动
        .overlay(alignment: .top) {
            topBar
                .accessibilityIdentifier("watchlater-topbar")
                .accessibilityElement(children: .contain)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .global).maxY
                } action: { _, newValue in
                    pullState.topBarBottomGlobal = newValue
                }
                .padding(.horizontal, 14)
                .padding(.top, 4)
                .padding(.bottom, 8)
                .background {
                    // 顶栏吸边玻璃（原生 scroll edge effect 同款），内容从标题与工具胶囊背后模糊穿过
                    GlassBarBackground(edge: .top, fadeRatio: 0.35)
                        .ignoresSafeArea(edges: .top)
                        .allowsHitTesting(false)
                }
        }
        .overlay {
            WatchLaterPullIndicator(
                pullState: pullState,
                isRefreshing: isPullRefreshing
            )
        }

        .animation(reduceMotion ? nil : MotionToken.ui, value: isPullRefreshing)
        .onDisappear { isPullRefreshing = false }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .background {
            if !embeddedInTab {
                WallpaperBackground()
            }
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
        .alert("确认删除全部视频？", isPresented: $showClearConfirm) {
            Button("删除全部", role: .destructive) { clearAll() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将调用 B 站接口清空稍后再看列表中的全部视频，无法撤销。")
        }
        // 搜索词变化（含首次出现）时防抖 350ms 后按关键词从第 1 页重新加载
        .task(id: searchText) {
            if DemoData.isScreenshotDemoMode {
                videos = DemoData.screenshotVideos
                total = 128
                isLoading = false
                isLoadingMore = false
                hasMore = false
                return
            }
            if !keyword.isEmpty {
                try? await Task.sleep(for: .milliseconds(350))
            }
            guard !Task.isCancelled else { return }
            await load(reset: true)
        }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    // MARK: - 顶部工具（标题与右上角玻璃胶囊工具条同一行居中对齐）

    private var topBar: some View {
        HStack(spacing: 10) {
            if !embeddedInTab {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
                .hitArea44()
                .appGlass(.circle, chrome: true)
                .accessibilityLabel("返回")
            }

            Text("稍后再看")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 4)

            // 右上工具与动态页/首页右上角按钮同款：圆形玻璃底 + PressableButtonStyle 按压反馈 + 44pt 命中区
            HStack(spacing: 8) {
                Menu {
                    ForEach(WatchSort.allCases) { option in
                        Button {
                            sort = option
                        } label: {
                            if sort == option {
                                Label(option.rawValue, systemImage: "checkmark")
                            } else {
                                Text(option.rawValue)
                            }
                        }
                    }
                    Divider()
                    Button {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { showSearch.toggle() }
                    } label: {
                        Label(showSearch ? "收起搜索" : "按关键词筛选", systemImage: "magnifyingglass")
                    }
                } label: {
                    toolIcon("line.3.horizontal.decrease.circle")
                        .foregroundStyle(Color.primary)
                        .appGlass(.circle, chrome: true)
                        .hitArea44()
                }
                .frame(width: 44, height: 44)
                .accessibilityLabel("排序与筛选")

                Button {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { gridMode.toggle() }
                } label: {
                    toolIcon(gridMode ? "list.bullet" : "square.grid.2x2")
                        .foregroundStyle(Color.primary)
                        .appGlass(.circle, chrome: true)
                        .hitArea44()
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel(gridMode ? "切换为列表视图" : "切换为网格视图")

                Button(role: .destructive) {
                    showClearConfirm = true
                } label: {
                    toolIcon("trash")
                        .foregroundStyle(Color.red)
                        .appGlass(.circle, chrome: true)
                        .hitArea44()
                        .opacity(canClearWatchLater ? 1 : 0.45)
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(!canClearWatchLater)
                .accessibilityLabel("清空稍后再看")
            }
        }
        .frame(minHeight: 46)
    }

    private var canClearWatchLater: Bool {
        AccountStore.shared.isSignedIn && !videos.isEmpty
    }

    private func toolIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .semibold))
            .frame(width: 40, height: 40)
            .contentShape(Circle())
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            TextField("搜索稍后再看", text: $searchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜索词")
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .glassField(.capsule)
    }

    private var loadMoreButton: some View {
        Button {
            Task { await load(reset: false) }
        } label: {
            HStack(spacing: 6) {
                if isLoadingMore { ProgressView().controlSize(.small) }
                Text(isLoadingMore ? "加载中…" : "加载更多")
                    .font(.caption.weight(.medium))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
        .buttonStyle(PressableButtonStyle())
        .liquidGlassButton(.capsule, insetY: 4)
        .disabled(isLoadingMore)
    }

    @ViewBuilder
    private func watchLaterRow(_ video: Video) -> some View {
        HStack(spacing: 12) {
            CoverImage(url: video.coverURL, cornerRadius: 10, progress: VideoWatchProgress.fraction(for: video))
                .frame(width: 118, height: 70)
            VStack(alignment: .leading, spacing: 6) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(video.uploader.name)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                Text(video.durationLabel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GlassCardSurface(shape: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .appSurfaceBorder(cornerRadius: 18)
    }

    @MainActor
    private func startPullRefresh() {
        guard !isPullRefreshing else { return }
        isPullRefreshing = true
        Task { @MainActor in
            defer { isPullRefreshing = false }
            await load(reset: true)
        }
    }

    @MainActor
    private func load(reset: Bool) async {
        guard AccountStore.shared.isSignedIn else {
            isLoading = false
            isLoadingMore = false
            return
        }
        if reset {
            loadGeneration += 1
            isLoading = true
            isLoadingMore = false
        } else {
            guard hasMore, !isLoadingMore, !isLoading else { return }
            isLoadingMore = true
        }
        let generation = loadGeneration
        defer {
            if generation == loadGeneration {
                isLoading = false
                isLoadingMore = false
            }
        }
        let requestedKeyword = keyword
        let targetPage = reset ? 1 : page + 1
        let result = await BiliService.shared.watchLaterPage(page: targetPage, keyword: requestedKeyword)
        // 丢弃过期响应：已取消、已有更新的刷新代次，或等待期间搜索词已变化
        guard !Task.isCancelled, generation == loadGeneration, requestedKeyword == keyword else { return }
        if result.failed {
            NSLog("%@", "[WatchLater] load failed reset=\(reset) page=\(targetPage) keyword=\(requestedKeyword)")
            // 失败绝不覆盖已有 videos/page/hasMore；仅首次无数据时进入可重试失败态
            if videos.isEmpty { initialLoadFailed = true }
            loadErrorToast = reset ? "刷新失败，已保留当前列表" : "加载失败，请稍后重试"
            return
        }
        initialLoadFailed = false
        page = targetPage
        hasMore = result.hasMore
        total = result.total
        if reset {
            videos = result.videos
        } else {
            let existing = Set(videos.map(\.id))
            videos.append(contentsOf: result.videos.filter { !existing.contains($0.id) })
        }
    }

    private func delete(_ video: Video) {
        Task {
            let result = await BiliService.shared.removeFromWatchLater(aid: video.aid)
            if result.ok {
                await MainActor.run {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) {
                        videos.removeAll { $0.id == video.id }
                        total = max(0, total - 1)
                        if videos.isEmpty { editing = false }
                    }
                }
                if videos.isEmpty && hasMore {
                    await load(reset: true)
                }
            } else {
                await MainActor.run {
                    notice = result.message
                    showNotice = true
                }
            }
        }
    }

    private func clearAll() {
        Task {
            let result = await BiliService.shared.clearWatchLater()
            if result.ok {
                await MainActor.run {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) {
                        videos.removeAll()
                        total = 0
                        hasMore = false
                        page = 1
                        editing = false
                    }
                }
            }
            await MainActor.run {
                notice = result.message
                showNotice = true
            }
        }
    }
}

// MARK: - 收藏夹列表

struct FavoritesView: View {
    @State private var folders: [FavoriteFolder] = []
    @State private var isLoading = true
    @State private var editing = false
    @State private var selected: Set<Int> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showCreate = false
    @State private var newFolderTitle = ""
    @State private var notice = ""
    @State private var showNotice = false

    var body: some View {
        ScrollView {
            if !AccountStore.shared.isSignedIn {
                SignInRequiredView(message: "登录后即可查看收藏夹")
                    .padding(.top, 30)
            } else if isLoading && folders.isEmpty {
                ProgressView("正在加载收藏夹…")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
            } else if folders.isEmpty {
                EmptyStateView(
                    symbol: "star",
                    title: "暂无收藏夹",
                    message: "在 B 站收藏视频后会显示在这里"
                )
                .padding(.top, 50)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(folders) { folder in
                        NavigationLink(value: Route.favoriteFolder(id: folder.id, title: folder.title)) {
                            GlassCard(cornerRadius: 18) {
                                HStack(spacing: 12) {
                                    CoverImage(url: folder.coverURL, cornerRadius: 10)
                                        .frame(width: 96, height: 60)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(folder.title)
                                            .font(.subheadline.weight(.semibold))
                                            .multilineTextAlignment(.leading)
                                            .lineLimit(nil)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Text("\(folder.mediaCount) 个视频")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if editing {
                                        Image(systemName: selected.contains(folder.id)
                                              ? "checkmark.circle.fill" : "circle")
                                            .font(.title3)
                                            .foregroundStyle(selected.contains(folder.id)
                                                              ? SettingsStore.shared.accent.color : .secondary)
                                    } else {
                                        Image(systemName: "chevron.right")
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(10)
                            }
                        }
                        .buttonStyle(PressableButtonStyle())
                        .disabled(editing)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            guard editing else { return }
                            if selected.contains(folder.id) {
                                selected.remove(folder.id)
                            } else {
                                selected.insert(folder.id)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .background(WallpaperBackground())
        .navigationTitle("我的收藏")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 10) {
                    Button {
                        showCreate = true
                    } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    if !folders.isEmpty {
                        Button(editing ? "完成" : "编辑") {
                            withAnimation(reduceMotion ? nil : MotionToken.ui) { editing.toggle() }
                            selected.removeAll()
                        }
                    }
                }
            }
            ToolbarItem(placement: .bottomBar) {
                if editing {
                    Button(role: .destructive) {
                        let ids = Array(selected)
                        selected.removeAll()
                        Task {
                            let result = await BiliService.shared.deleteFavoriteFolders(ids: ids)
                            await MainActor.run {
                                notice = result.message
                                showNotice = true
                            }
                            await load()
                        }
                    } label: {
                        Label("删除选中", systemImage: "trash")
                            .foregroundStyle(.red)
                    }
                    .disabled(selected.isEmpty)
                }
            }
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
        .sheet(isPresented: $showCreate) {
            favoriteCreateSheet
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private var favoriteCreateSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("收藏夹名称")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("请输入名称", text: $newFolderTitle)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .glassField(.rounded)
                Spacer()
            }
            .padding(18)
            .background(WallpaperBackground())
            .navigationTitle("新建收藏夹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { showCreate = false }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("创建") {
                        let title = newFolderTitle
                        newFolderTitle = ""
                        showCreate = false
                        Task {
                            let result = await BiliService.shared.createFavoriteFolder(title: title)
                            await MainActor.run {
                                notice = result.message
                                showNotice = true
                            }
                            await load()
                        }
                    }
                    .disabled(newFolderTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }

    @MainActor
    private func load() async {
        guard AccountStore.shared.isSignedIn else {
            isLoading = false
            return
        }
        isLoading = true
        defer { isLoading = false }
        if AccountStore.shared.profile.mid == 0 {
            await AccountStore.shared.refreshProfile()
        }
        folders = await BiliService.shared.favoriteFolders(mid: AccountStore.shared.profile.mid)
    }
}

// MARK: - 收藏夹视频

struct FavoriteVideosView: View {
    let mediaID: Int
    let title: String

    @State private var videos: [Video] = []
    @State private var page = 1
    @State private var hasMore = false
    @State private var total = 0
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var order: FavOrder = .mtime
    @State private var searchText = ""
    @State private var editing = false
    @State private var selected: Set<String> = []
    @State private var transferMode: FavTransferMode = .move
    @State private var showFolderPicker = false
    @State private var folders: [FavoriteFolder] = []
    @State private var isLoadingFolders = false
    @State private var isTransferring = false
    @State private var notice = ""
    @State private var showNotice = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var keyword: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var targetFolders: [FavoriteFolder] {
        folders.filter { $0.id != mediaID }
    }

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double: return [GridItem(.adaptive(minimum: 165), spacing: 12)]
        case .single, .compactSingle: return [GridItem(.flexible())]
        }
    }

    var body: some View {
        ScrollView {
            if isLoading && videos.isEmpty {
                ProgressView("正在加载收藏内容…")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
            } else if videos.isEmpty {
                EmptyStateView(
                    symbol: "star",
                    title: keyword.isEmpty ? "收藏夹为空" : "没有匹配的视频",
                    message: keyword.isEmpty ? "这个收藏夹里还没有视频" : "换个关键词或排序方式再试"
                )
                .padding(.top, 50)
                if hasMore {
                    loadMoreButton
                        .padding(.top, 12)
                }
            } else {
                if editing {
                    LazyVStack(spacing: 10) {
                        ForEach(videos) { video in
                            Button {
                                toggleSelection(video)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: selected.contains(video.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(selected.contains(video.id)
                                                          ? SettingsStore.shared.accent.color : .secondary)
                                    favoriteRow(video)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(video.title)
                            .accessibilityAddTraits(selected.contains(video.id) ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                } else {
                    LazyVGrid(columns: gridColumns, spacing: 14) {
                        ForEach(videos) { video in
                            VideoCard(video: video)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }

                if hasMore {
                    loadMoreButton
                        .padding(.top, 4)
                        .padding(.bottom, 24)
                }
            }
        }
        .background(WallpaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "搜索收藏夹内视频")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 12) {
                    Menu {
                        Picker("排序方式", selection: $order) {
                            ForEach(FavOrder.allCases) { option in
                                Text(option.title).tag(option)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("排序方式：\(order.title)")

                    if !videos.isEmpty {
                        Button(editing ? "完成" : "编辑") {
                            withAnimation(reduceMotion ? nil : MotionToken.ui) {
                                editing.toggle()
                                selected.removeAll()
                            }
                        }
                    }
                }
            }
            ToolbarItem(placement: .bottomBar) {
                if editing {
                    HStack(spacing: 20) {
                        Button {
                            openFolderPicker(mode: .move)
                        } label: {
                            Label("移动到…", systemImage: "folder")
                        }
                        .disabled(selected.isEmpty || isTransferring)
                        Button {
                            openFolderPicker(mode: .copy)
                        } label: {
                            Label("复制到…", systemImage: "doc.on.doc")
                        }
                        .disabled(selected.isEmpty || isTransferring)
                    }
                }
            }
        }
        .onChange(of: order) { _, _ in
            Task { await load(reset: true) }
        }
        .task(id: searchText) {
            if !keyword.isEmpty {
                try? await Task.sleep(for: .milliseconds(350))
            }
            guard !Task.isCancelled else { return }
            await load(reset: true)
        }
        .refreshable { await load(reset: true) }
        .sheet(isPresented: $showFolderPicker) {
            folderPickerSheet
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
    }

    private var loadMoreButton: some View {
        Button {
            Task { await load(reset: false) }
        } label: {
            HStack(spacing: 6) {
                if isLoadingMore { ProgressView().controlSize(.small) }
                Text(isLoadingMore ? "加载中…" : "加载更多")
                    .font(.caption.weight(.medium))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
        .buttonStyle(PressableButtonStyle())
        .liquidGlassButton(.capsule, insetY: 4)
        .disabled(isLoadingMore)
    }

    @ViewBuilder
    private func favoriteRow(_ video: Video) -> some View {
        HStack(spacing: 12) {
            CoverImage(url: video.coverURL, cornerRadius: 10, progress: VideoWatchProgress.fraction(for: video))
                .frame(width: 118, height: 70)
            VStack(alignment: .leading, spacing: 6) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(video.uploader.name)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                Text(video.durationLabel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GlassCardSurface(shape: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .appSurfaceBorder(cornerRadius: 18)
    }

    private func toggleSelection(_ video: Video) {
        if selected.contains(video.id) {
            selected.remove(video.id)
        } else {
            selected.insert(video.id)
        }
    }

    private func openFolderPicker(mode: FavTransferMode) {
        transferMode = mode
        showFolderPicker = true
        isLoadingFolders = true
        Task {
            if AccountStore.shared.profile.mid == 0 {
                await AccountStore.shared.refreshProfile()
            }
            let list = await BiliService.shared.favoriteFolders(mid: AccountStore.shared.profile.mid)
            await MainActor.run {
                folders = list
                isLoadingFolders = false
            }
        }
    }

    @ViewBuilder
    private var folderPickerSheet: some View {
        NavigationStack {
            Group {
                if isLoadingFolders {
                    ProgressView("正在加载收藏夹…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if targetFolders.isEmpty {
                    EmptyStateView(
                        symbol: "folder",
                        title: "没有其他收藏夹",
                        message: "请先在「我的收藏」中新建一个收藏夹"
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(targetFolders) { folder in
                        Button {
                            Task { await performTransfer(to: folder) }
                        } label: {
                            HStack(spacing: 12) {
                                CoverImage(url: folder.coverURL, cornerRadius: 8)
                                    .frame(width: 72, height: 46)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(folder.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .multilineTextAlignment(.center)
                                        .lineLimit(nil)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text("\(folder.mediaCount) 个视频")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if isTransferring {
                                    ProgressView().controlSize(.small)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(isTransferring)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("\(transferMode.title)到收藏夹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { showFolderPicker = false }
                        .disabled(isTransferring)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    @MainActor
    private func performTransfer(to folder: FavoriteFolder) async {
        let aids = videos.filter { selected.contains($0.id) }.map(\.aid).filter { $0 > 0 }
        guard !aids.isEmpty else {
            notice = "选中的视频缺少 aid，无法操作"
            showNotice = true
            return
        }
        isTransferring = true
        let mode = transferMode
        let result = await BiliService.shared.transferFavoriteVideos(
            aids: aids,
            from: mediaID,
            to: folder.id,
            mode: mode
        )
        isTransferring = false
        showFolderPicker = false
        notice = result.message
        showNotice = true
        if result.ok {
            selected.removeAll()
            editing = false
            await load(reset: true)
        }
    }

    @MainActor
    private func load(reset: Bool) async {
        if reset {
            page = 1
            isLoading = true
            isLoadingMore = false
        } else {
            guard hasMore, !isLoadingMore else { return }
            isLoadingMore = true
        }
        defer {
            isLoading = false
            isLoadingMore = false
        }
        let requestedKeyword = keyword
        let requestedOrder = order
        let targetPage = reset ? 1 : page + 1
        let result = await BiliService.shared.favoriteVideos(
            mediaID: mediaID,
            page: targetPage,
            order: requestedOrder,
            keyword: requestedKeyword
        )
        // 丢弃过期响应：等待期间搜索词或排序方式已变化
        guard requestedKeyword == keyword, requestedOrder == order else { return }
        page = targetPage
        hasMore = result.hasMore
        total = result.total
        if reset {
            videos = result.videos
        } else {
            let existing = Set(videos.map(\.id))
            videos.append(contentsOf: result.videos.filter { !existing.contains($0.id) })
        }
    }
}


// MARK: - 稍后再看自绘下拉刷新（菊花居中于顶栏与首张卡片之间的空白区）

@MainActor
@Observable
private final class WatchLaterPullState {
    var pullOffset: CGFloat = 0
    /// 以下两个均为屏幕全局坐标，仅在指示器子视图 body 中读取，避免列表整页随下拉重算
    var topBarBottomGlobal: CGFloat = 0
    var firstContentTopGlobal: CGFloat = 0
}

private struct WatchLaterPullIndicator: View {
    let pullState: WatchLaterPullState
    let isRefreshing: Bool

    @ViewBuilder
    var body: some View {
        let pull = pullState.pullOffset
        let topBarBottom = pullState.topBarBottomGlobal
        let firstTop = pullState.firstContentTopGlobal
        let visible = (isRefreshing || pull >= 14) && topBarBottom > 0 && firstTop > topBarBottom + 8
        if visible {
            GeometryReader { geo in
                let g = geo.frame(in: .global)
                // 直接用全局坐标计算「顶栏下边缘 → 当前首项内容顶边」空白区中点，再换算到本地坐标
                let centerY = (topBarBottom + firstTop) * 0.5 - g.minY
                ProgressView()
                    .progressViewStyle(.circular)
                    .controlSize(.regular)
                    .tint(Color.primary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("正在刷新稍后再看")
                    .accessibilityIdentifier("watchlater-pull-spinner")
                    .position(x: g.size.width * 0.5, y: centerY)
            }
            .allowsHitTesting(false)
        }
    }
}

/// 挂在稍后再看 ScrollView 内部的下拉观察锚点：直接轮询系统 pan 状态，不依赖自建手势回调或 KVO 时机
private struct WatchLaterPullAnchor: UIViewRepresentable {
    let pullState: WatchLaterPullState
    let onRefresh: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(pullState: pullState, onRefresh: onRefresh) }

    func makeUIView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.isUserInteractionEnabled = false
        view.onMoveToWindow = { [weak coordinator = context.coordinator] anchor in
            coordinator?.attach(from: anchor)
        }
        return view
    }

    func updateUIView(_ uiView: AnchorView, context: Context) {
        context.coordinator.onRefresh = onRefresh
        context.coordinator.pullState = pullState
        context.coordinator.attach(from: uiView)
    }

    static func dismantleUIView(_ uiView: AnchorView, coordinator: Coordinator) {
        // 只停止属于本实例的 timer（若已被新实例接管，关联对象上的 timer 不属于本实例则保留）
        coordinator.detachIfOwner()
    }

    final class Box { weak var coord: Coordinator? }

    @MainActor
    final class Coordinator {
        var pullState: WatchLaterPullState
        var onRefresh: () -> Void
        private weak var installedView: UIView?
        private weak var scrollView: UIScrollView?
        private var timer: Timer?
        private var baseTopInset: CGFloat = 0
        private var pullOffset: CGFloat = 0
        private var fingerWasDown = false
        private static var assocKey: UInt8 = 0

        init(pullState: WatchLaterPullState, onRefresh: @escaping () -> Void) {
            self.pullState = pullState
            self.onRefresh = onRefresh
        }

        func attach(from view: UIView) {
            guard installedView == nil else { return }
            DispatchQueue.main.async { [weak self, weak view] in
                guard let self else { return }
                guard let view, view.window != nil else {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self, weak view] in
                        if let view { self?.attach(from: view) }
                    }
                    return
                }
                guard self.installedView == nil else { return }
                var candidate: UIView? = view.superview
                var scroll: UIScrollView?
                while let current = candidate {
                    if let found = current as? UIScrollView { scroll = found; break }
                    candidate = current.superview
                }
                guard let scroll else { return }
                // 若同一 ScrollView 已挂旧协调器（SwiftUI 瞬时重建 AnchorView），先停掉旧 timer 再接管
                if let box = objc_getAssociatedObject(scroll, &Coordinator.assocKey) as? Box, let old = box.coord {
                    old.timer?.invalidate()
                    old.timer = nil
                    old.installedView = nil
                }
                let box = Box()
                box.coord = self
                objc_setAssociatedObject(scroll, &Coordinator.assocKey, box, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)

                scroll.alwaysBounceVertical = true
                self.scrollView = scroll
                self.installedView = scroll
                self.baseTopInset = scroll.adjustedContentInset.top
                let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.tick() }
                }
                RunLoop.main.add(t, forMode: .common)
                self.timer = t
            }
        }

        func detachIfOwner() {
            if let sv = scrollView,
               let box = objc_getAssociatedObject(sv, &Coordinator.assocKey) as? Box,
               box.coord === self {
                objc_setAssociatedObject(sv, &Coordinator.assocKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            }
            timer?.invalidate()
            timer = nil
            installedView = nil
            scrollView = nil
        }

        private func tick() {
            guard let scroll = scrollView, scroll.window != nil else { return }
            let sysPan = scroll.panGestureRecognizer
            let panActive = sysPan.state == .began || sysPan.state == .changed

            if pullOffset <= 0, !panActive {
                baseTopInset = scroll.adjustedContentInset.top
            }
            let y = scroll.contentOffset.y + baseTopInset
            let t = sysPan.translation(in: scroll)
            let verticalPull = panActive ? (t.y > 0 && t.y > abs(t.x)) : false

            if panActive {
                if verticalPull && y < -2 {
                    fingerWasDown = true
                    let pull = min(-y, WatchLaterView.PullMetrics.threshold + 44)
                    if abs(pull - pullOffset) > 0.2 {
                        pullOffset = pull
                        pullState.pullOffset = pull
                    }
                } else if fingerWasDown {
                    fingerWasDown = false
                    pullOffset = 0
                    pullState.pullOffset = 0
                }
            } else if fingerWasDown {
                // 松手只消费一次：先读旧 pullOffset 判阈值再清零，后续 tick 因 fingerWasDown=false 不会重复触发
                let shouldRefresh = pullOffset >= WatchLaterView.PullMetrics.threshold
                fingerWasDown = false
                pullOffset = 0
                pullState.pullOffset = 0
                if shouldRefresh { onRefresh() }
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
