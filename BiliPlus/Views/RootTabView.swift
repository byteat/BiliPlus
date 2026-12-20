import SwiftUI
import UIKit

enum AppTab: Int, Identifiable, CaseIterable {
    case home, follow, category, mine, search

    static var allCases: [AppTab] { [.home, .follow, .category, .mine, .search] }
    static var allKeys: [String] { allCases.map(\.key) }
    /// PiliPlus 默认底栏：首页 / 动态 / 我的；分区与搜索保留为可选标签。
    static let defaultEnabledKeys: Set<String> = [AppTab.home.key, AppTab.follow.key, AppTab.mine.key]

    var id: Int { rawValue }
    var key: String { String(rawValue) }
    var title: String {
        switch self {
        case .home: return L10n.t("首页", "Home", traditional: "首頁")
        case .follow: return L10n.t("动态", "Activity", traditional: "動態")
        case .category: return L10n.t("分区", "Categories", traditional: "分區")
        case .mine: return L10n.t("我的", "Me", traditional: "我的")
        case .search: return L10n.t("搜索", "Search", traditional: "搜尋")
        }
    }
    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .follow: return "rectangle.stack.fill"
        case .category: return "square.grid.2x2.fill"
        case .mine: return "person.crop.circle.fill"
        case .search: return "magnifyingglass"
        }
    }
}

struct RootTabView: View {
    static var initialTab: AppTab {
        switch SettingsStore.shared.defaultLaunchTab {
        case "follow": return .follow
        case "category": return .category
        case "mine": return .mine
        case "search": return .search
        default: return .home
        }
    }

    @State private var selection: AppTab = RootTabView.initialTab
    @State private var path = NavigationPath()
    @State private var pendingBVID: String?
    @State private var pendingDownloadBVID: String?
    @State private var downloadPauseAfter: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var dockNamespace
    @ScaledMetric(relativeTo: .caption) private var dockHeight: CGFloat = 62

