import SwiftUI
import UIKit
import AVFoundation
import AVKit
import Combine

/// 播放器：AVPlayerLayer + 弹幕层 + 控件层。封面始终作为兜底背景，视频源不可用时不会黑屏。
struct PlayerView: View {
    let video: Video
    var pgcEpisode: BangumiEpisode? = nil
    var seasonID: Int? = nil

    private var player: AVPlayer { PlayerStore.shared.player }
    @State private var timeObserver: Any?
    @State private var lastProgressSave: Date = .distantPast
    @State private var selectedQuality = SettingsStore.shared.defaultQuality
    @State private var qualities: [PlayQuality] = [
        PlayQuality(qn: 80, label: "1080P"),
        PlayQuality(qn: 64, label: "720P"),
        PlayQuality(qn: 32, label: "480P"),
        PlayQuality(qn: 16, label: "360P"),
    ]
    @State private var isLoadingStream = false
    @State private var streamError = false
    @State private var streamErrorText = "视频源加载失败，点按重试"
    @State private var playbackStarted = false
    @State private var loadWatchdog: Task<Void, Never>?
    @State private var loadGeneration = 0
    @State private var actionNotice: String?
    /// 手势调节期间的实时轻量提示：松手即清，不与自动播放控件重叠
    @State private var gestureHint: String?
    /// 横向滑动调进度的实时预览位置（松手才真正 seek，避免拖动中反复 seek 卡顿）
    @State private var dragSeekPreview: Double?
    /// 横向滑动调进度的起点（手势开始时的播放位置）
    @State private var dragSeekBase: Double?
    @State private var danmakuRefreshing = false
    @State private var downloadRequest: DownloadRequest?
    @State private var sponsorSegments: [SponsorSegment] = []
    /// 高能进度条：看点片段（type==2），无数据时为空
    @State private var viewPoints: [ViewPoint] = []
    @State private var showViewPointList = false
    /// 上下滑调亮度前的原始亮度，离开播放器时恢复
    @State private var brightnessBeforeGesture: CGFloat?
    @State private var lastSkipKey = ""
    @State private var showDanmakuComposer = false
    @State private var showReport = false
    @State private var reportReason = 6
    @State private var reportDetail = ""
    @State private var streamRetryCount = 0
    /// 仅测试用启动参数 --force-muxed-play：直接走 html5 合流播放分支，验证 muxed 时长回填
    @State private var preferMuxed = ProcessInfo.processInfo.arguments.contains("--force-muxed-play")
    @State private var audioQuality = SettingsStore.shared.defaultAudioQuality
    @State private var controlsVisible = true
    @State private var hideControlsTask: Task<Void, Never>?
    @State private var showVolumeSlider = false
    /// 音量滑块 3 秒无操作自动收起（交互时重置计时）
    @State private var volumeSliderHideTask: Task<Void, Never>?
    @State private var isScrubbing = false
    @State private var scrubValue: Double = 0
    /// 用户主动 seek 的目标值：缓冲到位前固定显示目标，避免 timeObserver 用旧进度把进度条弹回
    @State private var pendingSeekTarget: Double?
    @State private var pendingSeekWatchdog: Task<Void, Never>?
    @State private var pipRequested = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var currentCID: Int {
        PlayerStore.shared.selectedPageID ?? video.cid
    }

    /// 稍后再看真实状态（与服务端同步，跨菜单/详情页共用）
    private var inWatchLater: Bool {
        WatchLaterStore.shared.state(aid: video.aid, bvid: video.bvid) ?? false
    }

    /// 进度条画面预览上下文：本地离线文件不请求在线预览；详情页竖屏缩略图高度上限 50pt
    private var seekPreviewContext: SeekPreviewContext? {
        guard SettingsStore.shared.showSeekPreview else { return nil }
        let cid = currentCID
        guard cid > 0, !video.bvid.isEmpty else { return nil }
        if DownloadManager.shared.localURL(for: video, cid: cid) != nil { return nil }
        return SeekPreviewContext(bvid: video.bvid, cid: cid, preferredHeight: 50)
    }

    private var currentQualityLabel: String {
        qualities.first { $0.qn == selectedQuality }?.label ?? "1080P"
    }

    private var streamTaskKey: String {
        "\(currentCID)-\(selectedQuality)-\(pgcEpisode?.id ?? 0)-\(audioQuality)"
    }

    /// 字幕加载任务键：分 P、开关或所选轨道变化时重新加载
    private var subtitleTaskKey: String {
        "\(currentCID)-\(SettingsStore.shared.subtitleEnabled ? 1 : 0)-\(PlayerStore.shared.subtitleTrackID ?? "auto")"
    }

