import SwiftUI
import UIKit
import Photos

/// 收藏夹选择面板的呈现载体：mid 随 item 一起传入 `.sheet(item:)`，不依赖 sheet 闭包捕获 @State
struct FavoritePickerTarget: Identifiable, Equatable {
    let id: Int
}

/// 视频详情：播放器 + 弹幕 + 详情/评论分段 + 互动操作 + 分 P 列表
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
    @State private var aiConclusion: AIConclusion?
    @State private var favoritePickerTarget: FavoritePickerTarget?
    @State private var showShareSheet = false
    @State private var loadingFolders = false
    @State private var tags: [String] = []
    @State private var showCoinSheet = false
    @State private var coinAmount = 1
    @State private var coinAlsoLike = false
    @State private var followed = false
    @State private var collapsedVideo = false
    @State private var showPages = false
    @State private var showDanmakuSettings = false
    @State private var savingCover = false
    @State private var inWatchLater = false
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
    @Namespace private var detailTabNamespace

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }
    private var displayed: Video { fetched ?? video }

    var body: some View {
        GeometryReader { proxy in
        let topInset = proxy.safeAreaInsets.top
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                // 标题栏与播放器无缝贴合：同一 VStack(spacing: 0)，标题栏背景连续过渡到视频画面
                VStack(spacing: 0) {
                    topBar(topInset: topInset)
                    if collapsedVideo {
                        collapsedBar
                            .padding(.top, 14)
                    } else {
                        playerSection
                    }
                }
                // 与 VStack 其它间距一致，统一 14pt
                tabPills
                // 详情/评论切换跟随胶囊位置：详情在左、评论在右，
                // 切到评论从右滑入、切回详情从左滑入，与胶囊高亮滑动方向一致。
                Group {
                    if tab == .detail {
                        detailSection
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .leading)))
                    } else {
                        CommentsView(aid: displayed.aid, showsHeader: false)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .trailing)))
                    }
                }
                .animation(reduceMotion ? nil : MotionToken.ui, value: tab)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 40)
        }
        .ignoresSafeArea(.container, edges: .top)
        .background {
            // 沉浸背景：视频实时取色 + 视频封面模糊铺底，详情与评论两个 tab 共用，切换无断层
            VideoAmbientBackground()
            CoverImage(url: displayed.coverURL, cornerRadius: 0)
                .blur(radius: 24)
                .opacity(0.45)
                .overlay(Color(uiColor: .systemBackground).opacity(0.12))
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        // 屏幕左缘向右滑返回上一页；纵向滑动仍交给 ScrollView 滚动，播放器区域内左右滑由播放器自己处理
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard value.startLocation.x < 44,
                          value.translation.width > 90,
                          abs(value.translation.width) > abs(value.translation.height) * 1.6 else { return }
                    dismiss()
                }
        )
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if tab == .detail {
                bottomActionBar
            } else {
                commentBar
            }
        }
        .overlay(alignment: .topTrailing) {
            moreMenuLayer
        }
        .sheet(isPresented: $showDanmakuSettings) {
            NavigationStack {
                DanmakuSettingsView()
            }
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
                    .padding(.bottom, 76)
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
                PlayerStore.shared.fullscreenPresented = true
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
            if let fresh = await BiliService.shared.video(bvid: video.bvid) {
                fetched = fresh
            }
            tags = await BiliService.shared.videoTags(bvid: video.bvid)
            let aid = displayed.aid > 0 ? displayed.aid : video.aid
            if aid > 0, AccountStore.shared.isSignedIn,
               let relation = await BiliService.shared.videoRelation(aid: aid) {
                liked = relation.liked
                disliked = relation.disliked
                coined = relation.coin > 0
                favorited = relation.favorited
            }
            if displayed.uploader.id > 0, AccountStore.shared.isSignedIn {
                followed = await BiliService.shared.relationStatus(mid: displayed.uploader.id) ?? false
            }
            if aid > 0 {
                let list = await BiliService.shared.relatedVideos(aid: aid)
                var base = list.filter { $0.bvid != displayed.bvid && $0.id != displayed.id }
                // 应用推荐过滤规则到相关推荐（标题/分区关键词、时长、播放量、已关注 UP 豁免）
                var exemptMids: Set<Int> = []
                if SettingsStore.shared.recommendExemptFollowed, AccountStore.shared.isSignedIn {
                    exemptMids = await BiliService.shared.followingMids(mid: AccountStore.shared.profile.mid)
                }
                let filtered = await MainActor.run { RecommendFilter.apply(base, exemptMids: exemptMids, logTag: "Related") }
                // 过滤后为空则保留原列表（前 8 条），避免相关推荐区消失
                if filtered.isEmpty {
                    base = Array(base.prefix(8))
                    related = base
                    NSLog("%@", "[Related] filter produced empty; kept original count=\(base.count)")
                } else {
                    related = Array(filtered.prefix(8))
                }
            }
            if SettingsStore.shared.enableAI {
                let cid = displayed.cid > 0 ? displayed.cid : (displayed.pages.first?.cid ?? 0)
                aiConclusion = await BiliService.shared.aiConclusion(
                    bvid: displayed.bvid,
                    cid: cid,
                    upMid: displayed.uploader.id
                )
            }
        }
        .task(id: toast) {
            // toast 自动消失：2.2 秒后清空，transition 由 .animation(value:) 驱动
            guard let message = toast else { return }
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled, toast == message else { return }
            withAnimation(reduceMotion ? nil : MotionToken.ui) { toast = nil }
        }
        .onAppear {
            VideoTintSampler.shared.start()
            UIDevice.current.beginGeneratingDeviceOrientationNotifications()
            // 进入页面时设备已经横置且是常规横屏视频：直接进入全屏播放
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                let o = UIDevice.current.orientation
                if (o == .landscapeLeft || o == .landscapeRight), isHorizontalVideo, !PlayerStore.shared.fullscreenPresented {
                    PlayerStore.shared.fullscreenPresented = true
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
            let o = UIDevice.current.orientation
            guard o == .landscapeLeft || o == .landscapeRight else { return }
            guard isHorizontalVideo, !PlayerStore.shared.fullscreenPresented else { return }
            PlayerStore.shared.fullscreenPresented = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .biliPlusOpenComments)) { _ in
            tab = .comments
            PlayerStore.shared.pendingOpenComments = false
        }
        .onDisappear {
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
    }

    private var selectedPillFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.24) : Color(uiColor: .systemBackground)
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
        let w = displayed.dimensionWidth
        let h = displayed.dimensionHeight
        guard w > 0, h > 0 else { return PlayerStore.shared.streamAspectRatio ?? (16 / 9) }
        return CGFloat(w) / CGFloat(h)
    }

    /// 常规横屏视频（或尺寸未知按 16:9 处理）；竖屏视频横置设备时不自动全屏。
    private var isHorizontalVideo: Bool {
        let w = displayed.dimensionWidth
        let h = displayed.dimensionHeight
        guard w > 0, h > 0 else { return true }
        return w >= h
    }

    private var playerSection: some View {
        PlayerView(video: displayed)
            .aspectRatio(playerAspectRatio, contentMode: .fit)
            // 阶段 6：播放器横向铺满到屏幕左右边缘，抵消详情页 VStack 的 14pt 左右内边距
            .padding(.horizontal, -14)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("player-edge-to-edge")
    }

    /// 收起视频区域：只保留一条紧凑控制条，音频继续播放
    private var collapsedBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .foregroundStyle(SettingsStore.shared.accent.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(displayed.title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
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
            .buttonStyle(.plain)
            .accessibilityLabel(PlayerStore.shared.isPlaying ? "暂停" : "播放")
            Button {
                withAnimation(reduceMotion ? nil : MotionToken.ui) { collapsedVideo = false }
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("展开视频区域")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .appSurfaceBorder(cornerRadius: 20)
    }

    // MARK: 玻璃胶囊分段「详情 / 评论 N」（参考 ref_6235）

    private var tabPills: some View {
        HStack(spacing: 2) {
            ForEach(DetailTab.allCases) { item in
                Button {
                    withAnimation(reduceMotion ? nil : MotionToken.lens) {
                        tab = item
                    }
                } label: {
                    // 选中印记与文字在同一按钮 frame 内同心对齐，保证上下居中
                    Text(tabTitle(item))
                        .font(.subheadline.weight(tab == item ? .semibold : .regular))
                        .frame(maxWidth: .infinity, alignment: .center)
                    .frame(height: 44)
                    .contentShape(Capsule())
                }
                .buttonStyle(
                    LiquidGlassTabButtonStyle(
                        selected: tab == item,
                        accent: SettingsStore.shared.accent.color,
                        expandX: 2,
                        expandY: 2,
                        namespace: detailTabNamespace,
                        matchedID: "detailTabPill",
                        unselectedColor: Color.primary.opacity(0.78)
                    )
                )
            }
        }
        .frame(height: 44)
        // 沉浸玻璃底：降低遮挡层，让视频取色与封面透出；与详情卡片材质一致
        .background {
            ZStack {
                Capsule().fill(Color(uiColor: .systemBackground).opacity((1 - SettingsStore.shared.detailCardGlassOpacity) * 0.55))
                Capsule().glassEffect(Glass.regular.interactive(true), in: Capsule())
            }
        }
        .overlay {
            Capsule().stroke(Color(uiColor: .separator), lineWidth: 0.5)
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
                        .lineLimit(1)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .contentShape(Capsule())
            }
            .buttonStyle(PressableButtonStyle())
            .appGlass(.capsule, chrome: true)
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
            .appGlass(.capsule, chrome: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        // 底部操作栏浮在沉浸背景之上，不带白底，透出视频取色
        .background {
            Capsule().fill(.clear)
        }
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
            .liquidGlassButton(.capsule, selected: active, accent: SettingsStore.shared.accent.color, insetY: 4)
            .scaleEffect(reduceMotion ? 1 : (active ? 1.06 : 1))
            .animation(reduceMotion ? nil : MotionToken.lens, value: active)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
                        let result: ActionResult = inWatchLater
                            ? await BiliService.shared.removeFromWatchLater(aid: displayed.aid)
                            : await BiliService.shared.addToWatchLater(aid: displayed.aid, bvid: displayed.bvid)
                        if result.ok { inWatchLater.toggle() }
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
                                .font(.body)
                                .foregroundStyle(.primary)
                            Spacer(minLength: 8)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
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
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(label)
    }

    private func menuRow(symbol: String, title: String, detail: String?, chevron: Bool, checkmark: Bool = false, symbolColor: Color? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: checkmark ? "checkmark" : symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(checkmark ? Color.primary : (symbolColor ?? SettingsStore.shared.accent.color))
                .frame(width: 24)
            Text(title)
                .font(.body)
                .foregroundStyle(.primary)
                .lineLimit(1)
            Spacer(minLength: 8)
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 46)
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
            let quality = SettingsStore.shared.downloadQuality
            let cid = PlayerStore.shared.selectedPageID ?? (displayed.pages.first?.cid ?? displayed.cid)
            DownloadManager.shared.enqueue(displayed, cid: cid > 0 ? cid : nil, quality: quality)
            toast = "已开始下载 \(quality)"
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
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 12) {
                    Label(displayed.viewLabel, systemImage: "play.fill")
                    Label(displayed.danmakuLabel, systemImage: "text.bubble.fill")
                    Label(displayed.relativeDate.isEmpty ? "刚刚" : displayed.relativeDate, systemImage: "clock.fill")
                    Spacer(minLength: 0)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

                HStack(spacing: 10) {
                    NavigationLink(value: Route.user(displayed.uploader)) {
                        HStack(spacing: 10) {
                            AsyncAvatar(url: displayed.uploader.face, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(displayed.uploader.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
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
                            .foregroundStyle(accent)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 40)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().stroke(accent.opacity(0.35), lineWidth: 1))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())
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
                            .lineLimit(1)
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
                                        .lineLimit(1)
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
                }
            }
        }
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
                            .background(
                                Color(uiColor: coinAmount == amount ? .tertiarySystemFill : .secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(
                                        coinAmount == amount ? SettingsStore.shared.accent.color : Color(uiColor: .separator),
                                        lineWidth: coinAmount == amount ? 1.5 : 0.5
                                    )
                            )
                        }
                        .buttonStyle(.plain)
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
                .buttonStyle(.borderedProminent)
                .tint(SettingsStore.shared.accent.fillColor)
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

                if !tags.isEmpty {
                    // 流式换行：标签在卡片内容宽度内逐行排列，不再横向滚动/溢出
                    FlowLayout(spacing: 8, rowSpacing: 8) {
                        ForEach(tags, id: \.self) { tag in
                            Text("# \(tag)")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(accent)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 32, maxHeight: 32)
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
