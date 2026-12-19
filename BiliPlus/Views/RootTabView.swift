import SwiftUI

enum AppTab: Int, Identifiable, CaseIterable {
    case home, follow, category, mine, search

    static var allCases: [AppTab] { [.home, .follow, .category, .mine] }
    static var allKeys: [String] { allCases.map(\.key) }

    var id: Int { rawValue }
    var key: String { String(rawValue) }
    var title: String {
        switch self {
        case .home: return "首页"
        case .follow: return "关注"
        case .category: return "分区"
        case .mine: return "我的"
        case .search: return "搜索"
        }
    }
    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .follow: return "person.2.fill"
        case .category: return "square.grid.2x2.fill"
        case .mine: return "person.crop.circle.fill"
        case .search: return "magnifyingglass"
        }
    }
}

struct RootTabView: View {
    @State private var selection: AppTab = .home
    @State private var path = NavigationPath()

    init() {
        let args = ProcessInfo.processInfo.arguments
        var initialSelection: AppTab = .home
        var initialPath = NavigationPath()
        if args.contains("--screenshot-settings") {
            initialPath.append(Route.settings)
        } else if args.contains("--screenshot-video") {
            initialPath.append(Route.video(DemoData.videos[0]))
        } else if args.contains("--screenshot-follow") {
            initialSelection = .follow
        } else if args.contains("--screenshot-profile") {
            initialSelection = .mine
        } else if args.contains("--screenshot-search") {
            initialSelection = .search
        } else if args.contains("--screenshot-category") {
            initialSelection = .category
        }
        _selection = State(initialValue: initialSelection)
        _path = State(initialValue: initialPath)
    }

    /// 只展示设置里开启的标签
    private var visibleTabs: [AppTab] {
        let tabs = AppTab.allCases.filter { SettingsStore.shared.isTabEnabled($0) }
        return tabs.isEmpty ? [.home] : tabs
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        tabRoot(for: tab)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let video = PlayerStore.shared.current, PlayerStore.shared.isMini {
                    MiniPlayerBar(video: video) {
                        PlayerStore.shared.expand()
                        path.append(Route.video(video))
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }
            }
    }

    @ViewBuilder
    private func tabRoot(for tab: AppTab) -> some View {
        switch tab {
        case .home: HomeView()
        case .follow: FollowView()
        case .category: CategoryView()
        case .mine: ProfileView()
        case .search: SearchView()
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            TabView(selection: $selection) {
                if SettingsStore.shared.isTabEnabled(.home) {
                    Tab(value: AppTab.home) {
                        tabContent(for: .home)
                    } label: {
                        Label(AppTab.home.title, systemImage: AppTab.home.symbol)
                    }
                }
                if SettingsStore.shared.isTabEnabled(.follow) {
                    Tab(value: AppTab.follow) {
                        tabContent(for: .follow)
                    } label: {
                        Label(AppTab.follow.title, systemImage: AppTab.follow.symbol)
                    }
                }
                if SettingsStore.shared.isTabEnabled(.category) {
                    Tab(value: AppTab.category) {
                        tabContent(for: .category)
                    } label: {
                        Label(AppTab.category.title, systemImage: AppTab.category.symbol)
                    }
                }
                if SettingsStore.shared.isTabEnabled(.mine) {
                    Tab(value: AppTab.mine) {
                        tabContent(for: .mine)
                    } label: {
                        Label(AppTab.mine.title, systemImage: AppTab.mine.symbol)
                    }
                }
                Tab(value: AppTab.search, role: .search) {
                    tabContent(for: .search)
                } label: {
                    Label(AppTab.search.title, systemImage: AppTab.search.symbol)
                }
            }
            .tint(SettingsStore.shared.accent.color)
            .navigationDestination(for: Route.self) { route in
                destination(for: route)
            }
        }
        .onChange(of: SettingsStore.shared.enabledTabs) { _, _ in
            // 关闭当前所在标签时自动回到第一个仍然开启的标签
            if selection != .search, !visibleTabs.contains(selection) {
                selection = visibleTabs[0]
            }
        }
        .preferredColorScheme(SettingsStore.shared.appearance.colorScheme)
        .dynamicTypeSize(SettingsStore.shared.dynamicTypeSize)
        .tint(SettingsStore.shared.accent.color)
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .video(let video):
            VideoDetailView(video: video)
        case .search:
            SearchView()
        case .settings:
            SettingsView()
        case .downloads:
            DownloadsView()
        case .live(let room):
            LiveRoomView(room: room)
        case .category(let category):
            CategoryDetailView(category: category)
        case .user(let uploader):
            UserProfileView(uploader: uploader)
        case .history:
            HistoryView()
        case .watchLater:
            WatchLaterView()
        case .favorites:
            FavoritesView()
        case .favoriteFolder(let id, let title):
            FavoriteVideosView(mediaID: id, title: title)
        case .bangumi(let item):
            BangumiDetailView(item: item)
        case .messages:
            MessagesView()
        }
    }
}

// MARK: - 悬浮迷你播放器