    init() {
        let args = ProcessInfo.processInfo.arguments
        var initialSelection: AppTab = .home
        var initialPath = NavigationPath()
        var bvid: String?
        if let index = args.firstIndex(of: "--screenshot-bvid"), args.indices.contains(index + 1) {
            let value = args[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { bvid = value }
        }
        var downloadBVID: String?
        if let index = args.firstIndex(of: "--screenshot-download"), args.indices.contains(index + 1) {
            let value = args[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { downloadBVID = value }
        }
        var pauseAfter: Double?
        if let index = args.firstIndex(of: "--screenshot-download-pause"), args.indices.contains(index + 1) {
            pauseAfter = Double(args[index + 1])
        }
        if args.contains("--screenshot-settings") {
            initialPath.append(Route.settings)
        } else if args.contains("--screenshot-video") {
            initialPath.append(Route.video(DemoData.videos[0]))
        } else if args.contains("--screenshot-follow") {
            initialSelection = .follow
        } else if args.contains("--screenshot-profile") {
            initialSelection = .mine
        } else if args.contains("--screenshot-search") || args.contains("--screenshot-search-query") || args.contains("--screenshot-search-kind") {
            initialPath.append(Route.search)
        } else if args.contains("--screenshot-downloads") || args.contains("--screenshot-download") {
            initialPath.append(Route.downloads)
        } else if args.contains("--screenshot-history") {
            initialPath.append(Route.history)
        } else if args.contains("--screenshot-watchlater") {
            initialPath.append(Route.watchLater)
        } else if args.contains("--screenshot-favorites") {
            initialPath.append(Route.favorites)
        } else if args.contains("--screenshot-category") {
            initialSelection = .category
        }
        _selection = State(initialValue: initialSelection)
        _path = State(initialValue: initialPath)
        _pendingBVID = State(initialValue: bvid)
        _pendingDownloadBVID = State(initialValue: downloadBVID)
        _downloadPauseAfter = State(initialValue: pauseAfter)
    }

    /// 只展示设置里开启的标签
    private var visibleTabs: [AppTab] {
        let tabs = AppTab.allCases.filter { SettingsStore.shared.isTabEnabled($0) }
        return tabs.isEmpty ? [.home] : tabs
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        tabRoot(for: tab)
            .toolbar(.hidden, for: .tabBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                GlassEffectContainer(spacing: 10) {
                    VStack(spacing: 0) {
                        if let video = PlayerStore.shared.current, PlayerStore.shared.isMini {
                            MiniPlayerBar(video: video) {
                                PlayerStore.shared.expand()
                                path.append(Route.video(video))
                            }
                            .padding(.horizontal, 12)
                            .padding(.bottom, 6)
                        }
                        customDock
                    }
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
                if SettingsStore.shared.isTabEnabled(.search) {
                    Tab(value: AppTab.search) {
                        tabContent(for: .search)
                    } label: {
                        Label(AppTab.search.title, systemImage: AppTab.search.symbol)
                    }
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
        .tint(SettingsStore.shared.accent.color)
        .sensoryFeedback(.selection, trigger: selection) { _, _ in
            SettingsStore.shared.vibrationFeedback
        }
        .task {
            // --screenshot-bvid <BV号>：通过真实 BiliService 拉取视频详情后进入详情页，不走 DemoData
            if let bvid = pendingBVID {
                pendingBVID = nil
                if let video = await BiliService.shared.video(bvid: bvid) {
                    path.append(Route.video(video))
                }
            }
            // --screenshot-download <BV号> [--screenshot-download-pause 秒]：验证真实下载与暂停/续传
            if let bvid = pendingDownloadBVID {
                pendingDownloadBVID = nil
                if let video = await BiliService.shared.video(bvid: bvid) {
                    DownloadManager.shared.enqueue(video, quality: SettingsStore.shared.downloadQuality)
                    if let delay = downloadPauseAfter {
                        try? await Task.sleep(for: .seconds(delay))
                        if let task = DownloadManager.shared.tasks.first {
                            DownloadManager.shared.pause(task.id)
                            try? await Task.sleep(for: .seconds(2))
                            DownloadManager.shared.pause(task.id)
                        }
                    }
                }
            }
        }
    }

    /// 悬浮玻璃底栏：宽度随可用安全区与开启的标签数量自适应，不再用 UIScreen 固定比例。
    private var customDock: some View {
        GeometryReader { proxy in
            let horizontalInset: CGFloat = 16
            let available = max(proxy.size.width - horizontalInset * 2, 0)
            let preferred = CGFloat(visibleTabs.count) * 76 + 12
            let dockWidth = min(available, max(preferred, 216))
            HStack {
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    ForEach(visibleTabs) { tab in
                        Button {
                            withAnimation(reduceMotion ? nil : MotionToken.selection) {
                                selection = tab
                            }
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: tab.symbol)
                                    .font(.title3.weight(selection == tab ? .semibold : .regular))
                                    .foregroundStyle(selection == tab ? SettingsStore.shared.accent.color : Color.primary)
                                Text(tab.title)
                                    .font(.caption.weight(selection == tab ? .semibold : .regular))
                                    .foregroundStyle(Color.primary)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 44)
                            .padding(.vertical, 4)
                            .background {
                                if selection == tab {
                                    if reduceMotion {
                                        Capsule().fill(SettingsStore.shared.accent.fillColor.opacity(0.16))
                                    } else {
                                        Capsule()
                                            .fill(SettingsStore.shared.accent.fillColor.opacity(0.16))
                                            .matchedGeometryEffect(id: "dockSelection", in: dockNamespace)
                                    }
                                }
                            }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tab.title)
                        .accessibilityAddTraits(selection == tab ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 6)
                .frame(width: dockWidth)
                .background(Color(uiColor: .systemBackground).opacity(0.78), in: Capsule())
                .appGlass(.capsule)
                // 底栏属于导航 chrome：限制最大字号档位，避免 AX 字号下图标/文字溢出胶囊
                .dynamicTypeSize(.large ... .xxLarge)
                Spacer(minLength: 0)
            }
            .frame(width: proxy.size.width)
        }
        .frame(height: min(dockHeight, 84))
        .padding(.bottom, 8)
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
        case .dynamic(let item):
            DynamicDetailView(item: item)
        case .dynamicVote(let vote):
            DynamicVoteView(vote: vote)
        case .followingPGC:
            FollowPGCView()
        }
    }
}

// MARK: - 悬浮迷你播放器

private struct MiniPlayerBar: View {
    let video: Video
    let expand: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PlayerStore.shared.isPlaying ? "暂停" : "播放")

            Button {
                PlayerStore.shared.close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭迷你播放器")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .appGlass(.rounded)
        .contentShape(Rectangle())
        .onTapGesture(perform: expand)
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
    }
}

// MARK: - UP 主空间 / 收藏类简单页面

private enum UserProfileTab: String, CaseIterable, Identifiable {
    case uploads = "投稿"
    case dynamics = "动态"
    var id: String { rawValue }
}

struct UserProfileView: View {
    let uploader: Uploader

    @State private var tab: UserProfileTab = SettingsStore.shared.userProfileDefaultTab == "dynamics" ? .dynamics : .uploads
    @State private var dynamicsItems: [DynamicItem] = []
    @State private var dynamicsOffset = ""
    @State private var dynamicsHasMore = false
    @State private var isLoadingDynamics = false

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
        case .double: return [GridItem(.adaptive(minimum: 165), spacing: 12)]
        case .single, .compactSingle: return [GridItem(.flexible())]
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header

                SegmentedPills(items: UserProfileTab.allCases, label: { $0.rawValue }, selection: $tab)

                if tab == .uploads {
                    uploadsSection
                } else {
                    dynamicsSection
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(WallpaperBackground())
        .navigationTitle(displayName)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: uploader.id) { await load(reset: true) }
        .task(id: tab) {
            if tab == .dynamics && dynamicsItems.isEmpty {
                await loadDynamics(reset: true)
            }
        }
        .refreshable {
            if tab == .uploads {
                await load(reset: true)
            } else {
                await loadDynamics(reset: true)
            }
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
    }

    @ViewBuilder
    private var uploadsSection: some View {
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
            VStack(spacing: 14) {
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
                    .buttonStyle(.plain)
                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                    .disabled(isLoadingMore)
                }
            }
        }
    }

