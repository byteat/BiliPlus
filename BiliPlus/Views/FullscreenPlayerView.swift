import SwiftUI
import AVFoundation

/// 全屏播放：复用全局 AVPlayer（不重新解析线路、不丢进度）。
/// 顶部左侧返回与标题；中间后退/播放/前进；底部无滑块进度条，最右「…」收纳弹幕、下载、字幕、倍速等设置。
struct FullscreenPlayerView: View {
    let video: Video
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isScrubbing = false
    @State private var scrubValue: Double = 0
    /// 与详情页 PlayerView 同步：提交 seek 后固定显示目标，避免 timeObserver 回弹
    @State private var pendingSeekTarget: Double?
    @State private var pendingSeekWatchdog: Task<Void, Never>?
    @State private var controlsVisible = true
    @State private var hideControlsTask: Task<Void, Never>?
    @State private var showMore = false
    @State private var showDanmakuSettings = false
    @State private var downloadRequest: DownloadRequest?
    @State private var notice: String?
    /// PiliPlus 手势状态机（view.dart 895–1090 原生等价）
    @StateObject private var panModel = PlayerPanGestureModel()
    /// 手势调节期间的实时提示，松手即消失
    @State private var gestureHint: String?
    @State private var panStarted = false
    /// 上下滑调亮度前的原始亮度，离开全屏时恢复
    @State private var brightnessBeforeGesture: CGFloat?
    /// 当前是否正处于长按倍速，退出全屏时兜底恢复原速
    @State private var longPressActive = false
    private var player: AVPlayer { PlayerStore.shared.player }
    private var position: Double { isScrubbing ? scrubValue : (panModel.seekPreviewSeconds ?? pendingSeekTarget ?? PlayerStore.shared.position) }
    private var currentCID: Int { PlayerStore.shared.selectedPageID ?? (video.cid > 0 ? video.cid : (video.pages.first?.cid ?? 0)) }

