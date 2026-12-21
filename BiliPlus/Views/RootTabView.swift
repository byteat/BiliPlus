import SwiftUI
import UIKit

enum AppTab: Int, Identifiable, CaseIterable {
    case home, follow, category, mine, search, favorites

    /// 显示顺序对齐参考图底栏：首页 / 动态 / 收藏 / 我的（分区、搜索为可选标签，排在后面）
    static var allCases: [AppTab] { [.home, .follow, .favorites, .mine, .category, .search] }
    static var allKeys: [String] { allCases.map(\.key) }
    /// PiliPlus 默认底栏：首页 / 动态 / 我的；分区与搜索保留为可选标签。
    static let defaultEnabledKeys: Set<String> = [AppTab.home.key, AppTab.follow.key, AppTab.favorites.key, AppTab.mine.key]

    var id: Int { rawValue }
    var key: String { String(rawValue) }
    var title: String {
        switch self {
        case .home: return L10n.t("首页", "Home", traditional: "首頁")
        case .follow: return L10n.t("动态", "Activity", traditional: "動態")
        case .category: return L10n.t("分区", "Categories", traditional: "分區")
        case .mine: return L10n.t("我的", "Me", traditional: "我的")
        case .search: return L10n.t("搜索", "Search", traditional: "搜尋")
        case .favorites: return L10n.t("稍后再看", "Watch Later", traditional: "稍後再看")
        }
    }
    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .follow: return "rectangle.stack.fill"
        case .category: return "square.grid.2x2.fill"
        case .mine: return "person.crop.circle.fill"
        case .search: return "magnifyingglass"
        case .favorites: return "clock.arrow.circlepath"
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
        case "favorites": return .favorites
        default: return .home
        }
    }

    @State private var selection: AppTab = RootTabView.initialTab
    @State private var path = NavigationPath()
    @State private var pendingBVID: String?
    @State private var pendingDownloadBVID: String?
    @State private var pendingDynamicDetailID: String?
    @State private var pendingDynamicSpaceMID: Int?
    @State private var pendingLiveRoomID: Int?
    @State private var pendingBangumiID: Int?
    @State private var downloadPauseAfter: Double?
    @State private var pendingUserMID: Int?
    @State private var showLoginCover = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var dockNamespace
    @ScaledMetric(relativeTo: .caption) private var dockHeight: CGFloat = 48

    init() {
        let args = ProcessInfo.processInfo.arguments
        var initialSelection: AppTab = RootTabView.initialTab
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
        var userMID: Int?
        if let index = args.firstIndex(of: "--screenshot-user"), args.indices.contains(index + 1) {
            userMID = Int(args[index + 1])
        }
        var dynamicDetailID: String?
        if let index = args.firstIndex(of: "--screenshot-dynamic-detail"), args.indices.contains(index + 1) {
            let value = args[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { dynamicDetailID = value }
        }
        var dynamicSpaceMID: Int?
        if let index = args.firstIndex(of: "--screenshot-dynamic-space"), args.indices.contains(index + 1) {
            dynamicSpaceMID = Int(args[index + 1])
        }
        var liveRoomID: Int?
        if let index = args.firstIndex(of: "--screenshot-live"), args.indices.contains(index + 1) {
            liveRoomID = Int(args[index + 1])
        }
        var bangumiID: Int?
        if let index = args.firstIndex(of: "--screenshot-bangumi"), args.indices.contains(index + 1) {
            bangumiID = Int(args[index + 1])
        }
        if args.contains("--screenshot-webdav") {
            initialPath.append(Route.settings)
            initialPath.append(Route.webDAV)
        } else if args.contains("--screenshot-settings") {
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
        } else if args.contains("--screenshot-messages") {
            initialPath.append(Route.messages)
        } else if args.contains("--screenshot-category") {
            initialSelection = .category
        }
        if let index = args.firstIndex(of: "--screenshot-category-detail"), args.indices.contains(index + 1),
           let rid = Int(args[index + 1]),
           let category = CategoryCatalog.all.first(where: { $0.id == rid }) {
            initialSelection = .category
            initialPath.append(Route.category(category))
        }
        _selection = State(initialValue: initialSelection)
        _path = State(initialValue: initialPath)
        _pendingBVID = State(initialValue: bvid)
        _pendingDownloadBVID = State(initialValue: downloadBVID)
        _pendingDynamicDetailID = State(initialValue: dynamicDetailID)
        _pendingDynamicSpaceMID = State(initialValue: dynamicSpaceMID)
        _pendingLiveRoomID = State(initialValue: liveRoomID)
        _pendingBangumiID = State(initialValue: bangumiID)
        _downloadPauseAfter = State(initialValue: pauseAfter)
        _pendingUserMID = State(initialValue: userMID)
        _showLoginCover = State(initialValue: args.contains("--screenshot-login-sms") || args.contains("--screenshot-login-qr"))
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
                            .padding(.bottom, 8)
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
        case .favorites: WatchLaterView()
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
                if SettingsStore.shared.isTabEnabled(.favorites) {
                    Tab(value: AppTab.favorites) {
                        tabContent(for: .favorites)
                    } label: {
                        Label(AppTab.favorites.title, systemImage: AppTab.favorites.symbol)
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
        .fullScreenCover(isPresented: $showLoginCover) {
            LoginView()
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
            // --screenshot-dynamic-detail <id_str>：拉取真实动态详情后进入动态详情页（验证图文网格布局）
            if let dynamicID = pendingDynamicDetailID {
                pendingDynamicDetailID = nil
                if let item = await BiliService.shared.dynamicDetailItem(id: dynamicID) {
                    path.append(Route.dynamic(item))
                }
            }
            // --screenshot-dynamic-space <mid>：匿名拉取 UP 主空间真实动态，打开首条带图动态的详情页
            if let mid = pendingDynamicSpaceMID {
                pendingDynamicSpaceMID = nil
                let page = await BiliService.shared.memberDynamics(mid: mid)
                NSLog("%@", "[Dynamic] space probe mid=\(mid) items=\(page.items.count) imageCounts=\(page.items.map { $0.imageURLs.count })")
                // 优先选单图动态验证 16:9 大图，其次多图动态
                if let item = page.items.first(where: { $0.imageURLs.count == 1 })
                    ?? page.items.first(where: { !$0.imageURLs.isEmpty })
                    ?? page.items.first {
                    NSLog("%@", "[Dynamic] space probe mid=\(mid) picked=\(item.id) images=\(item.imageURLs.count)")
                    path.append(Route.dynamic(item))
                } else {
                    NSLog("%@", "[Dynamic] space probe mid=\(mid) items=0 failed=\(page.failed)")
                }
            }
            // --screenshot-live <room_id>：拉取真实直播间信息后进入直播间（验证直播流/弹幕）
            if let roomID = pendingLiveRoomID {
                pendingLiveRoomID = nil
                if let detail = await BiliService.shared.liveRoomDetail(roomID: roomID) {
                    let item = LiveRoomItem(
                        id: detail.roomID,
                        uid: detail.uid,
                        title: detail.title.isEmpty ? "直播间 \(roomID)" : detail.title,
                        uname: detail.uname.isEmpty ? "主播" : detail.uname,
                        coverURL: detail.coverURL,
                        faceURL: detail.faceURL,
                        areaName: detail.areaName,
                        watchedText: detail.watchedText
                    )
                    path.append(Route.live(item))
                } else {
                    NSLog("%@", "[Live] probe room=\(roomID) detail unavailable")
                }
            }
            // --screenshot-bangumi <season_id>：进入真实番剧/影视详情
            if let seasonID = pendingBangumiID {
                pendingBangumiID = nil
                path.append(Route.bangumi(BangumiItem(id: seasonID, title: "番剧详情", coverURL: "", indexShow: "", badge: "")))
            }
            // --screenshot-user <mid>：进入真实 UP 主空间（公开接口，无需登录）
            if let mid = pendingUserMID {
                pendingUserMID = nil
                let card = await BiliService.shared.userCard(mid: mid)
                let fallback = Uploader(id: mid, name: card?.name ?? "UP 主", face: card?.face ?? "")
                let profile = await BiliService.shared.memberProfile(mid: mid, fallback: fallback)
                let uploader = Uploader(id: mid, name: profile.name, face: profile.face)
                path.append(Route.user(uploader))
            }
        }
        .task(id: AccountStore.shared.isSignedIn) {
            guard AccountStore.shared.isSignedIn else { return }
            await AccountStore.shared.refreshUnreadCounts()
            await AccountStore.shared.refreshDynamicBadge()
            while !Task.isCancelled {
                let minutes = max(1, SettingsStore.shared.dynamicCheckInterval)
                try? await Task.sleep(for: .seconds(minutes * 60))
                if Task.isCancelled { break }
                await AccountStore.shared.refreshDynamicBadge()
                await AccountStore.shared.refreshUnreadCounts()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            guard AccountStore.shared.isSignedIn else { return }
            Task {
                await AccountStore.shared.refreshUnreadCounts()
                await AccountStore.shared.refreshDynamicBadge()
            }
        }
    }

    private func dockBadge(for tab: AppTab) -> String? {
        switch tab {
        case .mine:
            let count = AccountStore.shared.messageUnread
            if count > 0 { return count > 99 ? "99+" : "\(count)" }
        case .follow:
            if AccountStore.shared.hasNewDynamics { return "•" }
        default:
            break
        }
        return nil
    }

    /// 悬浮玻璃底栏：宽度随可用安全区与开启的标签数量自适应，不再用 UIScreen 固定比例。
    private var customDock: some View {
        GeometryReader { proxy in
            let horizontalInset: CGFloat = 16
            let available = max(proxy.size.width - horizontalInset * 2, 0)
            let dockHeight = min(self.dockHeight, 84)
            let slotCount = max(visibleTabs.count, 1)
            // 四个纯图标入口：每槽 56pt，槽高 48pt ≥44pt 命中区；底栏宽度按槽位数计算
            let preferred = CGFloat(slotCount) * 56
            let dockWidth = min(available, max(preferred, 232))
            let slotWidth = dockWidth / CGFloat(slotCount)
            let selectedIndex = max(0, visibleTabs.firstIndex(of: selection) ?? 0)

            HStack {
                Spacer(minLength: 0)
                // 选中印记放在容器层级：与外容器同高 dockHeight → 半径同为 dockHeight/2，曲率/同心一致
                ZStack(alignment: .leading) {
                    // 选中印记：满高 Capsule，水平居中于选中槽位
                    Group {
                        if reduceMotion {
                            Capsule()
                                .fill(SettingsStore.shared.accent.fillColor.opacity(0.16))
                                .frame(width: slotWidth, height: dockHeight)
                                .offset(x: CGFloat(selectedIndex) * slotWidth)
                        } else {
                            Capsule()
                                .fill(SettingsStore.shared.accent.fillColor.opacity(0.16))
                                .frame(width: slotWidth, height: dockHeight)
                                .offset(x: CGFloat(selectedIndex) * slotWidth)
                                .matchedGeometryEffect(id: "dockSelection", in: dockNamespace)
                        }
                    }
                    .allowsHitTesting(false)

                    // 图标行：全部仅图标无文字，每槽命中区 ≥44×44
                    HStack(spacing: 0) {
                        ForEach(visibleTabs) { tab in
                            Button {
                                withAnimation(reduceMotion ? nil : MotionToken.selection) {
                                    selection = tab
                                }
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    Image(systemName: tab.symbol)
                                        .font(.system(size: 22, weight: selection == tab ? .semibold : .regular))
                                        .foregroundStyle(selection == tab ? SettingsStore.shared.accent.color : Color.primary)
                                    if let badge = dockBadge(for: tab) {
                                        Text(badge)
                                            .font(.system(size: badge == "•" ? 11 : 9, weight: .bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, badge == "•" ? 3 : 4)
                                            .frame(minWidth: badge == "•" ? 12 : 16, minHeight: 16)
                                            .background(Color.red, in: Capsule())
                                            .offset(x: 9, y: -2)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: dockHeight)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(tab == .favorites ? "稍后再看" : (dockBadge(for: tab).map { "\(tab.title)，\($0 == "•" ? "有新动态" : "\($0) 条未读")" } ?? tab.title))
                            .accessibilityAddTraits(selection == tab ? .isSelected : [])
                        }
                    }
                }
                .frame(width: dockWidth, height: dockHeight)
                .background(Color(uiColor: .systemBackground).opacity(0.78), in: Capsule())
                .appGlass(.capsule)
                // 底栏属于导航 chrome：限制最大字号档位，避免 AX 字号下图标/角标溢出胶囊
                .dynamicTypeSize(.large ... .xxLarge)
                Spacer(minLength: 0)
            }
            .frame(width: proxy.size.width)
        }
        .frame(height: min(dockHeight, 84) + 6)
        .padding(.bottom, 6)
    }

    /// 设置内搜索跳转：把 entry id 映射到对应子页
    @ViewBuilder
    private func settingsEntryView(_ id: String) -> some View {
        switch id {
        case "home": HomeSettingsView()
        case "card": VideoCardSettingsView()
        case "theme": ThemeSettingsView()
        case "layout": LayoutSettingsView()
        case "language": LanguageSettingsView()
        case "playback": PlaybackSettingsView()
        case "danmaku": DanmakuSettingsView()
        case "source": VideoSourceSettingsView()
        case "sponsor": SponsorBlockView()
        case "reply": ReplySettingsView()
        case "dynamic": DynamicSettingsView()
        case "search": SearchSettingsView()
        case "download": DownloadSettingsView()
        case "downloads": DownloadsView()
        case "storage": StorageSettingsView()
        case "privacy": PrivacySettingsView()
        case "network": NetworkSettingsView()
        case "advanced": AdvancedSettingsView()
        case "webdav": WebDAVSettingsView()
        case "about": AboutView()
        default: SettingsView()
        }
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
        case .settingsEntry(let id):
            settingsEntryView(id)
        case .webDAV:
            WebDAVSettingsView()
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
    case home = "主页"
    case uploads = "投稿"
    case dynamics = "动态"
    case favorites = "收藏"
    var id: String { rawValue }
}

struct UserProfileView: View {
    let uploader: Uploader

    @State private var tab: UserProfileTab = {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "--screenshot-user-tab"), args.indices.contains(index + 1) {
            switch args[index + 1] {
            case "home": return .home
            case "uploads": return .uploads
            case "dynamics": return .dynamics
            case "favorites": return .favorites
            default: break
            }
        }
        switch SettingsStore.shared.userProfileDefaultTab {
        case "dynamics": return .dynamics
        case "home": return .home
        default: return .uploads
        }
    }()
    @State private var dynamicsItems: [DynamicItem] = []
    @State private var dynamicsOffset = ""
    @State private var dynamicsHasMore = false
    @State private var isLoadingDynamics = false
    @State private var dynamicsFailed = false

    @State private var profile: UploaderProfile?
    @State private var videos: [Video] = []
    @State private var videosFailed = false
    @State private var page = 1
    @State private var hasMore = false
    @State private var total = 0
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var followed = false
    @State private var followBusy = false
    @State private var notice = ""
    @State private var showNotice = false

    @State private var query = ""
    @State private var lastQuery = ""
    @State private var favoriteFolders: [FavoriteFolder] = []
    @State private var isLoadingFavorites = false
    @State private var favoritesLoaded = false
    @State private var showBlockConfirm = false

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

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

                switch tab {
                case .home:
                    homeSection
                case .uploads:
                    uploadsSection
                case .dynamics:
                    dynamicsSection
                case .favorites:
                    favoritesSection
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(WallpaperBackground())
        .navigationTitle(displayName)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "搜索 TA 的投稿")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(role: .destructive) {
                        showBlockConfirm = true
                    } label: {
                        Label("拉黑 UP 主", systemImage: "hand.raised.fill")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("更多操作")
            }
        }
        .confirmationDialog("拉黑这个 UP 主？", isPresented: $showBlockConfirm, titleVisibility: .visible) {
            Button("拉黑", role: .destructive) { blockUploader() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将调用 B 站接口把该 UP 主加入黑名单，其内容将不再展示。")
        }
        .task(id: uploader.id) { await load(reset: true) }
        .task(id: tab) {
            if tab == .dynamics && dynamicsItems.isEmpty {
                await loadDynamics(reset: true)
            }
            if tab == .favorites && !favoritesLoaded {
                await loadFavorites()
            }
        }
        .task(id: query) {
            guard query != lastQuery else { return }
            lastQuery = query
            if tab != .uploads { return }
            if !trimmedQuery.isEmpty {
                try? await Task.sleep(for: .milliseconds(350))
            }
            guard !Task.isCancelled else { return }
            await load(reset: true)
        }
        .refreshable {
            switch tab {
            case .home, .uploads:
                await load(reset: true)
            case .dynamics:
                await loadDynamics(reset: true)
            case .favorites:
                await loadFavorites()
            }
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
    }

    // MARK: - 主页

    @ViewBuilder
    private var homeSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            GlassCard(cornerRadius: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("资料")
                        .font(.subheadline.weight(.semibold))
                    infoRow("UID", "\(profile?.mid ?? uploader.id)")
                    infoRow("等级", "LV\(profile?.level ?? 0)")
                    infoRow("粉丝", compactNumber(profile?.follower ?? 0))
                    infoRow("关注", compactNumber(profile?.following ?? 0))
                    infoRow("投稿", "\(total)")
                    if let sign = profile?.sign, !sign.isEmpty {
                        Divider().opacity(0.4)
                        Text(sign)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !videos.isEmpty {
                SectionHeader(title: "最新投稿")
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(videos.prefix(4)) { video in
                        VideoCard(video: video)
                    }
                }
            }
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.footnote.weight(.medium))
                .monospacedDigit()
        }
    }

    // MARK: - 投稿

    @ViewBuilder
    private var uploadsSection: some View {
        if isLoading && videos.isEmpty {
            ProgressView(trimmedQuery.isEmpty ? "正在加载投稿…" : "正在搜索投稿…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 50)
        } else if videosFailed && videos.isEmpty {
            VStack(spacing: 12) {
                EmptyStateView(
                    symbol: "wifi.exclamationmark",
                    title: trimmedQuery.isEmpty ? "投稿加载失败" : "投稿搜索失败",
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
                .buttonStyle(.borderedProminent)
                .tint(SettingsStore.shared.accent.fillColor)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 30)
        } else if videos.isEmpty {
            EmptyStateView(
                symbol: trimmedQuery.isEmpty ? "video.slash" : "magnifyingglass",
                title: trimmedQuery.isEmpty ? "暂无投稿" : "没有找到相关投稿",
                message: trimmedQuery.isEmpty ? "这个 UP 主还没有公开视频" : "换个关键词再试"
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

    // MARK: - 动态

    @ViewBuilder
    private var dynamicsSection: some View {
        if isLoadingDynamics && dynamicsItems.isEmpty {
            ProgressView("正在加载动态…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 50)
        } else if dynamicsFailed && dynamicsItems.isEmpty {
            VStack(spacing: 12) {
                EmptyStateView(
                    symbol: "wifi.exclamationmark",
                    title: "动态加载失败",
                    message: "接口超时或风控，请稍后重试"
                )
                Button {
                    Task { await loadDynamics(reset: true) }
                } label: {
                    Label("重试", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(SettingsStore.shared.accent.fillColor)
            }
            .padding(.top, 20)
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
                    NavigationLink(value: Route.dynamic(item)) {
                        profileDynamicCard(item)
                    }
                    .buttonStyle(.plain)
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
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(item.timeText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                DynamicContentView(item: item, textLineLimit: 8)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 收藏

    @ViewBuilder
    private var favoritesSection: some View {
        if isLoadingFavorites && favoriteFolders.isEmpty {
            ProgressView("正在加载公开收藏…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 50)
        } else if favoriteFolders.isEmpty {
            EmptyStateView(
                symbol: "star",
                title: "暂无公开收藏夹",
                message: "TA 没有公开的收藏夹，或收藏夹内容不可见"
            )
            .padding(.top, 30)
        } else {
            LazyVStack(spacing: 12) {
                ForEach(favoriteFolders) { folder in
                    NavigationLink(value: Route.favoriteFolder(id: folder.id, title: folder.title)) {
                        GlassCard(cornerRadius: 16) {
                            HStack(spacing: 12) {
                                CoverImage(url: folder.coverURL, cornerRadius: 10)
                                    .frame(width: 96, height: 60)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(folder.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("\(folder.mediaCount) 个视频")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(10)
                        }
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
        }
    }

    // MARK: - 数据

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
        dynamicsFailed = page.failed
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

    @MainActor
    private func loadFavorites() async {
        guard uploader.id > 0 else {
            favoriteFolders = []
            favoritesLoaded = true
            return
        }
        isLoadingFavorites = true
        defer { isLoadingFavorites = false }
        favoriteFolders = await BiliService.shared.favoriteFolders(mid: uploader.id)
        favoritesLoaded = true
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
            videos = []
            total = 0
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
        let result = await BiliService.shared.memberVideos(
            mid: uploader.id,
            page: page,
            uploader: uploader,
            keyword: trimmedQuery
        )
        videosFailed = result.failed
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

    private func blockUploader() {
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后拉黑 UP 主"
            showNotice = true
            return
        }
        Task {
            let result = await BiliService.shared.blockUser(mid: uploader.id, block: true)
            notice = result.message
            showNotice = true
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
