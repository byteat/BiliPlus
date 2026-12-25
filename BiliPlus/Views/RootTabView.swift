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

    /// 按 SF Symbol 的视觉密度补偿字号：线性符号（clock.arrow.circlepath）与圆形人像
    /// 在同样 24pt 下视觉面积小于 house.fill / rectangle.stack.fill，因此单独放大以对齐视觉重心。
    var dockSymbolSize: CGFloat {
        switch self {
        case .favorites: return 28
        case .mine: return 26
        default: return 24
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
    @State private var pendingAudioOnlyBVID: String?
    @State private var pendingDownloadBVID: String?
    @State private var pendingDynamicDetailID: String?
    @State private var pendingDynamicSpaceMID: Int?
    @State private var pendingLiveRoomID: Int?
    @State private var pendingBangumiID: Int?
    @State private var downloadPauseAfter: Double?
    @State private var pendingUserMID: Int?
    @State private var showLoginCover = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    init() {
        let args = ProcessInfo.processInfo.arguments
        var initialSelection: AppTab = RootTabView.initialTab
        var initialPath = NavigationPath()
        var bvid: String?
        if let index = args.firstIndex(of: "--screenshot-bvid"), args.indices.contains(index + 1) {
            let value = args[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { bvid = value }
        }
        // --screenshot-audio-only [--screenshot-bvid <BV号>]：直接进入真实视频的听视频独立页
        var audioOnlyBVID: String?
        if args.contains("--screenshot-audio-only") {
            audioOnlyBVID = bvid ?? "BV1xx411c7mD"
            bvid = nil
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
            if let mid = userMID { initialPath.append(Route.user(Uploader(id: mid, name: "UP 主", face: ""))) }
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
        #if DEBUG
        // 本轮新增的截图/走查探针仅存在于 Debug 构建：Release 包不解析这些启动参数、不包含演示注入
        if args.contains("--screenshot-download-settings") {
            initialPath.append(Route.settings)
            initialPath.append(Route.settingsEntry("download"))
        } else if args.contains("--screenshot-home-settings") {
            initialPath.append(Route.settings)
            initialPath.append(Route.settingsEntry("home"))
        } else if let index = args.firstIndex(of: "--screenshot-chat"), args.indices.contains(index + 1),
                  let talkerID = Int(args[index + 1]) {
            initialPath.append(Route.chat(IMSession(talkerID: talkerID, name: "示例对话", faceURL: "", lastMessage: "", timestamp: 0, unread: 0)))
        } else if args.contains("--screenshot-self-space") {
            initialPath.append(Route.user(Uploader(id: 10000001, name: "示例用户小蓝", face: "")))
        }
        #endif
        if args.contains("--screenshot-webdav") {
            initialPath.append(Route.settings)
            initialPath.append(Route.webDAV)
        } else if args.contains("--screenshot-about") {
            initialPath.append(Route.settings)
            initialPath.append(Route.about)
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
        _pendingAudioOnlyBVID = State(initialValue: audioOnlyBVID)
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
            .background(WallpaperBackground())
    }

    @ViewBuilder
    private func tabRoot(for tab: AppTab) -> some View {
        switch tab {
        case .home: HomeView()
        case .follow: FollowView()
        case .category: CategoryView()
        case .mine: ProfileView()
        case .search: SearchView()
        case .favorites: WatchLaterView(embeddedInTab: true)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                // 全屏壁纸放在 NavigationStack 内容层：铺到状态栏与底部 Dock 之下，
                // TabView 分页容器只占安全区，外层需要由这里统一铺底（否则上下露出 systemBackground 白边）
                WallpaperBackground()
                // 页面声明顺序必须与 AppTab.allCases（Dock 可见顺序）一致，否则切 tab 的滑入方向会错位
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
                    // Dock 动态角标：当前动态流里未看视频的数量（0 自动隐藏）
                    .badge(AccountStore.shared.unseenDynamicVideoCount)
                }
                if SettingsStore.shared.isTabEnabled(.favorites) {
                    Tab(value: AppTab.favorites) {
                        tabContent(for: .favorites)
                    } label: {
                        Label(AppTab.favorites.title, systemImage: AppTab.favorites.symbol)
                    }
                }
                if SettingsStore.shared.isTabEnabled(.mine) {
                    Tab(value: AppTab.mine) {
                        tabContent(for: .mine)
                    } label: {
                        Label(AppTab.mine.title, systemImage: AppTab.mine.symbol)
                    }
                    // 未读消息数：原生 tab 角标（0 自动隐藏）
                    .badge(AccountStore.shared.messageUnread)
                }
                if SettingsStore.shared.isTabEnabled(.category) {
                    Tab(value: AppTab.category) {
                        tabContent(for: .category)
                    } label: {
                        Label(AppTab.category.title, systemImage: AppTab.category.symbol)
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
            // 不用 .page：左右滑切换顶部 feed（由各 tab 内容处理），底部 Dock 只响应点击
            .tabViewStyle(.automatic)
            // 内容延伸到底边，视频卡片可以滚到悬浮 Dock 与 Home 指示条下方（参考 MiniBili 首页）
            .ignoresSafeArea(.container, edges: .bottom)
            .animation(reduceMotion ? nil : MotionToken.ui, value: selection)
            .tint(SettingsStore.shared.accent.color)
            .navigationDestination(for: Route.self) { route in
                // 所有 NavigationStack 推入的二级页面统一支持左缘向右滑返回
                destination(for: route).edgeSwipeBack()
            }
            .environment(\.biliPushPath, $path)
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
        .fullScreenCover(isPresented: Binding(
            get: { ImageLightboxState.shared.isPresented },
            set: { if !$0 { ImageLightboxState.shared.dismiss() } }
        )) {
            ImageLightboxView()
        }
        .fullScreenCover(isPresented: Binding(
            get: { PlayerStore.shared.audioOnly },
            set: { if !$0 { PlayerStore.shared.audioOnly = false } }
        )) {
            AudioOnlyPlayerView {
                guard let video = PlayerStore.shared.current else { return }
                PlayerStore.shared.audioOnly = false
                PlayerStore.shared.pendingOpenComments = true
                if path.isEmpty {
                    path.append(Route.video(video))
                } else {
                    NotificationCenter.default.post(name: .biliPlusOpenComments, object: nil)
                }
            }
        }
        .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("--screenshot-dark") ? .dark : SettingsStore.shared.appearance.colorScheme)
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
            // --screenshot-audio-only：真实拉取视频详情后，由详情页加载流，并覆盖独立听视频界面
            if let bvid = pendingAudioOnlyBVID {
                pendingAudioOnlyBVID = nil
                if let video = await BiliService.shared.video(bvid: bvid) {
                    path.append(Route.video(video))
                    PlayerStore.shared.play(video)
                    PlayerStore.shared.audioOnly = true
                }
            }
            // --screenshot-download <BV号> [--screenshot-download-pause 秒]：验证真实下载与暂停/续传
            if let bvid = pendingDownloadBVID {
                pendingDownloadBVID = nil
                if let video = await BiliService.shared.video(bvid: bvid) {
                    let stream = await BiliService.shared.playStream(for: video, cid: nil)
                    let qn = stream?.qualities.first { $0.label == SettingsStore.shared.downloadQuality }?.qn
                    DownloadManager.shared.enqueue(video, quality: SettingsStore.shared.downloadQuality, preferredQN: qn)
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
                if ProcessInfo.processInfo.arguments.contains("--screenshot-user") { return }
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
            // 启动时先拿到观看历史：用于所有封面进度条与动态「未看视频」计数
            if AccountStore.shared.history.isEmpty {
                await AccountStore.shared.refreshHistory()
            }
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
            SettingsEntryDestination(id: id)
        case .about:
            AboutView()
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
        case .chat(let session):
            ChatView(session: session)
        case .dynamic(let item):
            DynamicDetailView(item: item)
        case .dynamicVote(let vote):
            DynamicVoteView(vote: vote)
        case .followingPGC:
            FollowPGCView()
        }
    }
}

// MARK: - UP 主空间 / 收藏类简单页面

private enum UserProfileTab: String, CaseIterable, Identifiable {
    case uploads = "投稿"
    case dynamics = "动态"
    case favorites = "收藏"
    var id: String { rawValue }
}

/// 长昵称跑马灯：仅当文字宽度超出可用宽度时左右平滑滚动，短昵称静止左对齐；Reduce Motion 下静止单行裁切
private struct MarqueeWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct MarqueeContainerKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// 长昵称跑马灯：仅当文字宽度超出可用宽度时左右平滑滚动，短昵称静止左对齐；Reduce Motion 下静止单行裁切
private struct MarqueeText: View {
    let text: String
    let font: Font
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var textWidth: CGFloat = 0
    @State private var containerWidth: CGFloat = 0

    private var label: some View {
        Text(text)
            .font(font)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .background(
                GeometryReader { geo in
                    Color.clear.preference(key: MarqueeWidthKey.self, value: geo.size.width)
                }
            )
    }

    var body: some View {
        Group {
            if !reduceMotion && textWidth > containerWidth + 1 && containerWidth > 0 {
                TimelineView(.animation) { timeline in
                    let distance = textWidth - containerWidth
                    let speed: Double = 30
                    let cycle = Double(distance * 2) / speed
                    let phase = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
                    let ratio = phase <= cycle / 2
                        ? phase * speed / Double(distance)
                        : 2 - phase * speed / Double(distance)
                    label.offset(x: -CGFloat(ratio) * distance)
                }
            } else {
                label
            }
        }
        .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
        .clipped()
        .frame(height: 30)
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: MarqueeContainerKey.self, value: geo.size.width)
            }
        )
        .onPreferenceChange(MarqueeWidthKey.self) { textWidth = $0 }
        .onPreferenceChange(MarqueeContainerKey.self) { containerWidth = $0 }
    }
}

private struct SpaceSharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}

struct UserProfileView: View {
    let uploader: Uploader
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tab: UserProfileTab = {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "--screenshot-user-tab"), args.indices.contains(index + 1) {
            switch args[index + 1] {
            case "uploads": return .uploads
            case "dynamics": return .dynamics
            case "favorites": return .favorites
            default: break
            }
        }
        switch SettingsStore.shared.userProfileDefaultTab {
        case "dynamics": return .dynamics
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
    @FocusState private var searchFocused: Bool
    @State private var sharePayload: SpaceSharePayload?
    @State private var chatSession: IMSession?
    @State private var showChargeSheet = false
    @State private var chargeRank = ChargeRankPage(total: 0, items: [])
    @State private var isLoadingCharge = false
    @State private var chargeFailed = false
    /// 统一下拉刷新状态（与首页同一套共享实现）：个人空间主列表与充电排行弹层各自独立
    @State private var pullState = PullRefreshState()
    @State private var chargePullState = PullRefreshState()

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSelf: Bool {
        if uploader.id > 0 && uploader.id == AccountStore.shared.profile.mid { return true }
        #if DEBUG
        // 仅 Debug 截图走查：把示例 mid 视作本人以显示本人空间头部分享按钮
        if uploader.id == 10000001 && ProcessInfo.processInfo.arguments.contains("--screenshot-self-space") { return true }
        #endif
        return false
    }

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double: return [GridItem(.adaptive(minimum: 165), spacing: 12)]
        case .single, .compactSingle: return [GridItem(.flexible())]
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                    .frame(maxWidth: .infinity)

                SegmentedPills(items: UserProfileTab.allCases, label: { $0.rawValue }, selection: $tab)
                    .frame(maxWidth: .infinity)

                switch tab {
                case .uploads:
                    uploadsSection
                case .dynamics:
                    dynamicsSection
                case .favorites:
                    favoritesSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8 + pullState.safeAreaExtraInset)
            .padding(.bottom, 40)
        }
        .pullToRefresh(state: pullState) {
            switch tab {
            case .uploads:
                await load(reset: true)
            case .dynamics:
                await loadDynamics(reset: true)
            case .favorites:
                await loadFavorites()
            }
        }
        .background(WallpaperBackground())
        .edgeSwipeBack()
        .navigationTitle(displayName)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索 TA 的内容")
        .focused($searchFocused)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // 原生 Menu 自动锚定在按钮下方并与右边缘对齐，不硬编码顶部安全区/导航栏高度
                Menu {
                    Button { shareUploader() } label: {
                        Label("分享UP主", systemImage: "square.and.arrow.up")
                    }
                    if !isSelf, uploader.id > 0 {
                        Button { openChat() } label: {
                            Label("发私信", systemImage: "bubble.left.and.bubble.right")
                        }
                    }
                    Button {
                        tab = .uploads
                        searchFocused = true
                    } label: {
                        Label("搜索 TA 的内容", systemImage: "magnifyingglass")
                    }
                    if !isSelf, uploader.id > 0 {
                        Divider()
                        Button(role: .destructive) {
                            showBlockConfirm = true
                        } label: {
                            Label("拉黑 UP 主", systemImage: "hand.raised.fill")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
                }
                .menuStyle(.borderlessButton)
                .hitArea44()
                .tint(.primary)
                .accessibilityLabel("更多操作")
                .accessibilityIdentifier("space-more-button")
            }
        }
        .confirmationDialog("拉黑这个 UP 主？", isPresented: $showBlockConfirm, titleVisibility: .visible) {
            Button("拉黑", role: .destructive) { blockUploader() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将调用 B 站接口把该 UP 主加入黑名单，其内容将不再展示。")
        }
        .sheet(item: $sharePayload) { payload in
            NativeShareSheet(items: payload.items)
        }
        .sheet(isPresented: $showChargeSheet) {
            chargeDetailSheet
        }
        .navigationDestination(item: $chatSession) { session in
            ChatView(session: session)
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
            if !trimmedQuery.isEmpty {
                if tab != .uploads { tab = .uploads }
                try? await Task.sleep(for: .milliseconds(350))
            }
            guard !Task.isCancelled else { return }
            await load(reset: true)
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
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
                .buttonStyle(.glassProminent)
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
                    .buttonStyle(PressableButtonStyle())
                    .liquidGlassButton(.capsule, insetY: 4)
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
                .buttonStyle(.glassProminent)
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
                    .buttonStyle(PressableButtonStyle())
                    .liquidGlassButton(.capsule, insetY: 4)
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
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(nil)
                                        .fixedSize(horizontal: false, vertical: true)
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
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 10) {
                    AsyncAvatar(url: profile?.face ?? uploader.face, size: 56)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .center, spacing: 5) {
                            MarqueeText(text: displayName, font: .title3.bold())
                                .layoutPriority(1)
                            if let official = profile?.officialVerify, official.isVerified {
                                OfficialVerifyBadge(type: official.type, size: 16)
                                    .fixedSize()
                            }
                            if profile?.isVip == true {
                                VipBigBadge(size: 16)
                                    .fixedSize()
                            }
                        }
                        HStack(spacing: 6) {
                            LevelBadge(level: profile?.level ?? 0, isVip: profile?.isVip ?? false)
                            if let p = profile, p.mid > 0 {
                                Text("UID \(String(p.mid))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                    }
                    .layoutPriority(1)
                    Spacer(minLength: 4)
                    if uploader.id > 0, !isSelf {
                        HStack(spacing: 4) {
                            Button {
                                openChat()
                            } label: {
                                Image(systemName: "envelope")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color.primary)
                                    .frame(width: 36, height: 36)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(PressableButtonStyle())
                            .liquidGlassButton(.circle, insetY: 4)
                            .accessibilityLabel("发私信")
                            Spacer(minLength: 0)
                            followButton
                        }
                    } else if uploader.id > 0, isSelf {
                        Button {
                            shareUploader()
                        } label: {
                            // SF Symbol square.and.arrow.up 的字形墨迹重心偏上（箭头在右上、方框在左下）：
                            // 实测 16pt semibold 在 36pt 圆形玻璃内墨迹中心比圆心高约 0.8pt、偏右约 0.3pt，
                            // 这里做光学补偿（左下微移），让图标在圆内视觉居中。
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Color.primary)
                                .offset(x: -0.5, y: 1)
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressableButtonStyle())
                        .liquidGlassButton(.circle, insetY: 4)
                        .accessibilityLabel("分享空间")
                        .fixedSize()
                    }
                }

                // 认证描述独占整行，右边界与「关注」按钮右边缘对齐，不提前换行
                if let official = profile?.officialVerify, official.isVerified {
                    HStack(alignment: .center, spacing: 6) {
                        OfficialVerifyBadge(type: official.type, size: 14)
                            .fixedSize()
                        Text(official.desc)
                            .font(.caption2)
                            .foregroundStyle(biliPink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let sign = profile?.sign, !sign.isEmpty {
                    Text(sign)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(3)
                }

                if let p = profile, p.mid > 0 { spaceInfoSection(p) }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
        }
    }

    private var followButton: some View {
        Button {
            toggleFollow()
        } label: {
            Text(followed ? "已关注" : "+ 关注")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(followed ? (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color) : Color.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .liquidGlassButton(.capsule, selected: followed, accent: SettingsStore.shared.accent.color, insetY: 4)
                .frame(minWidth: 68, minHeight: 46)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(followBusy)
        .fixedSize()
    }

    private func spaceInfoSection(_ p: UploaderProfile) -> some View {
        VStack(spacing: 8) {
            HStack {
                stat("投稿", "\(total)")
                stat("粉丝", compactNumber(p.follower))
                stat("关注", compactNumber(p.following))
                if p.chargeCount > 0 {
                    Button {
                        showChargeSheet = true
                    } label: {
                        stat("充电", compactNumber(p.chargeCount))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("充电 \(compactNumber(p.chargeCount)) 人，点击查看充电详情")
                }
            }
            Divider().opacity(0.35)
            if !p.ipLocation.isEmpty {
                infoRow("IP 属地", p.ipLocation, symbol: "location.fill")
            }
            if !p.realNameInfo.isEmpty {
                infoRow("实名信息", p.realNameInfo, symbol: "person.badge.checkmark")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func infoRow(
        _ title: String,
        _ value: String,
        symbol: String? = nil,
        tint: Color? = nil,
        chevron: Bool = false,
        action: (() -> Void)? = nil
    ) -> some View {
        let row = HStack(spacing: 6) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.caption2)
                    .foregroundStyle(tint ?? .secondary)
            }
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Text(value)
                .font(.caption.weight(.medium))
                .foregroundStyle(tint ?? .primary)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .contentShape(Rectangle())
        return Group {
            if let action {
                Button(action: action) { row }.buttonStyle(.plain)
            } else {
                row
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(value)")
        .accessibilityAddTraits(action == nil ? [] : .isButton)
    }

    // MARK: - 充电详情、私信与分享

    private var chargeDetailSheet: some View {
        NavigationStack {
            Group {
                if isLoadingCharge && chargeRank.items.isEmpty {
                    ProgressView("正在加载充电详情…")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                } else if chargeRank.items.isEmpty {
                    EmptyStateView(
                        symbol: "bolt.heart",
                        title: chargeFailed ? "充电详情加载失败" : "暂无充电详情",
                        message: "接口未返回充电榜单或触发风控"
                    )
                } else {
                    // 用 ScrollView 而非 List：List(UICollectionView) 自带回弹会吞掉共享下拉 DragGesture 的位移，
                    // 改 ScrollView 后与全站其他页面共用同一套首页下拉机制；卡片样式沿用 App 玻璃分组
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("充电榜 · \(compactNumber(max(chargeRank.total, chargeRank.items.count))) 人")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 16)
                                .padding(.top, 8)
                            VStack(spacing: 0) {
                                ForEach(Array(chargeRank.items.enumerated()), id: \.element.id) { index, item in
                                    HStack(spacing: 10) {
                                        AsyncAvatar(url: item.avatar, size: 32)
                                        Text(item.name)
                                            .font(.subheadline)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        Text("\(item.days) 天")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    if index < chargeRank.items.count - 1 {
                                        Divider().padding(.leading, 58)
                                    }
                                }
                            }
                            .background(GlassCardSurface(shape: RoundedRectangle(cornerRadius: 14, style: .continuous)))
                            .appSurfaceBorder(cornerRadius: 14)
                            .padding(.horizontal, 16)
                        }
                        .padding(.bottom, 24)
                    }
                }
            }
            .background(WallpaperBackground())
            .navigationTitle("充电详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { showChargeSheet = false }
                }
            }
            .task(id: uploader.id) { await loadChargeRank() }
            .pullToRefresh(state: chargePullState) {
                await loadChargeRank()
            }
        }
        .presentationDetents([.medium, .large])
        // 下拉刷新需要在弹层内跟手下拉：禁用 sheet 拖拽关闭手势，关闭走右上角「完成」
        .interactiveDismissDisabled(true)
    }

    @MainActor
    private func loadChargeRank() async {
        guard uploader.id > 0 else { return }
        isLoadingCharge = true
        defer { isLoadingCharge = false }
        let page = await BiliService.shared.chargeRank(mid: uploader.id)
        chargeRank = page
        chargeFailed = page.items.isEmpty
    }

    private func openChat() {
        guard uploader.id > 0 else { return }
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后发送私信"
            showNotice = true
            return
        }
        chatSession = IMSession(
            talkerID: uploader.id,
            name: displayName,
            faceURL: profile?.face ?? uploader.face,
            lastMessage: "",
            timestamp: 0,
            unread: 0
        )
    }

    private func shareUploader() {
        guard let url = URL(string: "https://space.bilibili.com/\(uploader.id)") else { return }
        sharePayload = SpaceSharePayload(items: ["\(displayName) 的 B 站空间", url])
    }

    private func stat(_ title: String, _ value: String, tint: Color? = nil) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline)
                .foregroundStyle(tint ?? .primary)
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


/// SwiftUI 分页 TabView 的 UIKit 分页 cell 会按底部安全区收缩（在 Home 指示条上方留一条空白）。
/// 仅在根标签页时把导航宿主控制器的底部安全区向下延伸，让页面内容铺到屏幕底边；
/// 推入子页面时恢复，避免子页面底部操作栏下移。
@MainActor
final class RootTabSafeArea {
    static let shared = RootTabSafeArea()
    private var baseBottom: CGFloat?

    func apply(extend: Bool) {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first else { return }
        if baseBottom == nil { baseBottom = window.safeAreaInsets.bottom }
        let bottom = baseBottom ?? 0
        guard bottom > 0, let root = window.rootViewController, let target = Self.find(root) else { return }
        let desired = extend ? -bottom : 0
        if abs(target.additionalSafeAreaInsets.bottom - desired) > 0.5 {
            target.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 0, bottom: desired, right: 0)
            target.view.setNeedsLayout()
            target.view.layoutIfNeeded()
        }
    }

    private static func find(_ vc: UIViewController) -> UIViewController? {
        if String(describing: type(of: vc)).contains("NavigationStackHostingController") { return vc }
        for child in vc.children {
            if let found = find(child) { return found }
        }
        return nil
    }
}

// MARK: - 全局左缘右滑返回（非左右滑切换内容的页面）

/// 左缘右滑返回：
/// - NavigationStack 推入页：启用 UINavigationController 原生 interactivePopGestureRecognizer，页面实时跟手，
///   不安装自定义识别器，因此也不会一次滑动返回两级、不产生振动；
/// - sheet / 自定义 dismiss：同一控制器只安装一枚 UIScreenEdgePanGestureRecognizer(.left)，
///   拖动过程中以 transform 实时跟手位移，松手超过阈值才 dismiss，未过阈值弹回；无振动。
@MainActor
private final class EdgeSwipeBackRegistry {
    static let shared = EdgeSwipeBackRegistry()

    private final class Entry {
        weak var viewController: UIViewController?
        let recognizer: UIScreenEdgePanGestureRecognizer
        let target: EdgeSwipeTarget
        var handlers: [(UUID, () -> Void)] = []

        init(viewController: UIViewController, recognizer: UIScreenEdgePanGestureRecognizer, target: EdgeSwipeTarget) {
            self.viewController = viewController
            self.recognizer = recognizer
            self.target = target
        }
    }

    private final class EdgeSwipeTarget: NSObject, UIGestureRecognizerDelegate {
        weak var entry: Entry?

        @objc func handle(_ gesture: UIScreenEdgePanGestureRecognizer) {
            guard let view = gesture.view else { return }
            let t = gesture.translation(in: view)
            let horizontal = t.x >= 0 && abs(t.x) > abs(t.y) * 1.2

            switch gesture.state {
            case .began, .changed:
                // 实时跟手：sheet 整页随手指右移，纵向滚动与水平内部手势优先保持原样
                view.transform = horizontal
                    ? CGAffineTransform(translationX: min(t.x, max(view.bounds.width, 1)), y: 0)
                    : .identity
            case .ended:
                let velocity = gesture.velocity(in: view)
                let shouldDismiss = horizontal && (t.x > 70 || velocity.x > 350)
                if shouldDismiss {
                    let width = max(view.bounds.width, 1)
                    UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
                        view.transform = CGAffineTransform(translationX: width, y: 0)
                    } completion: { _ in
                        view.transform = .identity
                        self.entry?.handlers.last?.1()
                    }
                } else {
                    resetTransform(view)
                }
            case .cancelled, .failed:
                resetTransform(view)
            default:
                break
            }
        }

        private func resetTransform(_ view: UIView) {
            UIView.animate(withDuration: 0.20, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
                view.transform = .identity
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            // 与纵向滚动、播放器内部手势共存；只有真正的左缘水平右滑才返回
            true
        }
    }

    private let nativePopDelegate = NativePopGestureDelegate()

    private final class NativePopGestureDelegate: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let nav = gestureRecognizer.view?.next as? UINavigationController else { return true }
            return nav.viewControllers.count > 1 && nav.transitionCoordinator == nil
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }
    }

    private var entries: [ObjectIdentifier: Entry] = [:]

    /// 判断控制器是否位于主 NavigationStack 的二级及更深层级（而非 sheet 自带的 NavigationStack）
    private func navigationHost(for view: UIView) -> (host: UIViewController, nav: UINavigationController)? {
        var responder: UIResponder? = view
        while let current = responder {
            if let vc = current as? UIViewController {
                if let nav = vc.navigationController,
                   nav.presentingViewController == nil,
                   nav.viewControllers.count > 1,
                   nav.viewControllers.first !== vc {
                    return (vc, nav)
                }
                return nil
            }
            responder = current.next
        }
        return nil
    }

    func shouldUseNativePop(from view: UIView) -> Bool {
        navigationHost(for: view) != nil
    }

    /// 恢复/启用原生交互式跟手返回；SwiftUI 在 navigationBarBackButtonHidden 下可能禁用该手势
    func enableNativeInteractivePop(from view: UIView) {
        guard let (_, nav) = navigationHost(for: view), let gesture = nav.interactivePopGestureRecognizer else { return }
        gesture.isEnabled = true
        if gesture.delegate !== nativePopDelegate {
            gesture.delegate = nativePopDelegate
        }
    }

    func register(viewController: UIViewController, id: UUID, handler: @escaping () -> Void) {
        pruneDeallocated()
        let key = ObjectIdentifier(viewController)
        if let existing = entries[key] {
            existing.handlers.removeAll { $0.0 == id }
            existing.handlers.append((id, handler))
            return
        }
        let target = EdgeSwipeTarget()
        let recognizer = UIScreenEdgePanGestureRecognizer(target: target, action: #selector(EdgeSwipeTarget.handle(_:)))
        recognizer.edges = .left
        recognizer.maximumNumberOfTouches = 1
        recognizer.cancelsTouchesInView = false
        recognizer.delegate = target
        let entry = Entry(viewController: viewController, recognizer: recognizer, target: target)
        entry.handlers = [(id, handler)]
        target.entry = entry
        viewController.view.addGestureRecognizer(recognizer)
        entries[key] = entry
    }

    func unregister(viewController: UIViewController, id: UUID) {
        let key = ObjectIdentifier(viewController)
        guard let entry = entries[key] else { return }
        entry.handlers.removeAll { $0.0 == id }
        if entry.handlers.isEmpty {
            entry.recognizer.view?.removeGestureRecognizer(entry.recognizer)
            entries.removeValue(forKey: key)
        }
    }

    private func pruneDeallocated() {
        entries = entries.filter { $0.value.viewController != nil }
    }
}

/// 零尺寸背景锚点：找到所属 UIViewController 并注册边缘手势；不拦截任何触摸。
private struct EdgeSwipeBackAnchor: UIViewRepresentable {
    let onBack: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onBack: onBack) }

    func makeUIView(context: Context) -> EdgeSwipeAnchorView {
        let view = EdgeSwipeAnchorView()
        view.isUserInteractionEnabled = false
        view.onMoveToWindow = { [weak coordinator = context.coordinator] anchor in
            coordinator?.attach(from: anchor)
        }
        return view
    }

    func updateUIView(_ uiView: EdgeSwipeAnchorView, context: Context) {
        context.coordinator.onBack = onBack
        context.coordinator.attach(from: uiView)
        context.coordinator.refreshNativePop(from: uiView)
    }

    static func dismantleUIView(_ uiView: EdgeSwipeAnchorView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator {
        let id = UUID()
        var onBack: () -> Void
        private weak var viewController: UIViewController?
        private var installed = false

        init(onBack: @escaping () -> Void) {
            self.onBack = onBack
        }

        func attach(from view: UIView) {
            guard !installed else { return }
            DispatchQueue.main.async { [weak self, weak view] in
                guard let self, let view, view.window != nil else { return }
                if EdgeSwipeBackRegistry.shared.shouldUseNativePop(from: view) {
                    self.installed = true
                    self.viewController = Self.enclosingViewController(from: view)
                    EdgeSwipeBackRegistry.shared.enableNativeInteractivePop(from: view)
                    return
                }
                guard let vc = Self.enclosingViewController(from: view) else { return }
                self.installed = true
                self.viewController = vc
                EdgeSwipeBackRegistry.shared.register(viewController: vc, id: self.id) { [weak self] in
                    self?.onBack()
                }
            }
        }

        func refreshNativePop(from view: UIView) {
            guard installed else { return }
            Task { @MainActor [weak view] in
                guard let view else { return }
                EdgeSwipeBackRegistry.shared.enableNativeInteractivePop(from: view)
            }
        }

        func detach() {
            guard installed, let vc = viewController else { return }
            installed = false
            let token = id
            Task { @MainActor in
                EdgeSwipeBackRegistry.shared.unregister(viewController: vc, id: token)
            }
        }

        private static func enclosingViewController(from view: UIView) -> UIViewController? {
            var responder: UIResponder? = view
            while let current = responder {
                if let vc = current as? UIViewController { return vc }
                responder = current.next
            }
            return nil
        }
    }
}

private final class EdgeSwipeAnchorView: UIView {
    var onMoveToWindow: ((UIView) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { onMoveToWindow?(self) }
    }
}

private struct EdgeSwipeBackModifier: ViewModifier {
    var enabled: Bool = true
    var action: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.background(
                EdgeSwipeBackAnchor(onBack: {
                    if let action { action() } else { dismiss() }
                })
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
            )
        } else {
            content
        }
    }
}

extension View {
    /// 左缘向右滑返回上级（pop 或 dismiss）。左右滑动切换内容的根页面不要启用。
    func edgeSwipeBack(enabled: Bool = true, action: (() -> Void)? = nil) -> some View {
        modifier(EdgeSwipeBackModifier(enabled: enabled, action: action))
    }
}
