import SwiftUI
import UIKit
import Photos

/// 收藏夹选择面板的呈现载体：mid 随 item 一起传入 `.sheet(item:)`，不依赖 sheet 闭包捕获 @State
struct FavoritePickerTarget: Identifiable, Equatable {
    let id: Int
}

/// 视频详情：播放器 + 弹幕 + 详情/评论分段 + 互动操作 + 分 P 列表
/// 详情页滚动状态（@Observable）：只被播放器区读取，滚动逐帧更新时不会重算整个详情页 body
@Observable
final class DetailScrollState {
    var offset: CGFloat = 0
}

struct VideoDetailView: View {
    let video: Video

    private enum DetailTab: String, CaseIterable, Identifiable {
        case detail = "详情"
        case comments = "评论"
        var id: String { rawValue }
    }

    @State private var tab: DetailTab = .detail
    @State private var fetched: Video?
    @State private var selectedPageID: Int?
    @State private var liked = false
    @State private var disliked = false
    @State private var coined = false
    @State private var favorited = false
    @State private var descriptionExpanded = false
    @State private var toast: String?
    @State private var actionInFlight = false
    @State private var related: [Video] = []
    /// 相关推荐待展示队列（首屏 8 条之后的部分，随滚动分批追加）
    @State private var relatedPool: [Video] = []
    @State private var relatedSeenIDs: Set<String> = []
    @State private var relatedExemptMids: Set<Int> = []
    @State private var isLoadingMoreRelated = false
    @State private var relatedExhausted = false
    @State private var aiConclusion: AIConclusion?
    @State private var favoritePickerTarget: FavoritePickerTarget?
    @State private var showShareSheet = false
    @State private var loadingFolders = false
    @State private var tags: [String] = []
    /// 视频 BGM（来自 /x/web-interface/view/detail/tag 的 bgm 标签；无则 nil）
    @State private var bgmText: String?
    @State private var showCoinSheet = false
    @State private var coinAmount = 1
    @State private var coinAlsoLike = false
    @State private var followed = false
    @State private var collapsedVideo = false
    @State private var showPages = false
    @State private var showDanmakuSettings = false
    @State private var showSubtitleSettings = false
    @State private var downloadRequest: DownloadRequest?
    @State private var savingCover = false
    /// 当前在看人数（/x/player/online/total 的 data.total），nil 时不显示
    @State private var onlineCount: String?
    @State private var commentSortLabel = "最热"
    @Environment(\.colorScheme) private var colorScheme
    @State private var showReport = false
    /// 更多面板内自绘展开行（阶段 6：系统 Menu 嵌套在浮层里点选不生效，改为自绘）
    @State private var expandedRow: String? = nil
    @State private var reportReason = 6
    @State private var reportDetail = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }
    private var displayed: Video { fetched ?? video }
    /// 详情页滚动偏移：驱动播放器收起（60% → 30% 屏高），跟随滚动连续变化
    @State private var detailScrollState = DetailScrollState()
    /// PiliPlus 方向状态机（单例，gravity 事件由其自订阅分派）
    private let coordinator = PlayerOrientationCoordinator.shared
    #if DEBUG
    /// UI 自动化探针：把视频宽高比覆写为竖屏 9:16，验证 60% 高度上限与竖屏全屏路径
    private var debugPortraitOverride: Bool {
        ProcessInfo.processInfo.arguments.contains("--inject-portrait-video")
    }
    #endif
    /// 稍后再看真实状态：由 WatchLaterStore 统一查询/更新，详情页、播放器菜单与列表共用
    private var inWatchLater: Bool {
        WatchLaterStore.shared.state(aid: displayed.aid, bvid: displayed.bvid) ?? false
    }

    /// 状态栏安全区高度：即使本页 `.ignoresSafeArea(.container, edges: .top)` 让背景铺满状态栏，
    /// 仍要从窗口读取真实 top inset 让顶部标题栏落在状态栏下方（GeometryReader 此时 inset 为 0）。
    private var statusBarTopInset: CGFloat {
        (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?
            .windows.first(where: { $0.isKeyWindow })?.safeAreaInsets.top) ?? 59
    }

    var body: some View {
        GeometryReader { proxy in
        // 标题栏 + 播放器固定在 ScrollView 之外：上滑时视频播放器及以上区域不动；
        // 沉浸背景铺在固定头与滚动区共同之下，滚动时无硬分割线或白条。
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                topBar(topInset: statusBarTopInset)
                if collapsedVideo {
                    collapsedBar
                        .padding(.top, 14)
                } else {
                    playerSection
                }
                // 「详情 / 评论」胶囊固定在播放器下方（PiliPlus ExtendedNestedScrollView
                // 的 buildTabBar 吸顶口径）：上滑详情时胶囊稳定可见、不被播放器裁切，
                // 内容从胶囊下方滚动；GlassEffectContainer 位于滚动区外，不再逐帧重算。
                tabPills
                    .padding(.top, 10)
                    .padding(.bottom, 10)
            }
            .padding(.horizontal, 14)

            ScrollViewReader { scrollProxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                // 详情/评论切换跟随胶囊位置：详情在左、评论在右，
                // 切到评论从右滑入、切回详情从左滑入，与胶囊高亮滑动方向一致。
                VStack(alignment: .leading, spacing: 0) {
                    if tab == .detail {
                        detailSection
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .leading)))
                    } else {
                        CommentsView(aid: displayed.aid, showsHeader: false)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .trailing)))
                    }
                }
                .animation(reduceMotion ? nil : MotionToken.ui, value: tab)
                .frame(maxWidth: .infinity, alignment: .leading)
                // 只在播放器下方的详情/评论内容区识别左右滑：左滑详情→评论，右滑评论→详情。
                // UIKit 手势层按内容区屏幕矩形过滤（起始左缘 28pt 交给返回上级的 EdgeSwipeBackRegistry），
                // 并排除落在可横向滚动的嵌套 ScrollView（评论图片横滑条等）上的触摸。
                .background(
                    DetailTabSwipeAnchor(onSwipe: handleDetailTabSwipe)
                        .allowsHitTesting(false)
                )
                if related.isEmpty {
                    Color.clear.frame(height: 1).id("detail-bottom")
                }
                }
            }
            // 滚动偏移驱动播放器收起（60% → 30% 屏高）；写入 @Observable 状态，
            // 只有读取它的 DetailPlayerSection 会重算，避免整页 body 逐帧重算
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                geo.contentOffset.y
            } action: { _, offset in
                detailScrollState.offset = max(0, offset)
            }
            // 内层 ScrollView 铺到屏幕物理底边，不受底部安全区截断
            .ignoresSafeArea(edges: .bottom)
            // 只读诊断：滚到底部验证内容穿过悬浮操作栏并在栏下方继续可见
            .onAppear {
                guard ProcessInfo.processInfo.arguments.contains("--probe-bottom-scroll") else { return }
                for delay in [1.2, 3.5, 5.5] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        withAnimation(.none) { scrollProxy.scrollTo("detail-bottom", anchor: .bottom) }
                    }
                }
            }
            }
            .padding(.horizontal, 14)
            // 内容一直延伸到屏幕物理底边，穿过悬浮操作栏并在栏下方继续可见
            .padding(.bottom, 0)
        }
        }
        .background {
            // 沉浸背景：视频实时取色 + 视频封面模糊铺底，固定头与滚动区共用，切换无断层
            if colorScheme == .dark { Color.black.ignoresSafeArea() }
            VideoAmbientBackground()
            CoverImage(url: displayed.coverURL, cornerRadius: 0)
                .blur(radius: 24)
                // 深色下大幅降低亮色封面的模糊叠加，避免详情页下部发亮、与深色模式不匹配
                .opacity(colorScheme == .dark ? 0.10 : 0.45)
                .overlay(Color(uiColor: .systemBackground).opacity(colorScheme == .dark ? 0.24 : 0.12))
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .ignoresSafeArea(.container, edges: [.top, .bottom])
        // 进入全屏前/旋转期间底层详情页也同步隐藏状态栏，避免竖屏状态栏左侧内容在横屏切换后残留几秒
        .statusBarHidden(PlayerStore.shared.fullscreenPresented)
        .persistentSystemOverlays(PlayerStore.shared.fullscreenPresented ? .hidden : .automatic)
        // 左缘向右滑返回上一页由全局 EdgeSwipeBackRegistry（UIScreenEdgePanGestureRecognizer）统一提供
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        // 底部操作栏悬浮于延伸到屏幕物理底边的卡片内容之上，栏下方仍留出 16pt 卡片内容可见；
        // 根视图与内层 ScrollView 均忽略底部安全区，不再有 34pt 空白沉浸带。
        .overlay(alignment: .bottom) {
            Group {
                if tab == .detail {
                    bottomActionBar
                } else {
                    commentBar
                }
            }
            .padding(.bottom, 8)
        }
        .overlay(alignment: .topTrailing) {
            moreMenuLayer
        }
        .sheet(isPresented: $showDanmakuSettings) {
            NavigationStack {
                DanmakuSettingsView()
            }
        }
        .sheet(isPresented: $showSubtitleSettings) {
            SubtitleSettingsSheet()
        }
        .sheet(item: $downloadRequest) { request in
            DownloadQualitySheet(request: request)
        }
        .sheet(isPresented: $showReport) {
            NavigationStack {
                List {
                    Section("举报原因") {
                        ForEach([
                            (1, "政治敏感"), (2, "色情低俗"), (3, "人身攻击"),
                            (4, "广告垃圾"), (5, "引战"), (6, "其他")
                        ], id: \.0) { reason in
                            Button {
                                reportReason = reason.0
                            } label: {
                                HStack {
                                    Text(reason.1).foregroundStyle(.primary)
                                    Spacer()
                                    if reportReason == reason.0 {
                                        Image(systemName: "checkmark").foregroundStyle(.orange)
                                    }
                                }
                            }
                        }
                    }
                    Section("补充说明（可选）") {
                        TextField("请输入", text: $reportDetail)
                    }
                }
                .navigationTitle("举报视频")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("取消") { showReport = false }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("提交") {
                            let reason = reportReason
                            let detail = reportDetail
                            reportDetail = ""
                            showReport = false
                            Task {
                                let result = await BiliService.shared.reportVideo(
                                    aid: displayed.aid,
                                    reason: reason,
                                    content: detail.isEmpty ? nil : detail
                                )
                                toast = result.message
                            }
                        }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .appGlass(.capsule)
                    .padding(.bottom, 54)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showShareSheet) {
            NativeShareSheet(
                items: [
                    "\(displayed.title) — https://www.bilibili.com/video/\(displayed.bvid)"
                ]
            )
        }
        .animation(reduceMotion ? nil : MotionToken.ui, value: toast)
        .sheet(isPresented: $showCoinSheet) {
            coinSheet
        }
        .sheet(item: $favoritePickerTarget) { target in
            FavoritePickerSheet(
                mid: target.id,
                onPick: { folder in pickFavoriteFolder(folder) },
                onCancel: { favoritePickerTarget = nil }
            )
        }
        .task {
            PlayerStore.shared.play(video)
            if PlayerStore.shared.pendingOpenComments {
                tab = .comments
                PlayerStore.shared.pendingOpenComments = false
            }
            let launchArgs = ProcessInfo.processInfo.arguments
            if launchArgs.contains("--screenshot-more-menu") {
                PlayerStore.shared.moreMenuPresented = true
            }
            if launchArgs.contains("--screenshot-fullscreen") {
                if !PlayerStore.shared.audioOnly { PlayerStore.shared.fullscreenPresented = true }
            }
            if launchArgs.contains("--screenshot-comments") {
                tab = .comments
            }
            if let probeIndex = launchArgs.firstIndex(of: "--screenshot-fav-picker"), launchArgs.indices.contains(probeIndex + 1),
               let probeMid = Int(launchArgs[probeIndex + 1]) {
                favoritePickerTarget = FavoritePickerTarget(id: probeMid)
            }
            if !SettingsStore.shared.autoPlayOnEnter {
                PlayerStore.shared.isPlaying = false
            }
            if PlayerStore.shared.position > 1 {
                toast = "已从上次的 \(timeText(Int(PlayerStore.shared.position))) 继续播放"
            }
            // 详情周边请求并行发起，避免串行等待拖慢详情信息与起播体验
            let bvid = video.bvid
            let aid = displayed.aid > 0 ? displayed.aid : video.aid
            let upMid = displayed.uploader.id
            let signedIn = AccountStore.shared.isSignedIn
            let exemptFollowed = SettingsStore.shared.recommendExemptFollowed
            let enableAI = SettingsStore.shared.enableAI
            let cidForAI = displayed.cid > 0 ? displayed.cid : (displayed.pages.first?.cid ?? 0)
            let currentBVID = displayed.bvid
            let currentID = displayed.id

            async let freshVideo = BiliService.shared.video(bvid: bvid)
            async let fetchedTags = BiliService.shared.videoTags(bvid: bvid)
            async let fetchedBGM = BiliService.shared.videoBGM(bvid: bvid)
            async let fetchedRelation: VideoRelationState? = {
                guard aid > 0, signedIn else { return nil }
                return await BiliService.shared.videoRelation(aid: aid)
            }()
            async let fetchedFollowed: Bool? = {
                guard upMid > 0, signedIn else { return nil }
                return await BiliService.shared.relationStatus(mid: upMid)
            }()
            async let fetchedRelated: [Video] = {
                guard aid > 0 else { return [] }
                return await BiliService.shared.relatedVideos(aid: aid)
            }()
            async let fetchedExemptMids: Set<Int> = {
                guard exemptFollowed, signedIn else { return [] }
                return await BiliService.shared.followingMids(mid: AccountStore.shared.profile.mid)
            }()
            async let fetchedAI: AIConclusion? = {
                guard enableAI else { return nil }
                return await BiliService.shared.aiConclusion(bvid: bvid, cid: cidForAI, upMid: upMid)
            }()

            let fresh = await freshVideo
            tags = await fetchedTags
            bgmText = await fetchedBGM
            if let relation = await fetchedRelation {
                liked = relation.liked
                disliked = relation.disliked
                coined = relation.coin > 0
                favorited = relation.favorited
            }
            followed = await fetchedFollowed ?? false
            aiConclusion = await fetchedAI

            if let fresh {
                fetched = fresh
                let cid = fresh.cid > 0 ? fresh.cid : (PlayerStore.shared.selectedPageID ?? video.cid)
                onlineCount = await BiliService.shared.videoOnlineCount(
                    bvid: fresh.bvid,
                    aid: fresh.aid,
                    cid: cid
                )
            }

            let list = await fetchedRelated
            if !list.isEmpty {
                let base = list.filter { $0.bvid != currentBVID && $0.id != currentID }
                let exemptMids = await fetchedExemptMids
                let filtered = await MainActor.run { RecommendFilter.apply(base, exemptMids: exemptMids, logTag: "Related") }
                // 过滤后为空则保留原列表，避免相关推荐区消失
                if filtered.isEmpty {
                    NSLog("%@", "[Related] filter produced empty; kept original count=\(base.count)")
                }
                let pool = filtered.isEmpty ? base : filtered
                var seen: Set<String> = [currentBVID]
                let unique = pool.filter { seen.insert($0.id).inserted }
                let firstBatch = Array(unique.prefix(8))
                relatedExemptMids = exemptMids
                // 已展示集合只含首屏 8 条 + 当前视频；待展示余量不能提前算作已见，否则追加时会被全部去重跳过
                relatedSeenIDs = Set(firstBatch.map(\.id)).union([currentBVID])
                related = firstBatch
                relatedPool = Array(unique.dropFirst(8))
                // 不按余量是否为空提前判定结束：即使首屏过滤后可用余量 ≤8 条，末尾卡片出现时仍要走
                // 「以最后一条推荐为种子再拉取」路径；只有追加结果为空时才置 relatedExhausted，之后不再请求。
                relatedExhausted = false
                NSLog("%@", "[Related] initial total=\(unique.count) shown=\(related.count) pending=\(relatedPool.count)")
            }
        }
        // 稍后再看：进入详情时向服务端确认真实在库状态（不默认显示未加入）
        .task(id: "\(displayed.aid)-\(displayed.bvid)") {
            await WatchLaterStore.shared.refresh(aid: displayed.aid, bvid: displayed.bvid)
        }
        .task(id: toast) {
            // toast 自动消失：2.2 秒后清空，transition 由 .animation(value:) 驱动
            guard let message = toast else { return }
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled, toast == message else { return }
            withAnimation(reduceMotion ? nil : MotionToken.ui) { toast = nil }
        }
        // PiliPlus 方向状态机（controller.dart 600–680）：重力/初始方向都由
        // PlayerOrientationCoordinator 单点分派，详情页只接收全屏状态回调
        .onAppear {
            #if DEBUG
            if debugPortraitOverride { PlayerStore.shared.streamAspectRatio = 9 / 16 }
            #endif
            VideoTintSampler.shared.start()
            UIDevice.current.beginGeneratingDeviceOrientationNotifications()
            coordinator.updateVertical(!isHorizontalVideo)
            coordinator.onFullScreenChanged = { status in
                PlayerStore.shared.fullscreenPresented = status
            }
            // 进入页面先喂一次当前物理方向：横持打开横屏视频直接进全屏（等价旧 0.35s 探测）
            coordinator.pollCurrentOrientation()
            #if DEBUG
            // 全屏过渡探针：绕开真实流加载，直接触发手动全屏，验证「先转横再呈现 cover」时序
            if ProcessInfo.processInfo.arguments.contains("--probe-fullscreen-transition") {
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.0))
                    coordinator.triggerFullScreen(status: true, isManualFS: true)
                }
            }
            // 连续横竖屏切换压力探针：复现 400ms 防抖吞事件导致状态失步 / 方向倒置
            if ProcessInfo.processInfo.arguments.contains("--probe-orient-stress") {
                Task { @MainActor in
                    let steps: [(TimeInterval, Bool)] = [
                        (0.8, true), (2.6, false), (2.85, true),
                        (4.8, false), (4.95, true), (6.8, false),
                    ]
                    var elapsed: TimeInterval = 0
                    for (delay, enter) in steps {
                        try? await Task.sleep(for: .seconds(delay - elapsed))
                        elapsed = delay
                        NSLog("%@", "[OrientStress] step=\(enter ? "enter" : "exit") at=\(elapsed)")
                        coordinator.triggerFullScreen(status: enter, isManualFS: true)
                        try? await Task.sleep(for: .milliseconds(700))
                        OrientationManager.shared.snapshot("after step \(enter ? "enter" : "exit")")
                        elapsed += 0.7
                    }
                }
            }
            #endif
        }
        // 视频宽高比就绪/变化时同步给状态机（PiliPlus _isVertical）
        .onChange(of: playerAspectRatio) { _, ratio in
            coordinator.updateVertical(ratio < 1)
        }
        .onReceive(NotificationCenter.default.publisher(for: .biliPlusOpenComments)) { _ in
            tab = .comments
            PlayerStore.shared.pendingOpenComments = false
        }
        .onDisappear {
            coordinator.onFullScreenChanged = nil
            VideoTintSampler.shared.stop()
            // 退出视频详情页立即停止当前播放并释放资源；进入下一个视频不会续播上一个视频
            if PlayerStore.shared.current?.id == video.id {
                PlayerStore.shared.close()
            }
            OrientationManager.shared.exitPortrait()
        }
        .sensoryFeedback(.success, trigger: liked) { _, newValue in
            newValue && SettingsStore.shared.vibrationFeedback
        }
        .sensoryFeedback(.success, trigger: coined) { _, newValue in
            newValue && SettingsStore.shared.vibrationFeedback
        }
        .sensoryFeedback(.success, trigger: favorited) { _, newValue in
            newValue && SettingsStore.shared.vibrationFeedback
        }
    }

    // MARK: 顶部导航（参考 ref_6235：左上返回圆钮、右上更多圆钮）

    /// 沉浸式标题栏：紧贴播放器上方，背景实时显示「视频上半部分」的模糊取色画面，
    /// 并向上延伸到状态栏下方，让状态栏与标题栏共用同一块取色背景。
    private func topBar(topInset: CGFloat) -> some View {
        topBarRow
            .padding(.horizontal, 14)
            .padding(.top, topInset + 4)
            .padding(.bottom, 6)
            .background {
                ImmersiveVideoTitleBackdrop()
            }
            .padding(.horizontal, -14)
    }

    private var topBarRow: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(width: 46, height: 46)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
            .appGlass(.circle)
            .accessibilityLabel("返回")

            Text(displayed.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("detail-top-title")

            Button {
                withAnimation(reduceMotion ? nil : MotionToken.menu) {
                    PlayerStore.shared.moreMenuPresented.toggle()
                }
            } label: {
                // 圆 + 省略号（不是对话气泡 + 省略号）
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                    .frame(width: 46, height: 46)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
            .appGlass(.circle)
            .accessibilityLabel("更多")
            .accessibilityIdentifier("detail-more-button")
        }
    }

    // MARK: 播放器

    /// 播放器宽高比跟随视频真实尺寸（/x/web-interface/view 的 dimension）；未知时回退 16:9。
    private var playerAspectRatio: CGFloat {
        #if DEBUG
        if debugPortraitOverride { return 9 / 16 }
        #endif
        let w = displayed.dimensionWidth
        let h = displayed.dimensionHeight
        guard w > 0, h > 0 else { return PlayerStore.shared.streamAspectRatio ?? (16 / 9) }
        return CGFloat(w) / CGFloat(h)
    }

    /// 常规横屏视频（或尺寸未知按 16:9 处理）；竖屏视频横置设备时不自动全屏。
    private var isHorizontalVideo: Bool {
        #if DEBUG
        if debugPortraitOverride { return false }
        #endif
        let w = displayed.dimensionWidth
        let h = displayed.dimensionHeight
        guard w > 0, h > 0 else { return true }
        return w >= h
    }

    private var playerSection: some View {
        DetailPlayerSection(
            scrollState: detailScrollState,
            aspectRatio: playerAspectRatio,
            video: displayed
        )
    }

    /// 收起视频区域：只保留一条紧凑控制条，音频继续播放
    private var collapsedBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .foregroundStyle(SettingsStore.shared.accent.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(displayed.title)
                    .font(.footnote.weight(.semibold))
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                Text("视频区域已收起 · 音频继续播放")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Button {
                PlayerStore.shared.toggle()
            } label: {
                Image(systemName: PlayerStore.shared.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
            .appGlass(.circle)
            .accessibilityLabel(PlayerStore.shared.isPlaying ? "暂停" : "播放")
            Button {
                withAnimation(reduceMotion ? nil : MotionToken.ui) { collapsedVideo = false }
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
            .appGlass(.circle)
            .accessibilityLabel("展开视频区域")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            GlassCardSurface(shape: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .appSurfaceBorder(cornerRadius: 20)
    }

    // MARK: 玻璃胶囊分段「详情 / 评论 N」（参考 ref_6235）

    private var tabPills: some View {
        // 原生玻璃按钮组：选中=强调色 prominent 玻璃，未选中=中性玻璃胶囊；按下/长按由系统放大、融合
        GlassEffectContainer(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(DetailTab.allCases) { item in
                    GlassTabButton(selected: tab == item, action: {
                        withAnimation(reduceMotion ? nil : MotionToken.lens) {
                            tab = item
                        }
                    }) {
                        Text(tabTitle(item))
                            .font(.subheadline.weight(.medium))
                            .multilineTextAlignment(.center)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 4)
                            .contentShape(Capsule())
                    }
                    .accessibilityAddTraits(tab == item ? .isSelected : [])
                }
            }
        }
    }

    /// 详情/评论左右滑：左滑进入评论，右滑回到详情；不循环、不越界，动画与点击切换一致
    private func handleDetailTabSwipe(_ direction: DetailSwipeDirection) {
        let target: DetailTab
        switch direction {
        case .next:
            guard tab == .detail else { return }
            target = .comments
        case .previous:
            guard tab == .comments else { return }
            target = .detail
        }
        withAnimation(reduceMotion ? nil : MotionToken.lens) {
            tab = target
        }
    }

    private func tabTitle(_ item: DetailTab) -> String {
        switch item {
        case .detail: return "详情"
        case .comments:
            let count = compactNumber(displayed.stats.reply)
            return count.isEmpty ? "评论" : "评论 \(count)"
        }
    }

    // MARK: 底部悬浮操作栏（发弹幕 + 点赞/投币/收藏/分享，参考 ref_6235）

    private var bottomActionBar: some View {
        HStack(spacing: 10) {
            Button {
                PlayerStore.shared.composerRequestToken += 1
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "text.bubble")
                        .font(.system(size: 16, weight: .medium))
                    Text("发弹幕")
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .contentShape(Capsule())
            }
            .buttonStyle(PressableButtonStyle())
            .appGlass(.capsule)
            .accessibilityLabel("发弹幕")

            HStack(spacing: 0) {
                barButton(liked ? "hand.thumbsup.fill" : "hand.thumbsup", count: displayed.stats.like, active: liked, label: "点赞") {
                    toggleLike()
                }
                barButton(coined ? "bitcoinsign.circle.fill" : "bitcoinsign.circle", count: displayed.stats.coin, active: coined, label: "投币") {
                    coinTapped()
                }
                barButton(favorited ? "star.fill" : "star", count: displayed.stats.favorite, active: favorited, label: "收藏") {
                    favoriteTapped()
                }
                barButton("square.and.arrow.up", count: displayed.stats.share, active: false, label: "分享") {
                    showShareSheet = true
                }
            }
            .padding(.horizontal, 4)
            .frame(height: 50)
            .appGlass(.capsule)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        // 底部操作栏与下方区域透出 VideoAmbientBackground 沉浸取色，不使用 chrome 实底
    }

    private func barButton(_ system: String, count: Int, active: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: system)
                    .font(.system(size: 16, weight: .medium))
                if count > 0 {
                    Text(compactNumber(count))
                        .font(.caption2.monospacedDigit())
                        .lineLimit(1)
                }
            }
            .foregroundStyle(active ? SettingsStore.shared.accent.color : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(minWidth: 48, minHeight: 46)
            .contentShape(Rectangle())
        }
        // 与 Dock 一致：整条外胶囊就是唯一玻璃底，四个操作直接排在玻璃上（不再每个套一层小玻璃胶囊），
        // 激活项只变强调色图标/数字，按下由 PressableButtonStyle 提供反馈
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(label)
        .accessibilityValue(count > 0 ? compactNumber(count) : "")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    // MARK: 评论区底部悬浮栏（参考 ref_6237：写评论 + 评论数/最热排序）

    private var commentBar: some View {
        HStack(spacing: 10) {
            Button {
                NotificationCenter.default.post(name: .biliPlusFocusCommentComposer, object: nil)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 16, weight: .medium))
                    Text("写评论")
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .contentShape(Capsule())
            }
            .buttonStyle(PressableButtonStyle())
            .appGlass(.capsule, chrome: true)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("写评论")

            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Image(systemName: "bubble.left")
                        .font(.system(size: 14, weight: .medium))
                    Text(compactNumber(displayed.stats.reply))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(.primary)
                Menu {
                    Button {
                        commentSortLabel = "最热"
                        NotificationCenter.default.post(name: .biliPlusSetCommentSort, object: CommentSort.hot.rawValue)
                    } label: {
                        if commentSortLabel == "最热" { Label("最热", systemImage: "checkmark") } else { Text("最热") }
                    }
                    Button {
                        commentSortLabel = "最新"
                        NotificationCenter.default.post(name: .biliPlusSetCommentSort, object: CommentSort.newest.rawValue)
                    } label: {
                        if commentSortLabel == "最新" { Label("最新", systemImage: "checkmark") } else { Text("最新") }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 13, weight: .medium))
                        Text(commentSortLabel)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.primary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("评论排序，当前\(commentSortLabel)")
            }
            .padding(.horizontal, 16)
            .frame(height: 50)
            .appGlass(.capsule)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }

    // MARK: 更多菜单（玻璃浮层，参考 ref_6236）

    @ViewBuilder
    private var moreMenuLayer: some View {
        if PlayerStore.shared.moreMenuPresented {
            ZStack(alignment: .topTrailing) {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture { closeMoreMenu() }
                moreMenu
                    .padding(.top, 66)
                    .padding(.trailing, 14)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.90, anchor: .topTrailing)))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
    }

    private func speedLabel(_ value: Double) -> String {
        let text = value == value.rounded() ? String(format: "%.1f", value) : String(format: "%g", value)
        return text + "x"
    }

    private var moreMenu: some View {
        let accent = SettingsStore.shared.accent.color
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                quickAction(inWatchLater ? "稍后再看 ✓" : "稍后再看", symbol: "clock", label: inWatchLater ? "移出稍后再看" : "稍后再看") {
                    Task {
                        let result = await WatchLaterStore.shared.toggle(aid: displayed.aid, bvid: displayed.bvid)
                        toast = result.message
                        closeMoreMenu()
                    }
                }
                quickAction(downloadTitle, symbol: downloadSymbol, label: "下载视频") {
                    downloadTapped()
                    closeMoreMenu()
                }
                quickAction(PlayerStore.shared.audioOnly ? "退出听视频" : "听视频", symbol: "headphones", label: "听视频") {
                    PlayerStore.shared.audioOnly.toggle()
                    toast = PlayerStore.shared.audioOnly ? "已进入听视频模式" : "已退出听视频模式"
                    closeMoreMenu()
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 16)
            .padding(.bottom, 12)

            menuDivider

            // 阶段 6：清晰度/倍速/音质改为面板内自绘展开列表。
            // 系统 Menu 嵌套在该自定义浮层（含全屏背景点击层）里时，选项 action 不触发（AdminQR 实测点 1.5x 仍 1.0x）。
            selfDrawnRow(
                id: "quality", idPrefix: "quality", symbol: "rectangle.on.rectangle.angled", title: "清晰度",
                detail: PlayerStore.shared.playerQualityOptions.first { $0.qn == PlayerStore.shared.playerQualityQN }?.label,
                options: PlayerStore.shared.playerQualityOptions.map { ($0.label, $0.qn as Any) },
                isSelected: { qn in
                    guard let q = qn as? Int else { return false }
                    return q == PlayerStore.shared.playerQualityQN
                },
                badgeFor: { qn in
                    guard let q = qn as? Int else { return false }
                    return PlayerStore.shared.playerQualityOptions.first { $0.qn == q }?.requiresVip ?? false
                }
            ) { qn in
                PlayerStore.shared.playerSelectQuality?(qn as? Int ?? 0)
            }

            selfDrawnRow(
                id: "speed", idPrefix: "speed", symbol: "speedometer", title: "播放速度",
                detail: speedLabel(PlayerStore.shared.speed),
                options: [0.5, 0.75, 1.0, 1.25, 1.5, 2.0].map { (speedLabel($0), $0) },
                isSelected: { value in
                    guard let v = value as? Double else { return false }
                    return abs(PlayerStore.shared.speed - v) < 0.01
                }
            ) { value in
                guard let v = value as? Double else { return }
                PlayerStore.shared.setSpeed(v)
                NSLog("%@", "[Player] speed set from more menu value=\(v)")
                toast = "播放速度 \(speedLabel(v))"
            }

            selfDrawnRow(
                id: "audio", idPrefix: "audio", symbol: "speaker.wave.2", title: "音质",
                detail: [("highest", "自动（最高）"), ("192", "高 192K"), ("132", "中 132K"), ("64", "低 64K")]
                    .first { $0.0 == PlayerStore.shared.playerAudioQuality }?.1,
                options: [("highest", "自动（最高）"), ("192", "高 192K"), ("132", "中 132K"), ("64", "低 64K")]
                    .map { ($0.1, $0.0) },
                isSelected: { key in
                    guard let k = key as? String else { return false }
                    return k == PlayerStore.shared.playerAudioQuality
                }
            ) { key in
                PlayerStore.shared.playerSelectAudioQuality?(key as? String ?? "highest")
            }

            if SettingsStore.shared.showViewPoints, !PlayerStore.shared.playerViewPoints.isEmpty {
                Button {
                    closeMoreMenu()
                    PlayerStore.shared.viewPointListRequestToken += 1
                } label: {
                    menuRow(symbol: "sparkles", title: "高能看点", detail: "\(PlayerStore.shared.playerViewPoints.count) 个", chevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("more-row-viewpoints")
            }

            menuDivider

            Button {
                PlayerStore.shared.showDanmaku.toggle()
                NSLog("%@", "[Danmaku] more-menu toggle showDanmaku=\(PlayerStore.shared.showDanmaku) danmakuEnabled=\(SettingsStore.shared.danmakuEnabled)")
            } label: {
                menuRow(symbol: PlayerStore.shared.showDanmaku ? "checkmark" : "bubble.left.and.bubble.right", title: "弹幕", detail: nil, chevron: false,
                        checkmark: PlayerStore.shared.showDanmaku, symbolColor: accent)
            }
            .buttonStyle(.plain)

            Button {
                closeMoreMenu()
                showDanmakuSettings = true
            } label: {
                menuRow(symbol: "slider.horizontal.3", title: "弹幕设置", detail: nil, chevron: false)
            }
            .buttonStyle(.plain)

            Button {
                closeMoreMenu()
                showSubtitleSettings = true
            } label: {
                menuRow(symbol: SettingsStore.shared.subtitleEnabled ? "captions.bubble.fill" : "captions.bubble",
                        title: "字幕设置", detail: subtitleMenuDetail, chevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("more-row-subtitle")

            Menu {
                Button("关闭定时") { PlayerStore.shared.scheduleSleep(minutes: nil); toast = "已关闭定时" }
                ForEach([15, 30, 60], id: \.self) { minutes in
                    Button("\(minutes) 分钟后暂停播放") {
                        PlayerStore.shared.scheduleSleep(minutes: minutes)
                        toast = "已设置 \(minutes) 分钟后暂停播放"
                    }
                }
            } label: {
                menuRow(symbol: "moon.zzz", title: "定时退出 App", detail: sleepDetail, chevron: true)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(reduceMotion ? nil : MotionToken.ui) { collapsedVideo = true }
                closeMoreMenu()
            } label: {
                menuRow(symbol: "arrow.down.right.and.arrow.up.left", title: "收起视频区域", detail: nil, chevron: false)
            }
            .buttonStyle(.plain)

            menuDivider

            Button {
                UIPasteboard.general.string = "\(displayed.title) — https://www.bilibili.com/video/\(displayed.bvid)"
                toast = "已复制标题与链接"
                closeMoreMenu()
            } label: {
                menuRow(symbol: "doc.on.doc", title: "复制", detail: nil, chevron: false)
            }
            .buttonStyle(.plain)

            Button {
                closeMoreMenu()
                saveCover()
            } label: {
                menuRow(symbol: "arrow.down.to.line", title: savingCover ? "正在保存封面…" : "保存封面", detail: nil, chevron: false)
            }
            .buttonStyle(.plain)
            .disabled(savingCover)

            Button {
                closeMoreMenu()
                showReport = true
            } label: {
                menuRow(symbol: "exclamationmark.triangle", title: "举报", detail: nil, chevron: false)
            }
            .buttonStyle(.plain)

            Button {
                closeMoreMenu()
                toggleDislike()
            } label: {
                menuRow(symbol: "hand.thumbsdown", title: disliked ? "取消点踩" : "点踩", detail: nil, chevron: false)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .frame(width: 264)
        .appGlass(.card)
    }

    /// 更多面板「字幕设置」右侧摘要：关闭 / 当前生效轨道名称 / 开
    private var subtitleMenuDetail: String {
        guard SettingsStore.shared.subtitleEnabled else { return "关" }
        let tracks = PlayerStore.shared.subtitleTracks
        let wanted = PlayerStore.shared.subtitleTrackID
        if let track = tracks.first(where: { $0.id == wanted }) ?? tracks.first(where: { $0.lan.hasPrefix("zh") }) ?? tracks.first {
            return track.label
        }
        return "开"
    }

    private var sleepDetail: String? {
        guard let deadline = PlayerStore.shared.sleepDeadline else { return nil }
        let remaining = max(Int(deadline.timeIntervalSinceNow / 60) + 1, 1)
        return "\(remaining) 分钟"
    }

    /// 自绘可展开行：点行展开选项，选中后回调并收起。泛型擦除为 Any 以统一 three rows。
    @ViewBuilder
    private func selfDrawnRow(
        id: String,
        idPrefix: String,
        symbol: String,
        title: String,
        detail: String?,
        options: [(String, Any)],
        isSelected: @escaping (Any) -> Bool,
        badgeFor: ((Any) -> Bool)? = nil,
        onSelect: @escaping (Any) -> Void
    ) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : MotionToken.ui) {
                expandedRow = expandedRow == id ? nil : id
            }
        } label: {
            menuRow(symbol: symbol, title: title, detail: detail, chevron: expandedRow != id)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier("more-row-\(id)")

        if expandedRow == id {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(options, id: \.0) { label, value in
                    Button {
                        onSelect(value)
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { expandedRow = nil }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: isSelected(value) ? "checkmark" : "circle")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected(value) ? SettingsStore.shared.accent.color : .secondary)
                                .frame(width: 20)
                            Text(label)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                            Spacer(minLength: 8)
                            if let badgeFor, badgeFor(value) {
                                VipBigBadge(size: 18)
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 42)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    // 覆盖 AX：忽略子元素，避免继承父行标签；每个选项独立 label + identifier
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(label))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("\(idPrefix)-option-\(label.replacingOccurrences(of: " ", with: "-"))")
                }
            }
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
        }
    }

    private var menuDivider: some View {
        Divider().padding(.vertical, 6)
    }

    private func quickAction(_ title: String, symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(label)
    }

    private func menuRow(symbol: String, title: String, detail: String?, chevron: Bool, checkmark: Bool = false, symbolColor: Color? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: checkmark ? "checkmark" : symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(checkmark ? Color.primary : (symbolColor ?? SettingsStore.shared.accent.color))
                .frame(width: 24)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let detail {
                Text(detail).font(.caption2).foregroundStyle(.secondary)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 42)
        .contentShape(Rectangle())
    }

    private func closeMoreMenu() {
        withAnimation(reduceMotion ? nil : MotionToken.ui) {
            PlayerStore.shared.moreMenuPresented = false
        }
    }

    private func saveCover() {
        guard !savingCover, let rawURL = URL(string: displayed.coverURL) else {
            toast = "封面地址无效"
            return
        }
        // B 站封面多为 http://i0.hdslb.com/…，ATS 会拦截明文请求（实测报「requires the use of a secure connection」）；同域 https 可直接访问
        var url = rawURL
        if var components = URLComponents(url: rawURL, resolvingAgainstBaseURL: false),
           components.scheme?.lowercased() == "http" {
            components.scheme = "https"
            if let https = components.url { url = https }
        }
        savingCover = true
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                guard let image = UIImage(data: data) else {
                    savingCover = false
                    toast = "封面图片无效"
                    return
                }
                // 用 PHPhotoLibrary 拿真实写入结果，避免权限被拒/写入失败时仍提示「已保存」
                let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
                guard status == .authorized || status == .limited else {
                    savingCover = false
                    toast = "未获得相册权限，封面未保存"
                    NSLog("%@", "[Cover] permission denied status=\(status.rawValue)")
                    return
                }
                do {
                    try await PHPhotoLibrary.shared().performChanges {
                        PHAssetChangeRequest.creationRequestForAsset(from: image)
                    }
                    savingCover = false
                    toast = "封面已保存到相册"
                    NSLog("%@", "[Cover] saved ok bytes=\(data.count) url=\(url.absoluteString)")
                } catch {
                    savingCover = false
                    toast = "保存封面失败：\(error.localizedDescription)"
                    NSLog("%@", "[Cover] save failed error=\(error.localizedDescription)")
                }
            } catch {
                savingCover = false
                toast = "保存封面失败：\(error.localizedDescription)"
                NSLog("%@", "[Cover] download failed error=\(error.localizedDescription)")
            }
        }
    }

    private func downloadTapped() {
        if let task = downloadTask {
            if task.state == .failed || task.state == .paused {
                DownloadManager.shared.pause(task.id)
                toast = "重新开始下载"
            } else if task.state == .finished {
                toast = "已下载，可离线播放"
            } else if task.state == .downloading {
                DownloadManager.shared.pause(task.id)
                toast = "已暂停下载"
            } else {
                toast = "已在下载队列中"
            }
        } else {
            let cid = PlayerStore.shared.selectedPageID ?? (displayed.pages.first?.cid ?? displayed.cid)
            downloadRequest = DownloadRequest(video: displayed, cid: cid > 0 ? cid : nil)
        }
    }

    // MARK: 互动动作（真实接口）

    private func toggleLike() {
        guard !actionInFlight else { return }
        guard AccountStore.shared.isSignedIn else {
            toast = "请先登录后点赞"
            return
        }
        actionInFlight = true
        let target = !liked
        Task {
            let result = await BiliService.shared.likeVideo(aid: displayed.aid, liked: target)
            if result.ok {
                liked = target
                if liked { disliked = false }
                await refreshVideo()
            }
            toast = result.message
            actionInFlight = false
        }
    }

    private func toggleDislike() {
        guard !actionInFlight else { return }
        guard AccountStore.shared.isSignedIn else {
            toast = "请先登录后点踩"
            return
        }
        let target = !disliked
        actionInFlight = true
        Task {
            let result = await BiliService.shared.dislikeVideo(aid: displayed.aid, disliked: target)
            if result.ok {
                disliked = target
                if target { liked = false }
                await refreshVideo()
            }
            toast = result.message
            actionInFlight = false
        }
    }

    private func coinTapped() {
        guard !actionInFlight else { return }
        if coined {
            toast = "已经投过币了"
            return
        }
        guard AccountStore.shared.isSignedIn else {
            toast = "请先登录后投币"
            return
        }
        coinAmount = 1
        coinAlsoLike = false
        showCoinSheet = true
    }

    private func favoriteTapped() {
        guard !actionInFlight else { return }
        guard AccountStore.shared.isSignedIn else {
            toast = "请先登录后收藏"
            return
        }
        if favorited {
            actionInFlight = true
            Task {
                let result = await BiliService.shared.favoriteVideo(aid: displayed.aid, favorite: false)
                if result.ok {
                    favorited = false
                    await refreshVideo()
                }
                toast = result.message
                actionInFlight = false
            }
            return
        }
        if SettingsStore.shared.enableQuickFav {
            actionInFlight = true
            Task {
                let result = await BiliService.shared.favoriteVideo(aid: displayed.aid, favorite: true)
                if result.ok {
                    favorited = true
                    await refreshVideo()
                }
                toast = result.message
                actionInFlight = false
            }
        } else {
            // 防重复点按：加载/呈现期间忽略再次点击
            guard !loadingFolders else { return }
            loadingFolders = true
            Task {
                if AccountStore.shared.profile.mid == 0 {
                    await AccountStore.shared.refreshProfile()
                }
                let mid = AccountStore.shared.profile.mid
                loadingFolders = false
                guard mid > 0 else {
                    toast = "账号信息未就绪，请稍后重试"
                    return
                }
                // 先呈现面板，由 FavoritePickerSheet 自己持有状态并在 .task 中加载收藏夹，
                // 由 FavoritePickerSheet 自行加载收藏夹，避免 sheet 闭包捕获旧值。
                favoritePickerTarget = FavoritePickerTarget(id: mid)
                NSLog("%@", "[FavPicker] open mid=\(mid)")
            }
        }
    }

    private func toggleFollow() {
        guard !actionInFlight else { return }
        guard AccountStore.shared.isSignedIn else {
            toast = "请先登录后关注"
            return
        }
        let mid = displayed.uploader.id
        guard mid > 0 else { return }
        actionInFlight = true
        let target = !followed
        Task {
            let result = await BiliService.shared.followUser(mid: mid, follow: target)
            if result.ok { followed = target }
            toast = result.message
            actionInFlight = false
        }
    }

    // MARK: 详情

    private var detailSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 卡片玻璃透明度已移至 设置 → 主题与外观 → 详情页玻璃（用户要求不在详情页调）
            titleCard
            if displayed.pages.count > 1 {
                collectionCard
            }
            descriptionCard

            if SettingsStore.shared.enableAI, let aiConclusion {
                aiSection(aiConclusion)
            }

            if !related.isEmpty {
                relatedSection
            }
        }
    }

    /// 标题卡：标题、统计行、UP 行 + 已关注按钮（参考 ref_6235）
    private var titleCard: some View {
        let accent = SettingsStore.shared.accent.color
        return DetailGlassCard(cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 14) {
            Text(displayed.title)
                .font(.title3.bold())
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)

                // 标题下方：播放量 / 弹幕数 / 在看数字 / 简化发布时间，紧凑排在同一行
                HStack(spacing: 6) {
                    Label(displayed.viewLabel, systemImage: "play.fill")
                    Label(displayed.danmakuLabel, systemImage: "text.bubble.fill")
                    if let onlineCount, !onlineCount.isEmpty {
                        Label(onlineCount, systemImage: "person.2.fill")
                            .accessibilityIdentifier("detail-online-count")
                    }
                    if !displayed.publishedDateTimeText.isEmpty {
                        Label(displayed.publishedDateTimeText, systemImage: "calendar")
                            .accessibilityIdentifier("detail-published-date")
                    } else if !displayed.relativeDate.isEmpty {
                        Label(displayed.relativeDate, systemImage: "clock.fill")
                    }
                    Spacer(minLength: 0)
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .minimumScaleFactor(0.85)

                HStack(spacing: 10) {
                    NavigationLink(value: Route.user(displayed.uploader)) {
                        HStack(spacing: 10) {
                            AsyncAvatar(url: displayed.uploader.face, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(displayed.uploader.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(nil)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("UP 主 · 点击进入空间")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 4)
                    Button {
                        toggleFollow()
                    } label: {
                        Text(followed ? "✓ 已关注" : "+ 关注")
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(followed && colorScheme == .dark ? Color.white : accent)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 40)
                            .liquidGlassButton(.capsule, selected: followed, accent: accent, insetY: 4)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .fixedSize(horizontal: true, vertical: false)
                    .disabled(actionInFlight)
                    .accessibilityLabel(followed ? "已关注，点击取消关注" : "关注 \(displayed.uploader.name)")
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 合集卡：多 P 视频展示「合集 (N)」，展开后可选分 P
    private var collectionCard: some View {
        let accent = SettingsStore.shared.accent.color
        return DetailGlassCard(cornerRadius: 22) {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { showPages.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Text("合集 (\(displayed.pages.count))")
                            .font(.subheadline.weight(.semibold))
                        Text(displayed.pages.first?.part ?? "分 P")
                            .font(.subheadline)
                            .foregroundStyle(accent.opacity(0.85))
                            .multilineTextAlignment(.center)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Image(systemName: showPages ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(accent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 54)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("合集 \(displayed.pages.count) 个分 P，\(showPages ? "收起" : "展开")")

                if showPages {
                    Divider().padding(.horizontal, 16)
                    VStack(spacing: 2) {
                        ForEach(displayed.pages) { page in
                            Button {
                                selectedPageID = page.cid
                                PlayerStore.shared.play(displayed, pageID: page.cid)
                                toast = "正在播放 \(page.part)"
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: isCurrentPage(page) ? "play.circle.fill" : "play.circle")
                                        .foregroundStyle(isCurrentPage(page) ? accent : .secondary)
                                    Text("P\(page.page) \(page.part)")
                                        .font(.subheadline)
                                        .foregroundStyle(.primary)
                                        .multilineTextAlignment(.center)
                                        .lineLimit(nil)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer()
                                    Text(timeText(page.duration))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableButtonStyle())
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }

    private func aiSection(_ ai: AIConclusion) -> some View {
        DetailGlassCard(cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(SettingsStore.shared.accent.color)
                    Text("AI 总结")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                }
                if !ai.summary.isEmpty {
                    Text(ai.summary)
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !ai.outline.isEmpty {
                    Divider()
                    ForEach(ai.outline) { part in
                        HStack(alignment: .top, spacing: 8) {
                            Text(timeText(part.timestamp))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(SettingsStore.shared.accent.color)
                                .frame(width: 42, alignment: .leading)
                            Text(part.content)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var relatedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "相关推荐")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 12)], spacing: 16) {
                ForEach(related) { video in
                    VideoCard(video: video)
                        // 流式刷新：靠近末尾的卡片进入懒加载网格时预取下一批推荐
                        .task(id: video.id) { await loadMoreRelatedIfNeeded(after: video) }
                }
            }
            // 相关推荐网格底边即滚动底边，滚到底时最后一行卡片紧贴屏幕物理底边
            .id("detail-bottom")

            if isLoadingMoreRelated {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在加载更多推荐…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .accessibilityIdentifier("related-loading-more")
            } else if relatedExhausted, related.count > 8 {
                Text("没有更多推荐了")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .accessibilityIdentifier("related-end")
            }
        }
    }

    /// 相关推荐流式加载：末尾 4 条内的卡片出现时追加下一批（每次 8 条）。
    /// 数据来源：首屏 `/x/web-interface/archive/related` 返回但未展示的余量；余量用完后以当前最后一条推荐为种子
    /// 再请求同一接口，按「当前视频 + 已展示视频」去重并应用推荐过滤，直到接口不再返回新内容。
    @MainActor
    private func loadMoreRelatedIfNeeded(after video: Video) async {
        guard tab == .detail, !related.isEmpty, !relatedExhausted, !isLoadingMoreRelated else { return }
        guard let index = related.firstIndex(where: { $0.id == video.id }) else { return }
        guard index >= related.count - 4 else { return }
        isLoadingMoreRelated = true
        defer { isLoadingMoreRelated = false }
        let batchSize = 8
        var fresh: [Video] = []
        // 最多两轮来源：本地待展示池 → 以当前末尾推荐为种子再取相关推荐
        var attempts = 0
        while fresh.count < batchSize, attempts < 2 {
            attempts += 1
            if relatedPool.isEmpty {
                guard let seed = related.last, seed.aid > 0 else { break }
                let more = await BiliService.shared.relatedVideos(aid: seed.aid)
                guard !Task.isCancelled else { return }
                let filtered = RecommendFilter.apply(more, exemptMids: relatedExemptMids, logTag: "RelatedMore")
                relatedPool = filtered.isEmpty ? more : filtered
                NSLog("%@", "[Related] fetch seedAid=\(seed.aid) returned=\(more.count) usable=\(relatedPool.count)")
            }
            while fresh.count < batchSize, !relatedPool.isEmpty {
                let candidate = relatedPool.removeFirst()
                if candidate.id == displayed.id || candidate.bvid == displayed.bvid { continue }
                guard relatedSeenIDs.insert(candidate.id).inserted else { continue }
                fresh.append(candidate)
            }
            if fresh.isEmpty { break }
        }
        if fresh.isEmpty {
            relatedExhausted = true
            NSLog("%@", "[Related] exhausted total=\(related.count)")
            return
        }
        // 已从待展示池取出并写入已展示集合，直接追加；此处不再因任务取消丢弃 fresh，避免已取出的条目丢失
        withAnimation(reduceMotion ? nil : MotionToken.ui) {
            related.append(contentsOf: fresh)
        }
        NSLog("%@", "[Related] appended=\(fresh.count) total=\(related.count) pending=\(relatedPool.count)")
    }

    private var downloadTask: DownloadTask? {
        DownloadManager.shared.task(for: displayed)
    }

    private var downloadTitle: String {
        guard let task = downloadTask else { return "下载" }
        switch task.state {
        case .finished: return "已下载"
        case .downloading: return "\(Int(task.progress * 100))%"
        case .paused: return "已暂停"
        case .failed: return "重试"
        case .waiting: return "等待"
        }
    }

    private var downloadSymbol: String {
        guard let task = downloadTask else { return "arrow.down.circle" }
        switch task.state {
        case .finished: return "checkmark.circle.fill"
        case .downloading: return "arrow.down.circle.fill"
        case .failed: return "arrow.clockwise.circle"
        case .waiting, .paused: return "pause.circle"
        }
    }

    private func refreshVideo() async {
        if let fresh = await BiliService.shared.video(bvid: displayed.bvid) {
            fetched = fresh
        }
    }

    /// 在收藏夹选择面板里点选某个收藏夹后：关闭面板并调用真实收藏接口
    private func pickFavoriteFolder(_ folder: FavoriteFolder) {
        guard !actionInFlight else { return }
        favoritePickerTarget = nil
        actionInFlight = true
        let targetAid = displayed.aid
        let folderTitle = folder.title
        Task {
            let result = await BiliService.shared.favoriteVideo(
                aid: targetAid,
                favorite: true,
                folderID: folder.id
            )
            if result.ok {
                favorited = true
                await refreshVideo()
                toast = "已收藏到「\(folderTitle)」"
            } else {
                toast = result.message
            }
            actionInFlight = false
        }
    }

    private var coinSheet: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text("《\(displayed.title)》")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                HStack(spacing: 12) {
                    ForEach([1, 2], id: \.self) { amount in
                        Button {
                            coinAmount = amount
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: amount == 1 ? "bitcoinsign.circle" : "bitcoinsign.circle.fill")
                                    .font(.title2)
                                Text("\(amount) 枚硬币")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .liquidGlassButton(.rounded, selected: coinAmount == amount, accent: SettingsStore.shared.accent.color, insetY: 4)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityAddTraits(coinAmount == amount ? .isSelected : [])
                    }
                }
                Toggle("同时点赞", isOn: $coinAlsoLike)
                    .tint(SettingsStore.shared.accent.color)
                    .padding(.horizontal, 4)
                Button {
                    Task { await submitCoin() }
                } label: {
                    HStack(spacing: 6) {
                        if actionInFlight { ProgressView().controlSize(.small) }
                        Text("确认投币")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.glassProminent)
                .disabled(actionInFlight)
                Spacer()
            }
            .padding(18)
            .background(WallpaperBackground())
            .navigationTitle("投币")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { showCoinSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func submitCoin() async {
        guard !actionInFlight else { return }
        actionInFlight = true
        let result = await BiliService.shared.coinVideo(
            aid: displayed.aid,
            multiply: coinAmount,
            alsoLike: coinAlsoLike
        )
        if result.ok {
            coined = true
            if coinAlsoLike { liked = true }
            await refreshVideo()
            await AccountStore.shared.refreshProfile()
        }
        actionInFlight = false
        showCoinSheet = false
        toast = result.message
    }

    /// 简介卡：标题 + 展开/收起、简介正文、标签胶囊（参考 ref_6235）
    private var descriptionCard: some View {
        let accent = SettingsStore.shared.accent.color
        let hasDescription = !displayed.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return DetailGlassCard(cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("简介")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Spacer()
                    Button {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { descriptionExpanded.toggle() }
                    } label: {
                        Image(systemName: descriptionExpanded ? "chevron.up" : "chevron.down")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(descriptionExpanded ? "收起简介" : "展开简介")
                }

                if hasDescription {
                    Text(displayed.description)
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.85))
                        .lineLimit(descriptionExpanded ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("暂无简介")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let bgmText, !bgmText.isEmpty {
                    // 简介中的 BGM：接口无 bgm 标签时不显示，不占位不编造
                    Text(bgmText)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(accent)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(accent.opacity(0.30), lineWidth: 0.8)
                        )
                        .accessibilityIdentifier("detail-bgm")
                }

                if !tags.isEmpty {
                    // 流式换行：标签在卡片内容宽度内逐行排列，不再横向滚动/溢出
                    FlowLayout(spacing: 8, rowSpacing: 8) {
                        ForEach(tags, id: \.self) { tag in
                            Text("# \(tag)")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(accent)
                                .multilineTextAlignment(.leading)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 32)
                                .frame(maxWidth: 260, alignment: .leading)
                                .overlay(Capsule().stroke(accent.opacity(0.45), lineWidth: 1))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("detail-tags-flow")
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func isCurrentPage(_ page: VideoPage) -> Bool {
        if let selectedPageID { return selectedPageID == page.cid }
        return page.cid == displayed.pages.first?.cid
    }
}

// MARK: - 详情 / 评论左右滑切换

enum DetailSwipeDirection {
    case previous
    case next
}

/// 仅在播放器下方的详情/评论内容区生效的横向滑动识别：
/// - 通过内容区背景锚点在屏幕中的矩形过滤触摸，不覆盖播放器、顶部胶囊或底部操作栏；
/// - 起始点位于左缘 28pt 返回区时拒绝，交给 EdgeSwipeBackRegistry 的 UIScreenEdgePanGestureRecognizer；
/// - 触摸落在可横向滚动的嵌套 UIScrollView（评论多图横滑条、表情条等）时拒绝，避免误切页签；
/// - 与纵向 ScrollView 手势同时识别，只有位移明显横向（|dx| > 1.5|dy| 且 |dx| ≥ 60pt）才在结束时触发。
private struct DetailTabSwipeAnchor: UIViewRepresentable {
    let onSwipe: (DetailSwipeDirection) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSwipe: onSwipe)
    }

    func makeUIView(context: Context) -> DetailSwipeAnchorView {
        let view = DetailSwipeAnchorView()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.isUserInteractionEnabled = false
        view.onMoveToWindow = { [weak coordinator = context.coordinator] anchor in
            coordinator?.attach(anchor: anchor)
        }
        return view
    }

    func updateUIView(_ uiView: DetailSwipeAnchorView, context: Context) {
        context.coordinator.onSwipe = onSwipe
        context.coordinator.attach(anchor: uiView)
    }

    static func dismantleUIView(_ uiView: DetailSwipeAnchorView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onSwipe: (DetailSwipeDirection) -> Void
        private weak var anchorView: UIView?
        private weak var pan: UIPanGestureRecognizer?
        private weak var hostView: UIView?
        private var attached = false
        private var installing = false

        init(onSwipe: @escaping (DetailSwipeDirection) -> Void) {
            self.onSwipe = onSwipe
        }

        func attach(anchor: UIView) {
            anchorView = anchor
            guard !attached, !installing else { return }
            installing = true
            DispatchQueue.main.async { [weak self, weak anchor] in
                guard let self else { return }
                self.installing = false
                guard !self.attached, let anchor, anchor.window != nil else { return }
                guard let host = Self.findHostView(from: anchor) else { return }
                let pan = UIPanGestureRecognizer(target: self, action: #selector(self.handlePan(_:)))
                pan.minimumNumberOfTouches = 1
                pan.maximumNumberOfTouches = 1
                pan.cancelsTouchesInView = false
                pan.delaysTouchesBegan = false
                pan.delegate = self
                host.addGestureRecognizer(pan)
                self.pan = pan
                self.hostView = host
                self.attached = true
            }
        }

        func detach() {
            if let pan {
                pan.view?.removeGestureRecognizer(pan)
            }
            pan = nil
            hostView = nil
            attached = false
            installing = false
        }

        @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard gesture.state == .ended, let host = gesture.view else { return }
            let translation = gesture.translation(in: host)
            guard abs(translation.x) > abs(translation.y) * 1.5,
                  abs(translation.x) >= 60 else { return }
            onSwipe(translation.x < 0 ? .next : .previous)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let anchor = anchorView, anchor.window != nil else { return false }
            let location = touch.location(in: nil)
            let region = anchor.convert(anchor.bounds, to: nil)
            guard region.width > 0, region.height > 0, region.contains(location) else { return false }
            // 左缘返回区：交给全局 UIScreenEdgePanGestureRecognizer，避免同一次滑动既返回又切页签
            guard location.x >= 28 else { return false }
            // 排除嵌套横向 ScrollView（评论多图横向列表等）上的滑动，避免抢占横向滚动
            if let touched = touch.view {
                var current: UIView? = touched
                while let view = current {
                    if let scroll = view as? UIScrollView,
                       scroll !== hostView,
                       scroll.contentSize.width > scroll.bounds.width + 2 {
                        return false
                    }
                    current = view.superview
                }
            }
            return true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            // 与详情页纵向 ScrollView 并行识别；纵向滚动仍由 ScrollView 正常处理
            true
        }

        private static func findHostView(from anchor: UIView) -> UIView? {
            var view = anchor.superview
            while let current = view {
                if let scroll = current as? UIScrollView { return scroll }
                view = current.superview
            }
            return anchor.window
        }
    }
}

private final class DetailSwipeAnchorView: UIView {
    var onMoveToWindow: ((UIView) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { onMoveToWindow?(self) }
    }
}

/// 详情页播放器区：高度随滚动在 60% → 30% 屏高之间连续收起（跟手、无跳变），滚回顶部恢复；
/// 竖屏视频按真实宽高比等比收缩宽度，横屏视频不受收起影响（自然高度已小于 30% 屏高）。
private struct DetailPlayerSection: View {
    let scrollState: DetailScrollState
    let aspectRatio: CGFloat
    let video: Video

    var body: some View {
        let screen = UIScreen.main.bounds.size
        let contentWidth = max(1, screen.width - 28)
        let naturalHeight = contentWidth / aspectRatio
        // 展开上限 60% 屏高；收起目标 30% 屏高（横向视频自然高度更矮时不额外压缩）
        let expanded = min(naturalHeight, screen.height * 0.6)
        let collapsedTarget = min(naturalHeight, screen.height * 0.3)
        // 前 180pt 滚动距离内线性收起，直接映射滚动偏移（无动画插值 = 跟手连续）
        let progress = min(max(scrollState.offset / 180, 0), 1)
        let height = expanded - (expanded - collapsedTarget) * progress
        let width = min(contentWidth, height * aspectRatio)
        return PlayerView(video: video)
            .frame(width: width, height: height)
            // 阶段 6：播放器横向铺满到屏幕左右边缘，抵消详情页 VStack 的 14pt 左右内边距
            .padding(.horizontal, -14)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("player-edge-to-edge")
    }
}