    private var reportSheet: some View {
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
                                aid: video.aid,
                                reason: reason,
                                content: detail.isEmpty ? nil : detail
                            )
                            showNotice(result.message)
                        }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    /// 视频源本身是否横屏（真实流宽高比优先，其次接口 dimension）。
    /// 竖屏视频全屏不强制旋转设备，避免布局错乱与恢复不了。
    private var isHorizontalSource: Bool {
        if let ratio = PlayerStore.shared.streamAspectRatio, ratio.isFinite, ratio > 0 {
            return ratio >= 1
        }
        let w = video.dimensionWidth
        let h = video.dimensionHeight
        guard w > 0, h > 0 else { return true }
        return w >= h
    }

    private var displayedPosition: Double {
        isScrubbing ? scrubValue : (dragSeekPreview ?? pendingSeekTarget ?? PlayerStore.shared.position)
    }

    private var volumeSymbol: String {
        let volume = PlayerStore.shared.volume
        if volume <= 0.01 { return "speaker.slash.fill" }
        if volume < 0.5 { return "speaker.wave.1.fill" }
        return "speaker.wave.3.fill"
    }

    var body: some View {
        playerStage
    }

    private var stageContent: some View {
        ZStack {
            DanmakuRefreshObserver(onRefresh: refreshDanmakuFromNotification)
            // 1. 视频画面：系统播放器只负责渲染（自定义叠层控件接管交互）。
            // 听视频模式由 RootTabView 的独立全屏页呈现，这里不再切换封面壳。
            SystemPlayerView(
                player: player,
                allowsPiP: true,
                audioOnly: PlayerStore.shared.audioOnly,
                showsControls: false,
                pipRequested: pipRequested,
                suspendRendering: PlayerStore.shared.fullscreenPresented,
                role: .detail
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 3. 弹幕层与字幕层（叠加在系统播放器之上；弹幕仅在首帧真正开始播放后渲染）
            if !streamError {
                if playbackStarted {
                    // 弹幕数据放在 PlayerStore：全屏播放器复用同一份，进入/退出全屏都不丢弹幕；
                    // 逐帧时钟由 DanmakuCanvas 的 CADisplayLink 读取 AVPlayer，不触发本页 body 重算
                    DanmakuOverlay(items: PlayerStore.shared.danmakuItems)
                        .allowsHitTesting(SettingsStore.shared.danmakuTapEnabled)
                }
                if SettingsStore.shared.subtitleEnabled {
                    PlayerPositionReader { current in
                        if !PlayerStore.shared.subtitleLines.isEmpty {
                            VStack {
                                Spacer()
                                SubtitleOverlay(
                                    lines: PlayerStore.shared.subtitleLines,
                                    position: isScrubbing ? scrubValue : (pendingSeekTarget ?? current)
                                )
                                .padding(.bottom, 60)
                                .padding(.horizontal, 20)
                            }
                            .allowsHitTesting(false)
                        }
                    }
                }
            }

            // 2.5 仅视频背景区域接收手势：单击显隐控件、双击快进/快退、横向滑调进度、竖向滑调亮度/音量。
            // 放在控件层之下，拖动 Slider 或点按钮不会被父级手势误判。
            // SwiftUI DragGesture 在详情页纵向 ScrollView 内抢不到垂直滑动，改用 UIKit 手势捕获器
            GeometryReader { stageGeo in
                PlayerGestureCatcher(
                    onDragChanged: { translation, location, startLocation in
                        handlePlayerDragChanged(translation, location: location, startLocation: startLocation, in: stageGeo.size)
                    },
                    onDragEnd: { translation, location, startLocation in
                        handlePlayerDragEnded(translation, location: location, startLocation: startLocation, in: stageGeo.size)
                    },
                    onDragCancelled: {
                        clearGestureHint()
                    },
                    onLongPress: { pressing in
                        handleLongPress(pressing)
                    }
                )
                .frame(width: stageGeo.size.width, height: stageGeo.size.height)
                .contentShape(Rectangle())
                .simultaneousGesture(
                    // 双击优先于单击：ExclusiveGesture 等双击判定失败后才触发单击显隐控件
                    SpatialTapGesture(count: 2)
                        .onEnded { value in handleDoubleTap(at: value.location.x, width: stageGeo.size.width) }
                        .exclusively(before: SpatialTapGesture(count: 1)
                            .onEnded { _ in toggleControls() })
                )
            }

            // 3. 加载 / 失败状态
            if isLoadingStream {
                HStack(spacing: 8) {
                    ProgressView().tint(.white)
                    Text("正在获取视频…").font(.caption.weight(.medium))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .glassBadge(.capsule, onMedia: true)
                .allowsHitTesting(false)
            } else if streamError {
                Button {
                    Task { await loadStream(cid: currentCID, forceMuxed: true) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text(streamErrorText)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                }
                .buttonStyle(PressableButtonStyle())
                .appGlass(.capsule, onMedia: true)
                .accessibilityLabel(streamErrorText)
            }

            // 4. 自定义叠层控件：常驻视图树、只改透明度，避免每次显隐控件都整树重建（横竖屏切换更顺滑）
            customControls
                .opacity(!streamError && !isLoadingStream && controlsVisible ? 1 : 0)
                .allowsHitTesting(!streamError && !isLoadingStream && controlsVisible)
                .animation(reduceMotion ? nil : MotionToken.fade, value: controlsVisible)

            // 手势调节提示：实时跟手、松手即消失；位于画面上部，不与底部自动控件重叠。
            if let gestureHint {
                Text(gestureHint)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassBadge(.capsule, onMedia: true)
                    .allowsHitTesting(false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(gestureHint)
                    .accessibilityIdentifier("player-gesture-hint")
            }

            if let actionNotice {
                Text(actionNotice)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassBadge(.capsule, onMedia: true)
                    .allowsHitTesting(false)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(reduceMotion ? MotionToken.fade : .snappy(duration: 0.22), value: actionNotice)
        .clipped()
    }

    private func applyBehaviors<V: View>(_ content: V) -> some View {
        applyTaskBehaviors(applyLifecycleBehaviors(applySheetBehaviors(content)))
    }

    private func applySheetBehaviors<V: View>(_ content: V) -> some View {
        content
        .fullScreenCover(isPresented: Binding(
            get: { PlayerStore.shared.fullscreenPresented },
            set: { PlayerStore.shared.fullscreenPresented = $0 }
        )) {
            FullscreenPlayerView(video: video, allowsLandscape: isHorizontalSource)
        }
        .modifier(DownloadSheetModifier(request: $downloadRequest))
        .sheet(isPresented: $showReport) { reportSheet }
        .sheet(isPresented: $showDanmakuComposer) {
            DanmakuComposerView(
                bvid: video.bvid,
                cid: currentCID,
                position: PlayerStore.shared.position
            ) { item in
                if let item {
                    PlayerStore.shared.danmakuItems.append(item)
                    showNotice("弹幕已发送")
                }
            }
        }
        .sheet(isPresented: $showViewPointList) {
            viewPointListSheet
        }
    }

    private func applyLifecycleBehaviors<V: View>(_ content: V) -> some View {
        content
        .preferredColorScheme(SettingsStore.shared.darkPlayer ? .dark : nil)
        .onChange(of: showVolumeSlider) { _, shown in
            scheduleVolumeSliderHide()
            if shown { revealControls() }
        }
        .onDisappear {
            volumeSliderHideTask?.cancel()
            volumeSliderHideTask = nil
        }
        .onAppear {
            setupPlayer()
            if ProcessInfo.processInfo.arguments.contains("--screenshot-danmaku-off") {
                PlayerStore.shared.showDanmaku = false
            }
            // 探针：注入 mock 看点验证进度条高亮渲染与看点列表跳转（仅测试参数）
            _ = applyInjectedViewPointsIfNeeded()
            syncMenuBridge()
            hideControlsLater()
            #if DEBUG
            // UI 自动化探针：在画面上直接驱动一次亮度手势，验证提示实时显示、松手即消失
            if ProcessInfo.processInfo.arguments.contains("--probe-gesture-hint") {
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(4))
                    // 左半屏竖向亮度手势探针：提示居中实时显示，控件临时隐藏，松手即清
                    handlePlayerDragChanged(CGSize(width: 0, height: -120), location: CGPoint(x: 60, y: 200), startLocation: CGPoint(x: 60, y: 200), in: CGSize(width: 400, height: 300))
                    try? await Task.sleep(for: .seconds(8))
                    clearGestureHint()
                    revealControls()
                }
            }
            #endif
            if ProcessInfo.processInfo.arguments.contains("--probe-player-interactions") {
                Task { @MainActor in
                    var waited = 0
                    while !playbackStarted && waited < 150 {
                        try? await Task.sleep(for: .milliseconds(100))
                        waited += 1
                    }
                    NSLog("%@", "[PlayerProbe] firstFrame=\(playbackStarted) waited=\(Double(waited) / 10.0)s")
                    guard playbackStarted else { return }
                    PlayerStore.shared.setSpeed(1.5)
                    try? await Task.sleep(for: .milliseconds(500))
                    PlayerStore.shared.applyLongPressSpeed(true)
                    try? await Task.sleep(for: .milliseconds(500))
                    PlayerStore.shared.applyLongPressSpeed(false)
                    PlayerStore.shared.showDanmaku.toggle()
                    try? await Task.sleep(for: .milliseconds(400))
                    PlayerStore.shared.showDanmaku.toggle()
                    PlayerStore.shared.toggle()
                    try? await Task.sleep(for: .seconds(2))
                    PlayerStore.shared.toggle()
                    try? await Task.sleep(for: .seconds(14))
                    NSLog("%@", "[PlayerProbe] after-interactions playbackStarted=\(playbackStarted) streamError=\(streamError) isLoading=\(isLoadingStream) rate=\(player.rate)")
                }
            }
        }
        .onChange(of: playbackStarted) { _, started in
            if started { hideControlsLater() }
        }
        // 只读诊断：首帧起播后展开音量滑块，用于截图核对左侧留白与 3 秒自动收起
        .onChange(of: playbackStarted) { _, started in
            guard started, ProcessInfo.processInfo.arguments.contains("--probe-volume") else { return }
            withAnimation(reduceMotion ? nil : MotionToken.ui) { showVolumeSlider = true }
        }
        // UI 自动化探针：验证提交 seek 后进度条立即停在目标值、不回弹到旧进度
        .onChange(of: playbackStarted) { _, started in
            guard started, ProcessInfo.processInfo.arguments.contains("--probe-seek") else { return }
            Task { @MainActor in
                seekTo(60)
                NSLog("%@", String(format: "[SeekProbe] submit displayed=%.2f pending=%.2f actual=%.2f", displayedPosition, pendingSeekTarget ?? -1, player.currentTime().seconds))
                try? await Task.sleep(for: .milliseconds(200))
                NSLog("%@", String(format: "[SeekProbe] t+0.2 displayed=%.2f pending=%.2f actual=%.2f", displayedPosition, pendingSeekTarget ?? -1, player.currentTime().seconds))
                try? await Task.sleep(for: .seconds(2))
                NSLog("%@", String(format: "[SeekProbe] t+2.2 displayed=%.2f pending=%.2f actual=%.2f", displayedPosition, pendingSeekTarget ?? -1, player.currentTime().seconds))
            }
        }
        .onChange(of: selectedQuality) { _, _ in syncMenuBridge() }
        .onChange(of: audioQuality) { _, _ in syncMenuBridge() }
        .onChange(of: qualities) { _, _ in syncMenuBridge() }
        .onChange(of: PlayerStore.shared.composerRequestToken) { _, _ in
            showDanmakuComposer = true
        }
        .onChange(of: PlayerStore.shared.viewPointListRequestToken) { _, _ in
            showViewPointList = true
        }
        .onChange(of: PlayerStore.shared.isPlaying) { _, playing in
            if playing { hideControlsLater() } else { hideControlsTask?.cancel() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .biliPlusSleepTimerFired)) { _ in
            controlsVisible = true
            showNotice("定时已到，已暂停播放")
        }
    }

    private func applyTaskBehaviors<V: View>(_ content: V) -> some View {
        content
        .task(id: streamTaskKey) {
            // M4：从 Mini 播放器回到同一视频/分 P/画质时，全局 AVPlayer 已有可播放画面，直接复用不重载
            if PlayerStore.shared.loadedStreamKey == streamTaskKey, player.currentItem != nil {
                isLoadingStream = false
                streamError = false
                playbackStarted = true
                player.rate = PlayerStore.shared.isPlaying ? Float(PlayerStore.shared.speed) : 0
            } else {
                await loadStream(cid: currentCID)
                if !streamError, player.currentItem != nil {
                    PlayerStore.shared.loadedStreamKey = streamTaskKey
                }
            }
            // 仅用于截图验证的启动参数：播放若干秒后暂停，便于证明弹幕随 AVPlayer 暂停而停止
            if let delay = pauseAfterSeconds {
                var waited = 0
                while !Task.isCancelled, player.timeControlStatus != .playing, waited < 120 {
                    try? await Task.sleep(for: .milliseconds(500))
                    waited += 1
                }
                try? await Task.sleep(for: .seconds(delay))
                if !Task.isCancelled {
                    PlayerStore.shared.isPlaying = false
                    PlayerStore.shared.syncRate()
                }
            }
        }
        // 高能进度条：独立于取流任务加载看点，起播慢/重试时也能及时拿到数据；切分 P 时 currentCID 变化重新加载
        .task(id: currentCID) {
            await loadViewPoints()
        }
        // 稍后再看：进入播放器时向服务端确认真实状态，菜单不再用本地默认 false
        .task(id: "\(video.aid)-\(video.bvid)") {
            await WatchLaterStore.shared.refresh(aid: video.aid, bvid: video.bvid)
        }
        // 进度条画面预览：进入视频/切分 P 时后台拉一次 videoshot 元数据并预取当前所在雪碧图
        // （按 cid/URL 缓存，失败 30 秒冷却；本地离线文件 context 为 nil 不请求）
        .task(id: currentCID) {
            if let context = seekPreviewContext {
                await SeekPreviewStore.shared.prefetchSheet(bvid: context.bvid, cid: context.cid, at: PlayerStore.shared.position)
            }
        }
        // 字幕：始终拉轨道列表供「字幕设置」选择；关闭字幕时不下载字幕正文，也不显示
        .task(id: subtitleTaskKey) {
            let cid = currentCID
            let tracks = await BiliService.shared.subtitleTracks(bvid: video.bvid, cid: cid)
            guard !Task.isCancelled, cid == currentCID else { return }
            PlayerStore.shared.subtitleTracks = tracks
            guard SettingsStore.shared.subtitleEnabled else {
                PlayerStore.shared.subtitleLines = []
                return
            }
            let wanted = PlayerStore.shared.subtitleTrackID
            let preferred = tracks.first { $0.id == wanted }
                ?? tracks.first { $0.lan.hasPrefix("zh") }
                ?? tracks.first
            guard let preferred else {
                PlayerStore.shared.subtitleLines = []
                NSLog("%@", "[Subtitle] cid=\(cid) tracks=0")
                return
            }
            let lines = await BiliService.shared.subtitleLines(for: preferred)
            guard !Task.isCancelled, cid == currentCID else { return }
            PlayerStore.shared.subtitleLines = lines
            NSLog("%@", "[Subtitle] cid=\(cid) tracks=\(tracks.count) selected=\(preferred.lan) lines=\(lines.count)")
        }
        .task(id: currentCID) {
            lastSkipKey = ""
            preferMuxed = ProcessInfo.processInfo.arguments.contains("--force-muxed-play")
            streamRetryCount = 0
            // 切 P 立即清空旧弹幕，避免旧 cid 的弹幕在新时间轴上闪现
            PlayerStore.shared.danmakuItems = []
            sponsorSegments = []
            PlayerStore.shared.sponsorSegments = []
            await refreshDanmaku(forceOnline: false)
            let segments = await BiliService.shared.sponsorSegments(bvid: video.bvid, cid: currentCID)
            if !Task.isCancelled {
                sponsorSegments = segments
                PlayerStore.shared.sponsorSegments = segments
            }
        }
        .onDisappear {
            hideControlsTask?.cancel()
            PlayerStore.shared.playerSelectQuality = nil
            PlayerStore.shared.playerSelectAudioQuality = nil
            PlayerStore.shared.playerViewPoints = []
            restoreBrightnessIfNeeded()
            PlayerStore.shared.saveProgress(forceReport: true)
            let duration = max(PlayerStore.shared.duration, 1)
            AccountStore.shared.record(
                video,
                progress: PlayerStore.shared.position / duration
            )
            teardownPlayer()
        }
        .onChange(of: PlayerStore.shared.isPlaying) { _, playing in
            player.rate = playing ? Float(PlayerStore.shared.speed) : 0
        }
        .onChange(of: PlayerStore.shared.speed) { _, speed in
            if PlayerStore.shared.isPlaying { player.rate = Float(speed) }
        }
        .onChange(of: PlayerStore.shared.volume) { _, volume in
            player.volume = Float(volume)
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { notification in
            guard let ended = notification.object as? AVPlayerItem, ended === player.currentItem else { return }
            handlePlaybackEnded()
        }
        .onReceive(player.publisher(for: \.timeControlStatus)) { status in
            handleTimeControlStatus(status)
        }
        .onReceive(player.publisher(for: \.currentItem?.status)) { status in
            handleItemStatus(status)
        }
    }

    private func handleItemStatus(_ status: AVPlayerItem.Status?) {
        guard status == .failed, let error = player.currentItem?.error, !streamError else { return }
        NSLog("%@", "[Player] item failed cid=\(currentCID) error=\(error.localizedDescription) retry=\(streamRetryCount)")
        // CDN 断连或 DASH 合流失败时切到 html5 合流 MP4 备用线路，最多再重试 1 次
        if streamRetryCount < 2 {
            streamRetryCount += 1
            preferMuxed = true
            showNotice(streamRetryCount == 1 ? "播放线路异常，正在切换备用线路…" : "备用线路异常，正在重试…")
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                await loadStream(cid: currentCID, forceMuxed: true)
            }
        } else {
            streamErrorText = "视频源加载失败，点按重试"
            streamError = true
            showNotice("播放失败：\(error.localizedDescription)")
        }
    }

    private func handleTimeControlStatus(_ status: AVPlayer.TimeControlStatus) {
        guard status == .playing else { return }
        playbackStarted = true
        loadWatchdog?.cancel()
        loadWatchdog = nil
        isLoadingStream = false
        streamError = false
    }

    private var playerStage: some View {
        applyBehaviors(stageContent)
    }

    // MARK: - 自定义叠层控件（参考 ref_6235）

    private var customControls: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                HStack(spacing: 0) {
                    mediaControlButton("arrow.up.left.and.arrow.down.right", label: "全屏") {
                        // 竖屏视频保持竖屏全屏，不请求横屏旋转：横置竖屏视频会导致
                        // 画面仍竖直、布局错乱，且转回竖屏时退出路径与重力路径打架。
                        if isHorizontalSource {
                            OrientationManager.shared.enterLandscape()
                        }
                        PlayerStore.shared.fullscreenPresented = true
                        revealControls()
                    }
                    mediaControlButton("pip.enter", label: "画中画") {
                        requestPiP()
                    }
                    RoutePickerView()
                        .frame(width: 44, height: 44)
                        .accessibilityLabel("投屏")
                }
                .padding(.horizontal, 2)
                .frame(height: 46)
                .appGlass(.capsule, onMedia: true, insetY: 4)

                Spacer(minLength: 4)

                HStack(spacing: 0) {
                    if showVolumeSlider {
                        CompactVolumeSlider(value: PlayerStore.shared.volume, onInteract: scheduleVolumeSliderHide) { newValue in
                            PlayerStore.shared.volume = newValue
                            player.volume = Float(newValue)
                        }
                        .padding(.leading, 8)
                    }
                    Button {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { showVolumeSlider.toggle() }
                        revealControls()
                    } label: {
                        Image(systemName: volumeSymbol)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("音量")
                }
                .padding(.horizontal, 2)
                .frame(height: 46)
                .appGlass(.capsule, onMedia: true, insetY: 4)
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)

            Spacer(minLength: 0)

            HStack(spacing: 26) {
                circleControl("gobackward.10", label: "后退 10 秒", size: 44) {
                    seek(by: -10)
                    revealControls()
                }
                circleControl(
                    PlayerStore.shared.isPlaying ? "pause.fill" : "play.fill",
                    label: PlayerStore.shared.isPlaying ? "暂停" : "播放",
                    size: 60
                ) {
                    PlayerStore.shared.toggle()
                    revealControls()
                }
                .onLongPressGesture(minimumDuration: 0.25, maximumDistance: 30, pressing: { pressing in
                    PlayerStore.shared.applyLongPressSpeed(pressing)
                }, perform: {})
                circleControl("goforward.10", label: "前进 10 秒", size: 44) {
                    seek(by: 10)
                    revealControls()
                }
            }

            Spacer(minLength: 0)

            progressBar
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func mediaControlButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(label)
    }

    private func circleControl(_ symbol: String, label: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.34, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle())
        .appGlass(.circle, onMedia: true)
        // 视觉缩小（iOS 26 打磨），命中区仍不低于 44pt
        .hitArea44()
        .accessibilityLabel(label)
    }

    /// 看点列表：显示时间范围与标题，点击跳转到 from 秒并继续播放
    @ViewBuilder
    private var viewPointListSheet: some View {
        NavigationStack {
            List {
                if viewPoints.isEmpty {
                    ContentUnavailableView("暂无看点", systemImage: "sparkles", description: Text("该视频没有可用的看点数据"))
                } else {
                    ForEach(viewPoints) { vp in
                        Button {
                            let target = min(max(vp.from, 0), max(PlayerStore.shared.duration, 0))
                            seekTo(target)
                            showViewPointList = false
                            showNotice("已跳转到 \(timeText(Int(vp.from))) · \(vp.content)")
                            NSLog("%@", "[ViewPoint] seek content=\(vp.content) from=\(vp.from)")
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "sparkles")
                                    .foregroundStyle(SettingsStore.shared.accent.color)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(vp.content)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text("\(timeText(Int(vp.from))) – \(timeText(Int(vp.to)))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(vp.content)，\(timeText(Int(vp.from))) 到 \(timeText(Int(vp.to)))")
                    }
                }
            }
            .navigationTitle("看点列表")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { showViewPointList = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var progressBar: some View {
        PlayerPositionReader { current in
            let shownPosition = isScrubbing ? scrubValue : (dragSeekPreview ?? pendingSeekTarget ?? current)
            return HStack(spacing: 5) {
                Text(timeText(Int(shownPosition)))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(minWidth: 34, alignment: .leading)
                VStack(spacing: 0) {
                    PlaybackProgressBar(
                        position: shownPosition,
                        duration: max(PlayerStore.shared.duration, 1),
                        sponsorSegments: sponsorSegments,
                        viewPoints: SettingsStore.shared.showViewPoints ? viewPoints : [],
                        waveIdentifier: "viewpoint-wave",
                        previewContext: seekPreviewContext,
                        onScrub: { target in
                            scrubValue = target
                            isScrubbing = true
                            hideControlsTask?.cancel()
                            DanmakuFrameRate.shared.boost()
                        },
                        onCommit: { target in
                            seekTo(target)
                            revealControls()
                        }
                    )
                }
                Text("-" + timeText(Int(max(PlayerStore.shared.duration - shownPosition, 0))))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(minWidth: 40, alignment: .trailing)
                // 倍速按钮已收纳到「…」更多菜单（topTools 的 Menu 与 VideoDetailView 更多面板均含「播放速度」）
                Button {
                    PlayerStore.shared.moreMenuPresented = true
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
                .hitArea44()
                .accessibilityLabel("更多")
                }
            // 进度条行紧凑排布；有高能波峰时胶囊自适应增高，避免裁切
            .padding(.horizontal, 6)
            .frame(minHeight: 38)
            .appGlass(.capsule, onMedia: true)
        }
    }

    private func syncMenuBridge() {
        let store = PlayerStore.shared
        store.playerQualityOptions = qualities
        store.playerQualityQN = selectedQuality
        store.playerAudioQuality = audioQuality
        store.playerSelectQuality = { qn in selectedQuality = qn }
        store.playerSelectAudioQuality = { quality in audioQuality = quality }
    }

    private func toggleControls() {
        withAnimation(reduceMotion ? nil : MotionToken.fade) { controlsVisible.toggle() }
        if controlsVisible { hideControlsLater() } else { hideControlsTask?.cancel() }
    }

    /// 音量滑块展开后 3 秒无操作自动收起；每次拖动/点击/再次切换都重置计时
    private func scheduleVolumeSliderHide() {
        volumeSliderHideTask?.cancel()
        volumeSliderHideTask = nil
        guard showVolumeSlider else { return }
        volumeSliderHideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, showVolumeSlider else { return }
            withAnimation(reduceMotion ? nil : MotionToken.fade) { showVolumeSlider = false }
            NSLog("%@", "[Player] volume slider auto-hidden after 3s")
        }
    }

    private func revealControls() {
        if !controlsVisible {
            withAnimation(reduceMotion ? nil : MotionToken.fade) { controlsVisible = true }
        }
        hideControlsLater()
    }

    private func hideControlsLater() {
        hideControlsTask?.cancel()
        if ProcessInfo.processInfo.arguments.contains("--screenshot-keep-controls") { return }
        hideControlsTask = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            if PlayerStore.shared.isPlaying && playbackStarted && !isScrubbing && !showVolumeSlider {
                withAnimation(reduceMotion ? nil : MotionToken.fade) { controlsVisible = false }
            }
        }
    }

    private func requestPiP() {
        pipRequested = true
        showNotice("正在启动画中画…")
        revealControls()
        Task {
            try? await Task.sleep(for: .seconds(2))
            pipRequested = false
        }
    }

    // MARK: - 顶部工具条（系统播放器之外的功能入口）

    private var topTools: some View {
        VStack {
            HStack(spacing: 6) {
                // 画质
                Menu {
                    ForEach(qualities) { option in
                        Button {
                            selectedQuality = option.qn
                        } label: {
                            if option.qn == selectedQuality {
                                Label(option.label, systemImage: "checkmark")
                            } else {
                                Text(option.label)
                            }
                        }
                    }
                } label: {
                    Text(currentQualityLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 8)
                        .frame(height: 28)
                        .appGlass(.capsule, onMedia: true)
                        .hitArea44()
                }

                Spacer()

                // 长按倍速：按住时切到 longPressSpeed，松手恢复默认速度
                Text(speedLabel(SettingsStore.shared.longPressSpeed))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .frame(height: 30)
                    .appGlass(.capsule, onMedia: true)
                    .hitArea44()
                    .onLongPressGesture(minimumDuration: 0.25, maximumDistance: 30, pressing: { pressing in
                        PlayerStore.shared.applyLongPressSpeed(pressing)
                    }, perform: {})
                    .accessibilityLabel("长按 \(speedLabel(SettingsStore.shared.longPressSpeed)) 倍速播放")

                // 发弹幕
                Button { showDanmakuComposer = true } label: {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .appGlass(.capsule, onMedia: true)
                        .hitArea44()
                }
                .accessibilityLabel("发送弹幕")

                // 弹幕开关
                Button { PlayerStore.shared.showDanmaku.toggle() } label: {
                    Image(systemName: PlayerStore.shared.showDanmaku
                          ? "bubble.left.and.bubble.right.fill" : "bubble.left.and.bubble.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(PlayerStore.shared.showDanmaku ? 1 : 0.85))
                        .frame(width: 30, height: 30)
                        .appGlass(.capsule, onMedia: true)
                        .hitArea44()
                }
                .accessibilityLabel(PlayerStore.shared.showDanmaku ? "关闭弹幕" : "开启弹幕")

                // 下载
                Button {
                    downloadRequest = DownloadRequest(video: video, cid: currentCID)
                } label: {
                    Image(systemName: "arrow.down.to.line")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .appGlass(.capsule, onMedia: true)
                        .hitArea44()
                }
                .accessibilityLabel("下载")

                danmakuRefreshButton

                // 更多（稍后再看/不感兴趣/举报）
                Menu {
                    Button(inWatchLater ? "移出稍后再看" : "稍后再看") {
                        Task {
                            let result = await WatchLaterStore.shared.toggle(aid: video.aid, bvid: video.bvid)
                            showNotice(result.message)
                        }
                    }
                    Button("不感兴趣") {
                        Task {
                            let result = await BiliService.shared.dislikeVideo(aid: video.aid, disliked: true)
                            showNotice(result.message)
                        }
                    }
                    if SettingsStore.shared.showViewPoints, !viewPoints.isEmpty {
                        Button("看点列表（\(viewPoints.count)）") { showViewPointList = true }
                    }
                    Picker("播放速度", selection: Binding(
                        get: { PlayerStore.shared.speed },
                        set: { PlayerStore.shared.setSpeed($0) }
                    )) {
                        ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { value in
                            Text(speedLabel(value)).tag(value)
                        }
                    }
                    Button("举报", role: .destructive) { showReport = true }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .appGlass(.capsule, onMedia: true)
                        .hitArea44()
                }
                .accessibilityLabel("更多")
            }
            .padding(.horizontal, 10)
            .padding(.top, 6)
            Spacer()
        }
        .allowsHitTesting(true)
    }

    private func speedLabel(_ value: Double) -> String {
        let text = value == value.rounded() ? String(format: "%.1f", value) : String(format: "%g", value)
        return text + "x"
    }

    private var pauseAfterSeconds: Double? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--screenshot-pause-after"), args.indices.contains(index + 1) else {
            return nil
        }
        return Double(args[index + 1])
    }

    private func handlePlaybackEnded() {
        if SettingsStore.shared.autoPlayNext {
            if let episode = pgcEpisode {
                NotificationCenter.default.post(name: .biliPlusNextEpisode, object: episode.id)
                return
            }
            if let current = PlayerStore.shared.current {
                let pages = current.pages
                if pages.count > 1,
                   let selected = PlayerStore.shared.selectedPageID,
                   let index = pages.firstIndex(where: { $0.cid == selected }),
                   index + 1 < pages.count {
                    let next = pages[index + 1]
                    PlayerStore.shared.play(current, pageID: next.cid)
                    showNotice("即将播放 \(next.part)")
                    return
                }
            }
        }
        // 无连播/无下一 P：自然结束，清掉播放状态并同步 idleTimer 为 false
        PlayerStore.shared.finishPlayback()
    }

    // MARK: - 播放器生命周期

    private func loadStream(cid: Int, forceMuxed: Bool = false) async {
        loadGeneration += 1
        let generation = loadGeneration
        loadWatchdog?.cancel()
        isLoadingStream = true
        streamError = false
        playbackStarted = false
        streamErrorText = "视频源加载失败，点按重试"
        // 总超时从 loadStream 开始计时，覆盖整个加载流程（解析 + 首帧）；一旦真实出帧（playbackStarted）立即取消。
        // PGC 慢网络下解析/合成可达 40s+，总预算放宽到 120s；每次 applyItem 换源后再重置为 60s（见 armWatchdog）。
        armWatchdog(generation: generation, seconds: pgcEpisode != nil ? 120 : 15)
        defer {
            if generation == loadGeneration { isLoadingStream = false }
        }

        let resumePosition = PlayerStore.shared.position > 1 ? PlayerStore.shared.position : 0

        // 1) 本地下载文件优先，不依赖网络
        if let local = DownloadManager.shared.localURL(for: video, cid: cid) {
            NSLog("%@", "[Player] local file cid=\(cid) file=\(local.lastPathComponent) resume=\(resumePosition)")
            let localItem = makeAssetItem(url: local)
            // 用本地文件实际时长回填：PlayerStore.play 用的是 video.duration（多 P 视频的总时长），
            // 不回填会导致进度条总时长、剩余时间与可拖动上限错误。
            var localDuration = 0.0
            if let seconds = try? await localItem.asset.load(.duration).seconds, seconds.isFinite, seconds > 0 {
                localDuration = seconds
            }
            var localResume = resumePosition
            if localDuration > 0 {
                PlayerStore.shared.duration = localDuration
                if localResume > max(localDuration - 0.5, 0) {
                    localResume = 0
                    PlayerStore.shared.position = 0
                }
            }
            await applyItem(localItem, resumePosition: localResume)
            return
        }

        // 1.5) PGC 合流 MP4 优先：fnval=1 的单段 durl（完整 mp4）经 upos 镜像直接 progressive 播放，
        // 绕过 AVURLAsset.loadTracks 远端解析（慢网络下 DASH 视频轨可达 36s+）；拿不到合流地址再走 DASH。
        if let episode = pgcEpisode, let sid = seasonID {
            let muxedStart = Date()
            let pgcMuxed = await raceWithTimeout(seconds: 8) {
                await BiliService.shared.pgcMuxedURL(
                    episodeID: episode.id,
                    seasonID: sid,
                    cid: episode.cid > 0 ? episode.cid : nil,
                    bvid: episode.bvid
                )
            }
            guard !Task.isCancelled, generation == loadGeneration else { return }
            if let muxedURL = pgcMuxed {
                NSLog("%@", "[Player] pgc muxed apply cid=\(cid) pgc=\(episode.id) host=\(muxedURL.host ?? "") in \(String(format: "%.1f", Date().timeIntervalSince(muxedStart)))s url=\(muxedURL.absoluteString.prefix(150))")
                armWatchdog(generation: generation, seconds: 45)
                await applyItem(makeAssetItem(url: muxedURL), resumePosition: resumePosition)
                return
            }
            NSLog("%@", "[Player] pgc muxed unavailable cid=\(cid) pgc=\(episode.id) → DASH fallback")
        }

        // 2) html5 合流 MP4 地址与 DASH 线路并行解析，作为快速回退
        let muxedTask = Task { await BiliService.shared.muxedPlayURL(for: video, cid: cid) }
        defer { muxedTask.cancel() }

        if forceMuxed || preferMuxed {
            if let muxed = await awaitWithTimeout(seconds: 10, task: muxedTask) {
                guard !Task.isCancelled, generation == loadGeneration else { return }
                preferMuxed = true
                await applyItem(makeAssetItem(url: muxed), resumePosition: resumePosition)
                return
            }
        } else if let resolved = await awaitWithTimeout(seconds: pgcEpisode != nil ? 20 : 10, operation: { await resolveStream(cid: cid) }) {
            guard !Task.isCancelled, generation == loadGeneration else { return }
            if case .failure(let reason) = resolved {
                // 番剧会员集/无可用地址：显示明确原因，不再落入「加载超时，点按重试」
                loadWatchdog?.cancel()
                isLoadingStream = false
                streamErrorText = reason
                streamError = true
                NSLog("%@", "[Player] pgc unavailable cid=\(cid) pgc=\(pgcEpisode?.id ?? 0) reason=\(reason)")
                return
            }
            guard case .stream(let stream) = resolved else { return }
            NSLog("%@", "[Player] resolved cid=\(cid) pgc=\(pgcEpisode?.id ?? 0) tracks=\(stream.videoTracks.count) audio=\(stream.audioTracks.count) muxed=\(stream.muxedURL != nil)")
            if !stream.qualities.isEmpty { qualities = stream.qualities }
            if stream.duration > 0 { PlayerStore.shared.duration = stream.duration }

            // 2.1) 合流 MP4 短窗口优先探测（1.5s）：若并行解析的 html5 合流已就绪，
            // 直接 progressive 起播（音画一体，无需远端 loadTracks 合成），避免干等
            if let muxed = await raceWithTimeout(seconds: 1.5, operation: { await muxedTask.value }) {
                guard !Task.isCancelled, generation == loadGeneration else { return }
                NSLog("%@", "[Player] early muxed apply cid=\(cid) host=\(muxed.host ?? "")")
                armWatchdog(generation: generation, seconds: 45)
                await applyItem(makeAssetItem(url: muxed), resumePosition: resumePosition)
                return
            }

            let ranked = stream.rankedVideoTracks(
                preferring: selectedQuality,
                codecPreference: SettingsStore.shared.defaultCodec
            )
            if let primary = ranked.first {
                let audioTrack = stream.audioTrack(preference: audioQuality)
                NSLog("%@", "[Player] select cid=\(cid) qn=\(primary.qn) codecid=\(primary.codecid) codecs=\(primary.codecs) host=\(primary.url.host ?? "") audio=\(audioTrack.map { "\($0.id)@\($0.url.host ?? "")" } ?? "nil") candidates=\(ranked.count)")
                // 2.2) 先立刻用主视频轨起播（快速首帧），随后在后台构建带音频的合流轨并无缝升级
                let fastStart = Date()
                await applyItem(makeAssetItem(url: primary.url), resumePosition: resumePosition)
                NSLog("%@", "[Player] fast video-only apply cid=\(cid) qn=\(primary.qn) host=\(primary.url.host ?? "") in \(String(format: "%.2f", Date().timeIntervalSince(fastStart)))s")
                if let audioTrack {
                    // 逐条尝试候选轨（默认 AVC 优先、高画质优先）：首条 15s、次条 8s，
                    // 合成成功后保留当前进度与播放状态无缝替换，合成期间用户已能看到画面
                    var composed = false
                    for (idx, candidate) in Array(ranked.prefix(2)).enumerated() {
                        let composeStart = Date()
                        let limit: Double = idx == 0 ? 15 : 8
                        let composition = await raceWithTimeout(seconds: limit) {
                            await self.makeComposition(videoURL: candidate.url, audioURL: audioTrack.url)
                        }
                        guard !Task.isCancelled, generation == loadGeneration else { return }
                        let elapsed = String(format: "%.1f", Date().timeIntervalSince(composeStart))
                        if let composition {
                            NSLog("%@", "[Player] composed cid=\(cid) qn=\(candidate.qn) codecid=\(candidate.codecid) host=\(candidate.url.host ?? "") in \(elapsed)s attempt=\(idx)")
                            let current = player.currentTime().seconds
                            let shouldPlay = PlayerStore.shared.isPlaying
                            await applyItem(
                                AVPlayerItem(asset: composition),
                                resumePosition: current.isFinite && current > 0 ? current : resumePosition
                            )
                            player.rate = shouldPlay ? Float(PlayerStore.shared.speed) : 0
                            NSLog("%@", "[Player] upgraded to composed cid=\(cid) qn=\(candidate.qn) at=\(String(format: "%.1f", current.isFinite ? current : 0))s")
                            composed = true
                            break
                        }
                        NSLog("%@", "[Player] compose failed/timeout cid=\(cid) qn=\(candidate.qn) codecid=\(candidate.codecid) host=\(candidate.url.host ?? "") after \(elapsed)s attempt=\(idx) limit=\(Int(limit))s")
                    }
                    if !composed {
                        NSLog("%@", "[Player] compose exhausted cid=\(cid) keeping video-only primary qn=\(primary.qn) codecid=\(primary.codecid)")
                    }
                }
                if pgcEpisode != nil { armWatchdog(generation: generation, seconds: 60) }
                // DASH 首帧看门狗：8 秒内未真正开始播放则切合流 MP4；PGC 没有 html5 合流回退，直接等 DASH 起播
                if pgcEpisode == nil {
                    scheduleDashFallback(
                        generation: generation,
                        resumePosition: resumePosition,
                        muxedTask: muxedTask
                    )
                }
                return
            }
            if let muxed = stream.muxedURL {
                await applyItem(makeAssetItem(url: muxed), resumePosition: resumePosition)
                return
            }
        }

        // 3) DASH 解析失败/超时：回退到并行解析的合流 MP4
        if let muxed = await awaitWithTimeout(seconds: 10, task: muxedTask) {
            guard !Task.isCancelled, generation == loadGeneration else { return }
            preferMuxed = true
            await applyItem(makeAssetItem(url: muxed), resumePosition: resumePosition)
            return
        }

        guard !Task.isCancelled, generation == loadGeneration else { return }
        NSLog("%@", "[Player] stream timeout cid=\(cid) pgc=\(pgcEpisode?.id ?? 0) preferMuxed=\(preferMuxed)")
        streamErrorText = "加载超时，点按重试"
        streamError = true
    }

    /// 给一个异步操作设置总超时；超时返回 nil 并取消操作。
    private func awaitWithTimeout<T>(seconds: Double, operation: @escaping () async -> T?) async -> T? {
        let task = Task { await operation() }
        let timeout = Task {
            try? await Task.sleep(for: .seconds(seconds))
            task.cancel()
        }
        let result = await task.value
        timeout.cancel()
        return result
    }

    private func awaitWithTimeout<T>(seconds: Double, task: Task<T?, Never>) async -> T? {
        await awaitWithTimeout(seconds: seconds) { await task.value }
    }

    /// 真正的超时竞争：无论操作是否响应取消，到点即返回 nil（用于 AVFoundation 远端加载这类不响应取消的调用）。
    /// 注意不能用 withTaskGroup：组作用域退出时会等待未完成的子任务，超时形同虚设；这里用一次性续体，谁先完成谁恢复。
    private func raceWithTimeout<T>(seconds: Double, operation: @escaping @Sendable () async -> T?) async -> T? {
        await withCheckedContinuation { (continuation: CheckedContinuation<T?, Never>) in
            let box = RaceOnceBox<T>()
            let opTask = Task {
                let value = await operation()
                box.finish(value, continuation)
            }
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                if box.finish(nil, continuation) {
                    // 超时方先恢复续体：取消被放弃的操作（如远端 loadTracks 的后续步骤），避免它继续占用网络
                    opTask.cancel()
                }
            }
        }
    }

    private func applyItem(_ item: AVPlayerItem, resumePosition: Double) async {
        player.replaceCurrentItem(with: item)
        player.volume = Float(PlayerStore.shared.volume)

        // 统一用已装载资源的实际时长回填：html5 合流回退（muxed）、DASH 合成轨与本地文件都走这里，
        // 避免继续沿用 PlayerStore.play(video) 写入的多 P 总时长导致进度条总时长/剩余时间错误。
        // 远端 progressive mp4 的 duration 可能要等 moov 原子，最多等 1.5s，不能阻塞起播（replaceCurrentItem 已先执行）。
        var actualDuration = PlayerStore.shared.duration
        let isRemoteURL = (item.asset as? AVURLAsset)?.url.isFileURL == false
        let loadedSeconds: Double?
        if isRemoteURL {
            loadedSeconds = await raceWithTimeout(seconds: 1.5) {
                try? await item.asset.load(.duration).seconds
            }
        } else {
            loadedSeconds = try? await item.asset.load(.duration).seconds
        }
        if let seconds = loadedSeconds, seconds.isFinite, seconds > 0 {
            actualDuration = seconds
            PlayerStore.shared.duration = seconds
        }

        let saved = PlayerStore.shared.resumableSeconds(for: video, cid: currentCID)
        var target = resumePosition > 0 ? resumePosition : saved
        if actualDuration > 0, target > max(actualDuration - 0.5, 0) {
            target = 0
            PlayerStore.shared.position = 0
        }
        if target > 0 {
            seekTo(target)
        }
        player.rate = PlayerStore.shared.isPlaying ? Float(PlayerStore.shared.speed) : 0
    }

    /// DASH 起播看门狗：若 8 秒内未进入 playing，改用已并行解析好的合流 MP4。
    private func scheduleDashFallback(
        generation: Int,
        resumePosition: Double,
        muxedTask: Task<URL?, Never>
    ) {
        // 独立的首帧看门狗：不取消上面的 15 秒总超时；以「是否已出帧」为判据，暂停不会让它失效
        Task { @MainActor in
            var waited = 0.0
            while waited < 8.0 {
                try? await Task.sleep(for: .milliseconds(500))
                if generation != loadGeneration { return }
                waited += 0.5
                if playbackStarted || player.timeControlStatus == .playing { return }
            }
            guard generation == loadGeneration, !playbackStarted, player.timeControlStatus != .playing else { return }
            if let muxed = await awaitWithTimeout(seconds: 6, task: muxedTask) {
                guard generation == loadGeneration, !playbackStarted else { return }
                preferMuxed = true
                showNotice("线路较慢，已切换备用线路")
                await applyItem(makeAssetItem(url: muxed), resumePosition: resumePosition)
            } else {
                failWithTimeout(generation: generation)
            }
        }
    }

    /// 重新武装加载看门狗：每次换源/应用新 item 后从当前时刻重新计时，避免旧的超时把刚开始的播放误判为超时。
    private func armWatchdog(generation: Int, seconds: Double) {
        loadWatchdog?.cancel()
        loadWatchdog = Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, generation == loadGeneration, !playbackStarted else { return }
            failWithTimeout(generation: generation)
        }
    }

    private func failWithTimeout(generation: Int) {
        guard generation == loadGeneration else { return }
        loadWatchdog?.cancel()
        isLoadingStream = false
        streamErrorText = "加载超时，点按重试"
        streamError = true
    }

    /// 双击画面：右半 +15s / 左半 −15s（设置可关）；按播放器实际宽度分半，竖屏收起后的窄播放器同样正确
    private func handleDoubleTap(at x: CGFloat, width: CGFloat) {
        guard SettingsStore.shared.doubleTapSeekEnabled else { return }
        let isRightHalf = x > max(width, 1) / 2
        NSLog("%@", "[Player] double-tap x=\(Int(x)) half=\(isRightHalf ? "right" : "left") seek=\(isRightHalf ? "+15" : "-15")")
        seek(by: isRightHalf ? 15 : -15)
        revealControls()
    }

    /// 长按画面任意位置：2.5x 倍速，松手恢复长按前的速度
    private func handleLongPress(_ pressing: Bool) {
        PlayerStore.shared.applyLongPressSpeed(pressing)
        if pressing {
            NSLog("%@", "[Player] long-press speed=\(PlayerStore.shared.speed)")
            showNotice("\(speedText(PlayerStore.shared.speed)) 倍速播放")
        } else {
            NSLog("%@", "[Player] long-press ended speed=\(PlayerStore.shared.speed)")
        }
    }

    private func speedText(_ value: Double) -> String {
        value == value.rounded() ? String(format: "%.1f", value) : String(format: "%g", value)
    }

    /// 高能进度条数据：测试注入优先；否则走真实接口（按 cid 缓存，失败静默空）
    private func loadViewPoints() async {
        guard SettingsStore.shared.showViewPoints else {
            viewPoints = []
            PlayerStore.shared.playerViewPoints = []
            return
        }
        if applyInjectedViewPointsIfNeeded() { return }
        let cid = currentCID
        let points = await BiliService.shared.viewPoints(
            bvid: video.bvid,
            cid: cid,
            aid: video.aid
        )
        guard !Task.isCancelled, cid == currentCID else { return }
        viewPoints = points
        PlayerStore.shared.playerViewPoints = points
    }

    /// 解析 `--inject-viewpoints "from,to,标题;..."`（仅 Debug 测试参数），写入缓存并同步到更多面板
    @discardableResult
    private func applyInjectedViewPointsIfNeeded() -> Bool {
        #if DEBUG
        guard let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "--inject-viewpoints"),
              idx + 1 < ProcessInfo.processInfo.arguments.count else { return false }
        let raw = ProcessInfo.processInfo.arguments[idx + 1]
        var points: [ViewPoint] = []
        for spec in raw.split(separator: ";") {
            let parts = spec.split(separator: ",")
            if parts.count >= 3, let from = Double(parts[0]), let to = Double(parts[1]) {
                points.append(ViewPoint(
                    id: Int(from * 1000),
                    from: from,
                    to: to,
                    content: String(parts[2]),
                    imageURL: nil,
                    type: 2
                ))
            }
        }
        guard !points.isEmpty else { return false }
        BiliService.injectViewPointsForTesting(points, cid: currentCID)
        viewPoints = points
        PlayerStore.shared.playerViewPoints = points
        NSLog("%@", "[ViewPoint] injected count=\(points.count) cid=\(currentCID)")
        return true
        #else
        return false
        #endif
    }

    private func restoreBrightnessIfNeeded() {
        if let original = brightnessBeforeGesture {
            UIScreen.main.brightness = original
            brightnessBeforeGesture = nil
            NSLog("%@", "[Player] brightness restored to \(Int(original * 100))%")
        }
    }

    /// 进度条在播放器内的纵向锚点：customControls 底部进度行中心（行高 38 + 底距 8）
    private func progressBarAnchorY(in size: CGSize) -> CGFloat { size.height - 28 }

    /// 横向滑动调进度的精细系数：实时触摸点离进度条的垂直距离越远，步进越小（0.15x–1.0x）
    private func seekStepScale(locationY: CGFloat, in size: CGSize) -> CGFloat {
        guard size.height > 0 else { return 1 }
        let distance = abs(locationY - progressBarAnchorY(in: size))
        let ratio = min(distance / size.height, 1)
        return max(0.15, 1 - 0.85 * ratio)
    }

    /// 横向滑动调进度（按视频时长自动定步进）、左半屏竖向调亮度、右半屏竖向调音量。
    /// 调节期间临时隐藏自动控件，提示居中实时显示，松手即清。
    private func handlePlayerDragChanged(_ translation: CGSize, location: CGPoint, startLocation: CGPoint, in size: CGSize) {
        DanmakuFrameRate.shared.boost()
        let dx = translation.width
        let dy = translation.height
        hideControlsTask?.cancel()
        if controlsVisible { controlsVisible = false }
        if abs(dx) > abs(dy), abs(dx) >= 8, SettingsStore.shared.swipeVolumeEnabled {
            // 横向滑动 = 调节进度；满屏滑动的秒数随视频时长自动缩放，再乘以离进度条的距离精细系数
            let duration = max(PlayerStore.shared.duration, 1)
            let fullStep = min(max(duration * 0.12, 8), 240)
            let scale = seekStepScale(locationY: location.y, in: size)
            let delta = Double(dx / max(size.width, 1)) * fullStep * scale
            if dragSeekBase == nil {
                let current = player.currentTime().seconds
                dragSeekBase = current.isFinite && current > 0 ? current : PlayerStore.shared.position
            }
            let target = min(max((dragSeekBase ?? PlayerStore.shared.position) + delta, 0), duration)
            dragSeekPreview = target
            let label = delta >= 0 ? "快进" : "快退"
            let fine = scale < 0.5 ? " · 精细" : ""
            gestureHint = "\(label) \(Int(abs(delta).rounded())) 秒 · \(timeText(Int(target)))\(fine)"
            NSLog("%@", "[GestureSeek] dx=\(Int(dx)) scale=\(String(format: "%.2f", scale)) delta=\(String(format: "%.1f", delta)) target=\(timeText(Int(target)))")
        } else if abs(dy) > abs(dx), abs(dy) >= 8, SettingsStore.shared.swipeBrightnessEnabled {
            let rightHalf = startLocation.x >= size.width / 2
            if rightHalf {
                // 右半屏竖向滑动调音量；幅度比上一版稍小（500pt 满程）
                let delta = Float(-dy / 500)
                let volume = min(1, max(0, Float(PlayerStore.shared.volume) + delta))
                PlayerStore.shared.volume = Double(volume)
                player.volume = volume
                gestureHint = "音量 \(Int((volume * 100).rounded()))%"
                NSLog("%@", "[GestureHint] 音量 \(Int((volume * 100).rounded()))%")
            } else if !rightHalf {
                // 左半屏竖向滑动调亮度；幅度比上一版稍小（500pt 满程）
                if brightnessBeforeGesture == nil { brightnessBeforeGesture = UIScreen.main.brightness }
                let delta = CGFloat(-dy / 500)
                let newBrightness = min(1, max(0.05, UIScreen.main.brightness + delta))
                UIScreen.main.brightness = newBrightness
                gestureHint = "亮度 \(Int(newBrightness * 100))%"
                NSLog("%@", "[GestureHint] 亮度 \(Int(newBrightness * 100))%")
            }
        }
    }

    /// 松手提交预览的 seek 并清除提示，再按正常计时恢复自动控件
    private func handlePlayerDragEnded(_ translation: CGSize, location: CGPoint, startLocation: CGPoint, in size: CGSize) {
        if let target = dragSeekPreview {
            dragSeekPreview = nil
            dragSeekBase = nil
            gestureHint = nil
            seekTo(target)
        } else {
            clearGestureHint()
        }
        revealControls()
    }

    private func clearGestureHint() {
        gestureHint = nil
    }

    private func seek(by delta: Double, notify: Bool = true) {
        let current = player.currentTime().seconds.isFinite ? player.currentTime().seconds : PlayerStore.shared.position
        let target = min(max(current + delta, 0), max(PlayerStore.shared.duration, 0))
        seekTo(target)
        if notify { showNotice(delta >= 0 ? "快进 \(Int(delta.rounded())) 秒" : "快退 \(Int((-delta).rounded())) 秒") }
    }

    /// 统一的用户 seek 入口：立即固定显示目标进度（pendingSeekTarget），用 0.3s 容差减少缓冲等待；
    /// timeObserver 接近目标时清除 pending，6 秒看门狗防止 seek 失败永久卡在目标值。
    private func seekTo(_ target: Double) {
        let clamped = min(max(target, 0), max(PlayerStore.shared.duration, 0))
        isScrubbing = false
        pendingSeekTarget = clamped
        PlayerStore.shared.position = clamped
        player.seek(
            to: CMTime(seconds: clamped, preferredTimescale: 600),
            toleranceBefore: CMTime(seconds: 0.3, preferredTimescale: 600),
            toleranceAfter: CMTime(seconds: 0.3, preferredTimescale: 600)
        )
        pendingSeekWatchdog?.cancel()
        pendingSeekWatchdog = Task { @MainActor in
            // 轮询等待 AVPlayer 实际到达目标（暂停时 timeObserver 不触发，仍需清除 pending）
            for _ in 0..<60 {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                let actual = player.currentTime().seconds
                if actual.isFinite, abs(actual - clamped) <= 0.6 {
                    clearPendingSeek()
                    return
                }
            }
            guard !Task.isCancelled, pendingSeekTarget != nil else { return }
            pendingSeekTarget = nil
            NSLog("%@", "[Player] pendingSeek watchdog cleared target=\(clamped)")
        }
    }

    private func clearPendingSeek() {
        pendingSeekTarget = nil
        pendingSeekWatchdog?.cancel()
        pendingSeekWatchdog = nil
    }

    private func showNotice(_ message: String) {
        guard !message.isEmpty else { return }
        actionNotice = message
        let shown = message
        Task {
            try? await Task.sleep(for: .seconds(2))
            if actionNotice == shown {
                actionNotice = nil
            }
        }
    }

    /// 加载弹幕：本地离线缓存优先；forceOnline=true 时强制在线拉取并覆盖离线缓存
    @MainActor
    private func refreshDanmaku(forceOnline: Bool) async {
        let cid = currentCID
        if !forceOnline {
            let local = DownloadManager.shared.danmakuItems(for: video, cid: cid)
            if !local.isEmpty {
                PlayerStore.shared.danmakuItems = local
                NSLog("%@", "[Danmaku] offline cid=\(cid) count=\(local.count)")
                return
            }
        }
        danmakuRefreshing = true
        defer { danmakuRefreshing = false }
        let items = await BiliService.shared.danmaku(
            cid: cid,
            aid: video.aid,
            duration: video.duration
        )
        guard !Task.isCancelled, currentCID == cid else { return }
        PlayerStore.shared.danmakuItems = items
        if forceOnline, let task = DownloadManager.shared.task(for: video, cid: cid) {
            DownloadManager.shared.saveDanmaku(items, for: task.id)
            showNotice("弹幕已刷新，共 \(items.count) 条")
        }
        NSLog("%@", "[Danmaku] loaded cid=\(cid) count=\(items.count) first=\(items.first?.time ?? -1) last=\(items.last?.time ?? -1)")
    }

    private var danmakuRefreshButton: some View {
        Button {
            Task { await refreshDanmaku(forceOnline: true) }
        } label: {
            Group {
                if danmakuRefreshing {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 26, height: 26)
            .appGlass(.capsule, onMedia: true)
            .hitArea44()
        }
        .accessibilityLabel("刷新弹幕")
        .disabled(danmakuRefreshing)
    }

    private func refreshDanmakuFromNotification() {
        Task { await refreshDanmaku(forceOnline: true) }
    }

    /// 独立监听全屏播放器刷新通知，避免在主视图 body 内叠加复杂 Combine 表达式
    private struct DanmakuRefreshObserver: View {
        let onRefresh: () -> Void
        var body: some View {
            Color.clear
                .frame(width: 0, height: 0)
                .onReceive(NotificationCenter.default.publisher(for: .biliPlusRefreshDanmaku)) { _ in
                    onRefresh()
                }
                .allowsHitTesting(false)
        }
    }

    private struct DownloadSheetModifier: ViewModifier {
        @Binding var request: DownloadRequest?
        func body(content: Content) -> some View {
            content.sheet(item: $request) { DownloadQualitySheet(request: $0) }
        }
    }

    private enum ResolvedStream {
        case stream(PlayStream)
        case failure(String)
    }

    private func resolveStream(cid: Int) async -> ResolvedStream? {
        if let episode = pgcEpisode, let sid = seasonID {
            switch await BiliService.shared.pgcPlayStream(
                episodeID: episode.id,
                seasonID: sid,
                cid: episode.cid > 0 ? episode.cid : nil,
                bvid: episode.bvid,
                preferredQuality: selectedQuality
            ) {
            case .success(let stream): return .stream(stream)
            case .failure(let failure): return .failure(failure.message)
            }
        }
        if let stream = await BiliService.shared.playStream(
            for: video,
            cid: cid > 0 ? cid : nil,
            preferredQuality: selectedQuality
        ) {
            return .stream(stream)
        }
        return nil
    }

    private func checkSponsorSkip(at seconds: Double) {
        guard SettingsStore.shared.enableSponsorBlock,
              !sponsorSegments.isEmpty,
              seconds.isFinite else { return }
        for segment in sponsorSegments where seconds >= segment.start && seconds < segment.end - 0.8 {
            let key = "\(segment.start)-\(segment.end)"
            guard lastSkipKey != key else { return }
            lastSkipKey = key
            let target = segment.end + 0.15
            Task { @MainActor in
                seekTo(target)
                showNotice("已跳过 \(segment.label)")
            }
            return
        }
    }

    private func makeAssetItem(url: URL) -> AVPlayerItem {
        let asset = AVURLAsset(
            url: url,
            // 部分 CDN（如 PGC 的 upos 镜像）对 .m4s 返回 application/octet-stream，AVFoundation 会报「无法打开」；
            // 显式声明 out-of-band MIME 后即可按 fMP4 解析。
            options: [
                "AVURLAssetHTTPHeaderFieldsKey": APIClient.playbackHeaders,
                "AVURLAssetOutOfBandMIMETypeKey": "video/mp4",
            ]
        )
        return AVPlayerItem(asset: asset)
    }

    private func makeComposition(videoURL: URL, audioURL: URL) async -> AVMutableComposition? {
        let composition = AVMutableComposition()
        let videoAsset = AVURLAsset(
            url: videoURL,
            options: [
                "AVURLAssetHTTPHeaderFieldsKey": APIClient.playbackHeaders,
                "AVURLAssetOutOfBandMIMETypeKey": "video/mp4",
            ]
        )
        let audioAsset = AVURLAsset(
            url: audioURL,
            options: [
                "AVURLAssetHTTPHeaderFieldsKey": APIClient.playbackHeaders,
                "AVURLAssetOutOfBandMIMETypeKey": "audio/mp4",
            ]
        )
        // 串行加载轨道与时长：实测对同一 upos 镜像并发发起 4 个远端加载会互相拖慢甚至超时（>14s 不返回），
        // 串行时每次 Range 请求约数秒，整体可在 30s 内完成；外层每次尝试都有硬超时，失败会换轨或回落单轨起播。
        do {
            let vTracks = try await videoAsset.loadTracks(withMediaType: .video)
            if Task.isCancelled { NSLog("%@", "[Player] compose cancelled after video tracks host=\(videoURL.host ?? "")"); return nil }
            NSLog("%@", "[Player] compose step video tracks=\(vTracks.count) host=\(videoURL.host ?? "")")
            let videoDuration = try await videoAsset.load(.duration)
            if Task.isCancelled { NSLog("%@", "[Player] compose cancelled after video duration host=\(videoURL.host ?? "")"); return nil }
            NSLog("%@", "[Player] compose step video duration=\(String(format: "%.1f", videoDuration.seconds)) host=\(videoURL.host ?? "")")
            guard let sourceVideo = vTracks.first else {
                NSLog("%@", "[Player] compose step video tracks empty host=\(videoURL.host ?? "")")
                return nil
            }
            let compVideo = composition.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid
            )
            try compVideo?.insertTimeRange(
                CMTimeRange(start: .zero, duration: videoDuration),
                of: sourceVideo,
                at: .zero
            )

            let aTracks = (try? await audioAsset.loadTracks(withMediaType: .audio)) ?? []
            if Task.isCancelled { NSLog("%@", "[Player] compose cancelled after audio tracks host=\(audioURL.host ?? "")"); return nil }
            NSLog("%@", "[Player] compose step audio tracks=\(aTracks.count) host=\(audioURL.host ?? "")")
            if let sourceAudio = aTracks.first {
                let audioDuration = (try? await audioAsset.load(.duration)) ?? videoDuration
                let compAudio = composition.addMutableTrack(
                    withMediaType: .audio,
                    preferredTrackID: kCMPersistentTrackID_Invalid
                )
                let range = CMTimeRange(
                    start: .zero,
                    duration: CMTimeMinimum(videoDuration, audioDuration)
                )
                try compAudio?.insertTimeRange(range, of: sourceAudio, at: .zero)
            }
            return composition
        } catch {
            NSLog("%@", "[Player] makeComposition failed video=\(videoURL.host ?? "") audio=\(audioURL.host ?? "") error=\(error.localizedDescription)")
            return nil
        }
    }

    private func setupPlayer() {
        player.volume = Float(PlayerStore.shared.volume)
        player.rate = PlayerStore.shared.isPlaying ? Float(PlayerStore.shared.speed) : 0

        let interval = CMTime(value: 1, timescale: 4)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
            let seconds = time.seconds
            Task { @MainActor in
                if let pending = pendingSeekTarget {
                    if abs(seconds - pending) <= 0.6 {
                        clearPendingSeek()
                        PlayerStore.shared.position = seconds
                    } else {
                        // 缓冲未到位：保持目标进度，不让旧时间点把进度条弹回
                        PlayerStore.shared.position = pending
                    }
                } else {
                    PlayerStore.shared.position = seconds
                }
                if let size = player.currentItem?.presentationSize, size.width > 0, size.height > 0,
                   PlayerStore.shared.streamAspectRatio == nil {
                    PlayerStore.shared.streamAspectRatio = size.width / size.height
                    NSLog("%@", "[Player] streamAspectRatio=\(String(format: "%.3f", size.width / size.height))")
                }
                checkSponsorSkip(at: seconds)
                if Date().timeIntervalSince(lastProgressSave) >= 2 {
                    PlayerStore.shared.saveProgress()
                    lastProgressSave = Date()
                }
            }
        }

        // 画中画由系统播放器 AVPlayerViewController 自动管理
    }

    private func teardownPlayer() {
        loadWatchdog?.cancel()
        loadWatchdog = nil
        volumeSliderHideTask?.cancel()
        volumeSliderHideTask = nil
        clearPendingSeek()
        if let token = timeObserver {
            player.removeTimeObserver(token)
        }
        timeObserver = nil
        DanmakuFrameRate.shared.reset()
    }
}