    /// 进度条画面预览上下文：横屏空间更大，缩略图高度上限 84pt；本地离线文件不请求在线预览
    private var seekPreviewContext: SeekPreviewContext? {
        guard SettingsStore.shared.showSeekPreview else { return nil }
        let cid = currentCID
        guard cid > 0, !video.bvid.isEmpty else { return nil }
        if DownloadManager.shared.localURL(for: video, cid: cid) != nil { return nil }
        return SeekPreviewContext(bvid: video.bvid, cid: cid, preferredHeight: 84)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            SystemPlayerView(player: player, allowsPiP: false, role: .fullscreen)
                .ignoresSafeArea()

            // 弹幕层与字幕层：与详情页共用 PlayerStore 中的弹幕/字幕数据与 AVPlayer 时钟，
            // 进入全屏不重建、不丢弹幕；关闭弹幕/字幕时对应层不渲染。
            DanmakuOverlay(items: PlayerStore.shared.danmakuItems)
                .allowsHitTesting(SettingsStore.shared.danmakuTapEnabled)
            if SettingsStore.shared.subtitleEnabled {
                PlayerPositionReader { current in
                    let subPosition = isScrubbing ? scrubValue : (pendingSeekTarget ?? current)
                    if !PlayerStore.shared.subtitleLines.isEmpty {
                        VStack {
                            Spacer()
                            SubtitleOverlay(lines: PlayerStore.shared.subtitleLines, position: subPosition)
                                .padding(.bottom, 60)
                                .padding(.horizontal, 20)
                        }
                        .allowsHitTesting(false)
                    }
                }
            }

            // 手势层放在控件层之下：与详情页 PlayerView 共用 PlayerGestureCatcher，
            // 按钮/进度条/菜单在上方优先接收触摸；横竖屏都用当前布局尺寸换算坐标。
            GeometryReader { geo in
                PlayerGestureCatcher(
                    onDragChanged: { translation, location, startLocation in
                        panBeganIfNeeded(location: location)
                        applyPanEffect(panModel.panChanged(
                            translation: translation,
                            location: location,
                            snapshot: panSnapshot(in: geo.size)
                        ))
                    },
                    onDragEnd: { _, _, _ in
                        applyPanEffect(panModel.panEnded(snapshot: panSnapshot(in: geo.size)))
                    },
                    onDragCancelled: {
                        applyPanEffect(panModel.panCancelled())
                    },
                    onLongPress: { pressing in
                        handleLongPress(pressing)
                    }
                )
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .simultaneousGesture(
                    // 双击优先于单击：ExclusiveGesture 等双击判定失败后才触发单击显隐控件
                    SpatialTapGesture(count: 2)
                        .onEnded { value in
                            handleDoubleTap(at: value.location.x, width: geo.size.width)
                        }
                        .exclusively(before: SpatialTapGesture(count: 1)
                            .onEnded { _ in handleSingleTap() })
                )
            }

            // 手势调节实时提示：位于顶部，不与自动播放控件重叠，松手即消失
            if let gestureHint {
                Text(gestureHint)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassBadge(.capsule, onMedia: true)
                    .allowsHitTesting(false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .accessibilityIdentifier("fullscreen-gesture-hint")
            }

            VStack(spacing: 0) {
                // 顶部：退出按钮在左，标题紧邻其右并靠左对齐
                HStack(spacing: 10) {
                    Button {
                        // PiliPlus triggerFullScreen(false)：退出走状态机（恢复竖屏/状态栏）
                        PlayerOrientationCoordinator.shared.triggerFullScreen(status: false, isManualFS: true)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 46, height: 46)
                            .contentShape(Circle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .appGlass(.circle, onMedia: true)
                    .accessibilityLabel("退出全屏")

                    Text(video.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(nil)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("fullscreen-title")

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)

                Spacer()

                HStack(spacing: 30) {
                    circleButton("gobackward.10", label: "后退 10 秒", size: 50) {
                        seek(by: -10)
                    }
                    Button {
                        PlayerStore.shared.toggle()
                    } label: {
                        Image(systemName: PlayerStore.shared.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 29, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 78, height: 78)
                            .contentShape(Circle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .appGlass(.circle, onMedia: true)
                    .accessibilityLabel(PlayerStore.shared.isPlaying ? "暂停" : "播放")
                    circleButton("goforward.10", label: "前进 10 秒", size: 50) {
                        seek(by: 10)
                    }
                }

                Spacer()

                PlayerPositionReader { current in
                    let rowPosition = isScrubbing ? scrubValue : (pendingSeekTarget ?? current)
                    return HStack(spacing: 8) {
                        Text(timeText(Int(rowPosition)))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white)
                        PlaybackProgressBar(
                            position: rowPosition,
                            duration: max(PlayerStore.shared.duration, 1),
                            height: 2.5,
                            sponsorSegments: PlayerStore.shared.sponsorSegments,
                            viewPoints: SettingsStore.shared.showViewPoints ? PlayerStore.shared.playerViewPoints : [],
                            waveIdentifier: "viewpoint-wave-fullscreen",
                            controlHeight: 22,
                            previewContext: seekPreviewContext,
                            onScrub: { target in
                                scrubValue = target
                                isScrubbing = true
                                DanmakuFrameRate.shared.boost()
                            },
                            onCommit: { target in
                                seekTo(target)
                            }
                        )
                        Text(timeText(Int(max(PlayerStore.shared.duration - rowPosition, 0))))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white)
                        Button {
                            withAnimation(reduceMotion ? nil : MotionToken.ui) { showMore.toggle() }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .hitArea44()
                        .accessibilityLabel("更多")
                        .accessibilityIdentifier("fullscreen-more-button")
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 46)
                    .appGlass(.capsule, onMedia: true)
                    .onChange(of: rowPosition) { _, newPosition in
                        if let pending = pendingSeekTarget, abs(newPosition - pending) <= 0.6 {
                            clearPendingSeek()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .opacity(controlsVisible ? 1 : 0)
            .allowsHitTesting(controlsVisible)
            .animation(reduceMotion ? nil : MotionToken.fade, value: controlsVisible)


            if showMore {
                // 菜单只覆盖自身区域：打开时顶部退出、中间播放/快进按钮仍可直接点击。
                // 高度按当前可用屏幕尺寸封顶（横屏可用高度有限），超出部分在面板内滚动，不再顶出屏幕上沿。
                GeometryReader { geo in
                    let maxMenuHeight = max(160, geo.size.height - 66 - 8)
                    VStack {
                        Spacer(minLength: 0)
                        HStack {
                            Spacer(minLength: 0)
                            fullscreenMoreMenu(maxHeight: maxMenuHeight)
                        }
                    }
                    .padding(.trailing, 16)
                    .padding(.bottom, 66)
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.90, anchor: .bottomTrailing)))
                .animation(reduceMotion ? nil : MotionToken.menu, value: showMore)
            }

            if let notice {
                VStack {
                    Spacer()
                    Text(notice)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glassBadge(.capsule, onMedia: true)
                        .padding(.bottom, 120)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .contentShape(Rectangle())
        .sheet(isPresented: $showDanmakuSettings) {
            NavigationStack { DanmakuSettingsView() }
        }
        // 进度条画面预览：全屏单独挂载时也确保当前分 P 的元数据与当前位置雪碧图已预取（与详情页共用缓存）
        .task(id: currentCID) {
            if let context = seekPreviewContext {
                await SeekPreviewStore.shared.prefetchSheet(bvid: context.bvid, cid: context.cid, at: PlayerStore.shared.position)
            }
        }
        .sheet(item: $downloadRequest) { DownloadQualitySheet(request: $0) }
        .onAppear {
            #if DEBUG
            NSLog("%@", "[Fullscreen] cover appear")
            #endif
            if ProcessInfo.processInfo.arguments.contains("--screenshot-fullscreen-more") {
                showMore = true
            }
            DanmakuFrameRate.shared.boost()
        }
        // UI 自动化测试用：模拟「重力回竖退出」走 triggerFullScreen(false, isManualFS: false)
        // 同一退出路径（仅带该参数时触发；真实重力由 PlayerOrientationCoordinator 分派）
        .task(id: "simulate-portrait-return") {
            guard ProcessInfo.processInfo.arguments.contains("--simulate-portrait-return") else { return }
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            PlayerOrientationCoordinator.shared.triggerFullScreen(status: false, isManualFS: false)
        }
        .onDisappear {
            hideControlsTask?.cancel()
            applyPanEffect(panModel.panCancelled())
            clearPendingSeek()
            if longPressActive {
                PlayerStore.shared.applyLongPressSpeed(false)
                longPressActive = false
            }
            restoreBrightnessIfNeeded()
            DanmakuFrameRate.shared.reset()
        }
    }

    // MARK: - 手势（与详情页 PlayerView 一致）

    /// 单击：打开更多菜单时先收起菜单，否则显隐控件
    private func handleSingleTap() {
        if showMore {
            withAnimation(reduceMotion ? nil : MotionToken.ui) { showMore = false }
        } else {
            withAnimation(reduceMotion ? nil : MotionToken.fade) { controlsVisible.toggle() }
        }
    }

    /// 双击画面：右半 +15s / 左半 −15s（设置可关）；x 与 width 使用同一布局坐标空间，横屏同样成立
    private func handleDoubleTap(at x: CGFloat, width: CGFloat) {
        guard SettingsStore.shared.doubleTapSeekEnabled else { return }
        let isRightHalf = x > width / 2
        NSLog("%@", "[FullscreenPlayer] double-tap x=\(Int(x)) width=\(Int(width)) half=\(isRightHalf ? "right" : "left") seek=\(isRightHalf ? "+15" : "-15")")
        seek(by: isRightHalf ? 15 : -15)
        revealControls()
    }

    /// 长按画面任意位置：2.5x 倍速，松手恢复长按前的速度
    private func handleLongPress(_ pressing: Bool) {
        longPressActive = pressing
        PlayerStore.shared.applyLongPressSpeed(pressing)
        if pressing {
            NSLog("%@", "[FullscreenPlayer] long-press speed=\(PlayerStore.shared.speed)")
            flash("\(speedLabel(PlayerStore.shared.speed)) 倍速播放")
        } else {
            NSLog("%@", "[FullscreenPlayer] long-press ended speed=\(PlayerStore.shared.speed)")
        }
    }

    // MARK: - PiliPlus 手势状态机接线（view.dart 895–1090）

    /// 手势定型前先喂 panBegan（PiliPlus _onPanStart 每次 pan 开始重置状态）
    private func panBeganIfNeeded(location: CGPoint) {
        guard !panStarted else { return }
        panStarted = true
        panModel.panBegan(location: location)
    }

    /// 手势快照：把当前播放器状态喂给状态机
    private func panSnapshot(in size: CGSize) -> PlayerPanGestureModel.Snapshot {
        let currentMs = player.currentTime().seconds
        let positionMs = (currentMs.isFinite && currentMs > 0 ? currentMs : PlayerStore.shared.position) * 1000
        return PlayerPanGestureModel.Snapshot(
            size: size,
            durationMs: max(PlayerStore.shared.duration, 1) * 1000,
            currentPositionMs: positionMs,
            volume: Float(PlayerStore.shared.volume),
            brightness: UIScreen.main.brightness,
            isFullScreen: PlayerStore.shared.fullscreenPresented,
            volumeGestureEnabled: SettingsStore.shared.swipeBrightnessEnabled,
            brightnessGestureEnabled: SettingsStore.shared.swipeBrightnessEnabled
        )
    }

    /// 消费状态机输出
    private func applyPanEffect(_ effect: PlayerPanGestureModel.Effect) {
        switch effect {
        case .none:
            break
        case .hint(let text):
            gestureHint = text
            if text != nil { hideControlsTask?.cancel(); if controlsVisible { controlsVisible = false } }
        case .seekPreview(let seconds):
            gestureHint = PlayerPanGestureModel.seekHint(previewSeconds: seconds, cancel: false)
            hideControlsTask?.cancel()
            if controlsVisible { controlsVisible = false }
        case .seekCommit(let seconds):
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            seekTo(seconds)
        case .haptic:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .brightness(let value):
            UIScreen.main.brightness = value
            gestureHint = PlayerPanGestureModel.brightnessHint(value)
            hideControlsTask?.cancel()
            if controlsVisible { controlsVisible = false }
            if brightnessBeforeGesture == nil { brightnessBeforeGesture = value }
        case .volume(let value):
            PlayerStore.shared.volume = Double(value)
            player.volume = value
            gestureHint = PlayerPanGestureModel.volumeHint(value)
            hideControlsTask?.cancel()
            if controlsVisible { controlsVisible = false }
        case .fullscreen(let status):
            // 中区竖滑：上滑进入 / 下滑退出全屏（PiliPlus fullScreenTrigger，manual 语义）
            PlayerOrientationCoordinator.shared.triggerFullScreen(status: status, isManualFS: true)
        }
        if effect != .none { revealControls() }
    }

    private func revealControls() {
        if !controlsVisible {
            withAnimation(reduceMotion ? nil : MotionToken.fade) { controlsVisible = true }
        }
        hideControlsLater()
    }

    private func hideControlsLater() {
        hideControlsTask?.cancel()
        hideControlsTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, PlayerStore.shared.isPlaying else { return }
            withAnimation(reduceMotion ? nil : MotionToken.fade) { controlsVisible = false }
        }
    }

    private func restoreBrightnessIfNeeded() {
        if let original = brightnessBeforeGesture {
            UIScreen.main.brightness = original
            brightnessBeforeGesture = nil
            NSLog("%@", "[FullscreenPlayer] brightness restored to \(Int(original * 100))%")
        }
    }

    // MARK: - 全屏更多菜单

    /// 更多面板：内容高度小于可用高度时贴合内容；超过时固定为可用高度并在面板内滚动。
    /// 用 fixedSize + maxHeight 让 SwiftUI 直接测量，避免 Preference 回写 @State 引起的布局反馈与卡顿。
    private func fullscreenMoreMenu(maxHeight: CGFloat) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            fullscreenMoreMenuContent
                .fixedSize(horizontal: false, vertical: true)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 248)
        .frame(maxHeight: maxHeight)
        .appGlass(.card)
        .accessibilityIdentifier("fullscreen-more-menu")
    }

    private var fullscreenMoreMenuContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                PlayerStore.shared.showDanmaku.toggle()
                flash(PlayerStore.shared.showDanmaku ? "弹幕已开启" : "弹幕已关闭")
            } label: {
                fsRow(symbol: PlayerStore.shared.showDanmaku ? "checkmark" : "bubble.left.and.bubble.right",
                      title: "弹幕", detail: PlayerStore.shared.showDanmaku ? "开" : "关", chevron: false)
            }
            .buttonStyle(.plain)

            Button {
                showMore = false
                showDanmakuSettings = true
            } label: {
                fsRow(symbol: "slider.horizontal.3", title: "弹幕设置", detail: nil, chevron: false)
            }
            .buttonStyle(.plain)

            Button {
                showMore = false
                NotificationCenter.default.post(name: .biliPlusRefreshDanmaku, object: nil)
                flash("正在刷新弹幕…")
            } label: {
                fsRow(symbol: "arrow.clockwise", title: "刷新弹幕", detail: nil, chevron: false)
            }
            .buttonStyle(.plain)

            Button {
                let cid = currentCID
                downloadRequest = DownloadRequest(video: video, cid: cid)
            } label: {
                fsRow(symbol: "arrow.down.circle", title: "下载", detail: SettingsStore.shared.downloadQuality, chevron: false)
            }
            .buttonStyle(.plain)

            Toggle(isOn: Binding(
                get: { SettingsStore.shared.subtitleEnabled },
                set: { enabled in
                    SettingsStore.shared.subtitleEnabled = enabled
                    NSLog("%@", "[FullscreenSubtitle] toggle=\(enabled)")
                }
            )) {
                fsRow(symbol: SettingsStore.shared.subtitleEnabled ? "captions.bubble.fill" : "captions.bubble",
                      title: "字幕设置", detail: SettingsStore.shared.subtitleEnabled ? "开" : "关", chevron: false)
            }
            .tint(SettingsStore.shared.accent.color)
            .accessibilityIdentifier("fullscreen-more-subtitle")

            Divider().padding(.vertical, 4)

            fsExpandableRow(id: "speed", symbol: "speedometer", title: "倍速", detail: speedLabel(PlayerStore.shared.speed),
                            options: [0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 2.5, 3.0].map { (speedLabel($0), $0) },
                            isSelected: { abs(PlayerStore.shared.speed - $0) < 0.01 }) { value in
                PlayerStore.shared.setSpeed(value)
                flash("倍速 \(speedLabel(value))")
            }

            if !PlayerStore.shared.playerQualityOptions.isEmpty {
                fsExpandableRow(id: "quality", symbol: "rectangle.on.rectangle.angled", title: "清晰度",
                                detail: PlayerStore.shared.playerQualityOptions.first { $0.qn == PlayerStore.shared.playerQualityQN }?.label,
                                options: PlayerStore.shared.playerQualityOptions.map { ($0.label, $0.qn) },
                                isSelected: { $0 == PlayerStore.shared.playerQualityQN },
                                badgeFor: { qn in
                                    PlayerStore.shared.playerQualityOptions.first { $0.qn == qn }?.requiresVip ?? false
                                }) { qn in
                    PlayerStore.shared.playerSelectQuality?(qn)
                }
            }

            fsExpandableRow(id: "audio", symbol: "speaker.wave.2", title: "音质",
                            detail: [("highest", "自动（最高）"), ("192", "高 192K"), ("132", "中 132K"), ("64", "低 64K")]
                                .first { $0.0 == PlayerStore.shared.playerAudioQuality }?.1,
                            options: [("highest", "自动（最高）"), ("192", "高 192K"), ("132", "中 132K"), ("64", "低 64K")],
                            isSelected: { $0 == PlayerStore.shared.playerAudioQuality }) { key in
                PlayerStore.shared.playerSelectAudioQuality?(key)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(width: 248, alignment: .leading)
    }

    @State private var expandedRow: String?

    @ViewBuilder
    private func fsExpandableRow<T: Equatable>(id: String, symbol: String, title: String, detail: String?, options: [(String, T)], isSelected: @escaping (T) -> Bool, badgeFor: ((T) -> Bool)? = nil, onSelect: @escaping (T) -> Void) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : MotionToken.ui) {
                expandedRow = expandedRow == id ? nil : id
            }
        } label: {
            fsRow(symbol: symbol, title: title, detail: detail, chevron: expandedRow != id)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("fullscreen-more-\(id)")

        if expandedRow == id {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(options, id: \.0) { label, value in
                    Button {
                        onSelect(value)
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { expandedRow = nil }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isSelected(value) ? "checkmark" : "circle")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected(value) ? SettingsStore.shared.accent.color : Color.secondary)
                                .frame(width: 18)
                            Text(label).font(.subheadline).foregroundStyle(.primary)
                            Spacer(minLength: 4)
                            if let badgeFor, badgeFor(value) {
                                VipBigBadge(size: 16)
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.horizontal, 10)
                        .frame(minHeight: 40)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.leading, 12)
            .transition(.opacity)
        }
    }

    private func fsRow(symbol: String, title: String, detail: String?, chevron: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(SettingsStore.shared.accent.color)
                .frame(width: 22)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.primary)
            Spacer(minLength: 6)
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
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

    private func circleButton(_ symbol: String, label: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.34, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle())
        .appGlass(.circle, onMedia: true)
        .hitArea44()
        .accessibilityLabel(label)
    }

    private func speedLabel(_ value: Double) -> String {
        (value == value.rounded() ? String(format: "%.1f", value) : String(format: "%g", value)) + "x"
    }

    private func seek(by delta: Double) {
        let current = player.currentTime().seconds.isFinite ? player.currentTime().seconds : PlayerStore.shared.position
        let target = min(max(current + delta, 0), max(PlayerStore.shared.duration, 0))
        seekTo(target)
        flash(delta >= 0 ? "快进 \(Int(delta)) 秒" : "快退 \(Int(-delta)) 秒")
    }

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
            NSLog("%@", "[FullscreenPlayer] pendingSeek watchdog cleared target=\(clamped)")
        }
    }

    private func clearPendingSeek() {
        pendingSeekTarget = nil
        pendingSeekWatchdog?.cancel()
        pendingSeekWatchdog = nil
    }

    private func flash(_ text: String) {
        notice = text
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            if notice == text { notice = nil }
        }
    }
}