    @ViewBuilder
    private var dynamicsSection: some View {
        if isLoadingDynamics && dynamicsItems.isEmpty {
            ProgressView("正在加载动态…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 50)
        } else if dynamicsItems.isEmpty {
            EmptyStateView(
                symbol: "flower",
                title: "暂无动态",
                message: "这个 UP 主还没有公开动态"
            )
            .padding(.top, 30)
        } else {
            VStack(spacing: 12) {
                ForEach(dynamicsItems) { item in
                    profileDynamicCard(item)
                }
                if dynamicsHasMore {
                    Button {
                        Task { await loadMoreDynamics() }
                    } label: {
                        HStack(spacing: 6) {
                            if isLoadingDynamics { ProgressView().controlSize(.small) }
                            Text("加载更多动态")
                                .font(.caption.weight(.medium))
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                    .disabled(isLoadingDynamics)
                }
            }
        }
    }

    private func profileDynamicCard(_ item: DynamicItem) -> some View {
        GlassCard(cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    AsyncAvatar(url: item.avatar.isEmpty ? (profile?.face ?? uploader.face) : item.avatar, size: 36)
                    Text(item.author.isEmpty ? displayName : item.author)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(item.timeText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if !item.text.isEmpty {
                    Text(item.text)
                        .font(.body)
                        .lineLimit(6)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !item.imageURLs.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(Array(item.imageURLs.prefix(3).enumerated()), id: \.offset) { _, url in
                            CoverImage(url: url, cornerRadius: 8)
                                .frame(maxWidth: .infinity)
                                .aspectRatio(1, contentMode: .fill)
                                .clipped()
                        }
                    }
                }
                if let video = item.video {
                    NavigationLink(value: Route.video(video)) {
                        HStack(spacing: 10) {
                            CoverImage(url: video.coverURL, cornerRadius: 8)
                                .frame(width: 96, height: 60)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(video.title)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                Text(video.uploader.name)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @MainActor
    private func loadDynamics(reset: Bool) async {
        if uploader.id <= 0 {
            dynamicsItems = []
            dynamicsHasMore = false
            return
        }
        isLoadingDynamics = true
        defer { isLoadingDynamics = false }
        let page = await BiliService.shared.memberDynamics(
            mid: uploader.id,
            offset: reset ? "" : dynamicsOffset
        )
        if reset {
            dynamicsItems = page.items
        } else {
            let existing = Set(dynamicsItems.map(\.id))
            dynamicsItems.append(contentsOf: page.items.filter { !existing.contains($0.id) })
        }
        dynamicsOffset = page.offset
        dynamicsHasMore = page.hasMore && !page.offset.isEmpty
    }

    @MainActor
    private func loadMoreDynamics() async {
        guard !isLoadingDynamics, dynamicsHasMore else { return }
        await loadDynamics(reset: false)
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
                                .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableButtonStyle())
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