extension Notification.Name {
    static let biliPlusNextEpisode = Notification.Name("biliPlusNextEpisode")
}


/// 一次性恢复的竞争盒：超时与真实结果谁先到谁恢复续体，另一个被忽略。
private final class RaceOnceBox<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = false

    /// 返回 true 表示本次调用赢得了竞争并恢复了续体；false 表示已有结果先到，本次忽略。
    @discardableResult
    func finish(_ value: T?, _ continuation: CheckedContinuation<T?, Never>) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return false }
        finished = true
        continuation.resume(returning: value)
        return true
    }
}


/// 播放器背景手势捕获（UIKit）：UIPanGestureRecognizer 让外层 UIScrollView 的 pan 等待它失败，
/// 从而在详情页滚动容器内也能用上下滑调亮度、左右滑跳转进度；同时识别长按 2.5x 倍速。
struct PlayerGestureCatcher: UIViewRepresentable {
    /// 拖动过程中实时回调：translation 累计位移、location 实时触摸点、startLocation 起始触摸点（均为本视图坐标系）
    let onDragChanged: (CGSize, CGPoint, CGPoint) -> Void
    let onDragEnd: (CGSize, CGPoint, CGPoint) -> Void
    let onDragCancelled: () -> Void
    let onLongPress: (Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onDragChanged: onDragChanged, onDragEnd: onDragEnd, onDragCancelled: onDragCancelled, onLongPress: onLongPress)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isOpaque = false
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.minimumNumberOfTouches = 1
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        pan.cancelsTouchesInView = false
        view.addGestureRecognizer(pan)
        let longPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        longPress.minimumPressDuration = 0.28
        longPress.allowableMovement = 16
        longPress.cancelsTouchesInView = false
        longPress.delegate = context.coordinator
        view.addGestureRecognizer(longPress)
        context.coordinator.pan = pan
        context.coordinator.longPress = longPress
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onDragChanged = onDragChanged
        context.coordinator.onDragEnd = onDragEnd
        context.coordinator.onDragCancelled = onDragCancelled
        context.coordinator.onLongPress = onLongPress
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onDragChanged: (CGSize, CGPoint, CGPoint) -> Void
        var onDragEnd: (CGSize, CGPoint, CGPoint) -> Void
        var onDragCancelled: () -> Void
        var onLongPress: (Bool) -> Void
        weak var pan: UIPanGestureRecognizer?
        weak var longPress: UILongPressGestureRecognizer?
        var isLongPressing = false
        var dragActive = false
        var dragStartLocation: CGPoint = .zero