private struct MiniPlayerBar: View {
    let video: Video
    let expand: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: video.coverURL, cornerRadius: 8)
                .frame(width: 52, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(video.uploader.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Button {
                PlayerStore.shared.toggle()
            } label: {
                Image(systemName: PlayerStore.shared.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PlayerStore.shared.isPlaying ? "暂停" : "播放")

            Button {
                PlayerStore.shared.close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 32, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭迷你播放器")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            .ultraThinMaterial,
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.22), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .contentShape(Rectangle())
        .onTapGesture(perform: expand)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

// MARK: - UP 主空间 / 收藏类简单页面

struct UserProfileView: View {
    let uploader: Uploader

    @State private var profile: UploaderProfile?
    @State private var videos: [Video] = []
    @State private var page = 1
    @State private var hasMore = false
    @State private var total = 0
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var followed = false
    @State private var followBusy = false
    @State private var notice = ""
    @State private var showNotice = false

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double: return [GridItem(.flexible()), GridItem(.flexible())]
        case .single, .compactSingle: return [GridItem(.flexible())]
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header

                if isLoading && videos.isEmpty {
                    ProgressView("正在加载投稿…")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 50)
                } else if videos.isEmpty {
                    EmptyStateView(
                        symbol: "video.slash",
                        title: "暂无投稿",
                        message: "这个 UP 主还没有公开视频"
                    )
                    .padding(.top, 30)
                } else {
                    LazyVGrid(columns: gridColumns, spacing: 14) {
                        ForEach(videos) { video in
                            VideoCard(video: video)
                        }
                    }

                    if hasMore {
                        Button {
                            Task { await loadMore() }
                        } label: {
                            HStack(spacing: 6) {
                                if isLoadingMore { ProgressView().controlSize(.small) }
                                Text(isLoadingMore ? "加载中…" : "加载更多投稿")
                                    .font(.caption.weight(.medium))
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.glass)
                        .disabled(isLoadingMore)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(WallpaperBackground())
        .navigationTitle(displayName)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: uploader.id) { await load(reset: true) }
        .refreshable { await load(reset: true) }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
    }

    private var displayName: String {
        profile?.name ?? uploader.name
    }

    private var header: some View {
        GlassCard(cornerRadius: 20) {
            VStack(spacing: 12) {
                HStack(spacing: 14) {
                    AsyncAvatar(url: profile?.face ?? uploader.face, size: 68)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayName)
                            .font(.title3.bold())
                            .lineLimit(1)
                        HStack(spacing: 6) {
                            if let level = profile?.level, level > 0 {
                                PillLabel("LV\(level)", symbol: "diamond.fill")
                            }
                            if let p = profile, p.mid > 0 {
                                PillLabel("UID \(p.mid)")
                            }
                        }
                    }
                    Spacer(minLength: 4)
                    if uploader.id > 0 {
                        Button {
                            toggleFollow()
                        } label: {
                            Text(followed ? "已关注" : "+ 关注")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(followed ? .secondary : .primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .appGlass(.capsule)
                        .disabled(followBusy)
                    }
                }

                if let sign = profile?.sign, !sign.isEmpty {
                    Text(sign)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(3)
                }

                if let p = profile, p.mid > 0 {
                    HStack {
                        stat("投稿", "\(total)")
                        stat("粉丝", compactNumber(p.follower))
                        stat("关注", compactNumber(p.following))
                    }
                }
            }
            .padding(16)
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    @MainActor
    private func load(reset: Bool) async {
        if uploader.id <= 0 || uploader.name.isEmpty {
            profile = UploaderProfile(
                mid: uploader.id, name: uploader.name, face: uploader.face,
                sign: "", level: 0, follower: 0, following: 0
            )
            videos = DemoData.videos.filter { $0.uploader.name == uploader.name }
            total = videos.count
            hasMore = false
            isLoading = false
            return
        }

        if reset {
            page = 1
            isLoading = true
            videos = []
        } else {
            isLoadingMore = true
        }
        defer {
            isLoading = false
            isLoadingMore = false
        }

        if reset {
            profile = await BiliService.shared.memberProfile(mid: uploader.id, fallback: uploader)
            if AccountStore.shared.isSignedIn {
                followed = await BiliService.shared.relationStatus(mid: uploader.id) ?? false
            }
        }
        let result = await BiliService.shared.memberVideos(mid: uploader.id, page: page, uploader: uploader)
        if reset {
            videos = result.videos
            total = result.total
        } else {
            let existing = Set(videos.map(\.id))
            videos.append(contentsOf: result.videos.filter { !existing.contains($0.id) })
            total = result.total
        }
        hasMore = result.hasMore
    }

    @MainActor
    private func loadMore() async {
        guard !isLoadingMore, hasMore else { return }
        page += 1
        await load(reset: false)
    }

    private func toggleFollow() {
        guard !followBusy else { return }
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后关注 UP 主"
            showNotice = true
            return
        }
        followBusy = true
        let target = !followed
        Task {
            let result = await BiliService.shared.followUser(mid: uploader.id, follow: target)
            if result.ok { followed = target }
            notice = result.message
            showNotice = true
            followBusy = false
        }
    }
}

struct CollectionView: View {
    let title: String
    let videos: [Video]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                ForEach(videos) { video in VideoCard(video: video) }
            }
            .padding()
        }
        .background(WallpaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