        init(
            onDragChanged: @escaping (CGSize, CGPoint, CGPoint) -> Void,
            onDragEnd: @escaping (CGSize, CGPoint, CGPoint) -> Void,
            onDragCancelled: @escaping () -> Void,
            onLongPress: @escaping (Bool) -> Void
        ) {
            self.onDragChanged = onDragChanged
            self.onDragEnd = onDragEnd
            self.onDragCancelled = onDragCancelled
            self.onLongPress = onLongPress
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            switch gesture.state {
            case .began:
                isLongPressing = true
                onLongPress(true)
            case .ended, .cancelled, .failed:
                if isLongPressing {
                    isLongPressing = false
                    onLongPress(false)
                }
            default:
                break
            }
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view, !isLongPressing else { return }
            let t = gesture.translation(in: view)
            switch gesture.state {
            case .began:
                dragStartLocation = gesture.location(in: view)
            case .changed:
                if abs(t.x) >= 8 || abs(t.y) >= 8 {
                    dragActive = true
                    onDragChanged(CGSize(width: t.x, height: t.y), gesture.location(in: view), dragStartLocation)
                }
            case .ended:
                if dragActive || abs(t.x) >= 30 || abs(t.y) >= 30 {
                    onDragEnd(CGSize(width: t.x, height: t.y), gesture.location(in: view), dragStartLocation)
                }
                dragActive = false
            case .cancelled, .failed:
                if dragActive { onDragCancelled() }
                dragActive = false
            default:
                break
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        /// 长按与 pan 互斥：一旦进入长按倍速，移动不再触发亮度/进度手势
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            false
        }

        /// 外层 UIScrollView 的 pan 必须等待播放器 pan 失败：在播放器区域内纵向滑动只调亮度，不滚动详情页。
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            otherGestureRecognizer is UIPanGestureRecognizer && otherGestureRecognizer !== gestureRecognizer
        }
    }
}

/// 播放器右上角紧凑音量滑块：2.5pt 细轨道 + 9pt 白色小圆点（按住放大到 11pt），
/// 视觉宽度 60pt、命中区高度 44pt，替代系统默认粗轨道/大 thumb 的 Slider。
private struct CompactVolumeSlider: View {
    let value: Double
    var onInteract: () -> Void = {}
    let onChange: (Double) -> Void
    @State private var dragging = false
    @State private var dragValue: Double = 0

    private var shown: Double { dragging ? dragValue : value }
    private var thumbSize: CGFloat { dragging ? 11 : 9 }

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let ratio = min(max(shown, 0), 1)
            // 轨道与圆点都落在滑块自身宽度内：ratio=0 时圆点贴左缘但不越过，ratio=1 时贴右缘但不越过
            let trackWidth = max(width - thumbSize, 1)
            let thumbX = trackWidth * ratio
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: trackWidth, height: 2.5)
                Capsule()
                    .fill(Color.white)
                    .frame(width: trackWidth * ratio, height: 2.5)
                Circle()
                    .fill(Color.white)
                    .frame(width: thumbSize, height: thumbSize)
                    .offset(x: thumbX)
                    .shadow(color: .black.opacity(0.45), radius: 2, y: 0.5)
            }
            .frame(maxHeight: .infinity, alignment: .center)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let r = min(max(gesture.location.x / trackWidth, 0), 1)
                        dragging = true
                        dragValue = r
                        onInteract()
                        onChange(r)
                    }
                    .onEnded { gesture in
                        let r = min(max(gesture.location.x / trackWidth, 0), 1)
                        dragging = false
                        dragValue = r
                        onInteract()
                        onChange(r)
                    }
            )
        }
        .frame(width: 60, height: 44)
        .accessibilityElement()
        .accessibilityLabel("音量")
        .accessibilityValue("\(Int(shown * 100))%")
        .accessibilityAdjustableAction { direction in
            let step = 0.1
            switch direction {
            case .increment: onInteract(); onChange(min(shown + step, 1))
            case .decrement: onInteract(); onChange(max(shown - step, 0))
            @unknown default: break
            }
        }
    }
}
