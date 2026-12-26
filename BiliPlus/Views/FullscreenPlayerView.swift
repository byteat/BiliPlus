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
    @State private var showMore = false
    @State private var showDanmakuSettings = false
    @State private var showSubtitleSettings = false
    @State private var downloadRequest: DownloadRequest?
    @State private var notice: String?
    /// 上下滑调亮度前的原始亮度，离开全屏时恢复
    @State private var brightnessBeforeGesture: CGFloat?
    /// 当前是否正处于长按倍速，退出全屏时兜底恢复原速
    @State private var longPressActive = false
    /// 已经进入过横屏才响应「转回竖屏自动退出」，避免首次旋转请求发出前误判
    @State private var enteredLandscape = false

    private var player: AVPlayer { PlayerStore.shared.player }
    /// 全屏更多面板内容实测高度：只在内容超过可用高度时滚动，内容少时保持贴合内容
    @State private var moreMenuContentHeight: CGFloat = 0
    private var position: Double { isScrubbing ? scrubValue : (pendingSeekTarget ?? PlayerStore.shared.position) }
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
            SystemPlayerView(player: player, allowsPiP: false)
                .ignoresSafeArea()

            // 弹幕层与字幕层：与详情页共用 PlayerStore 中的弹幕/字幕数据与 AVPlayer 时钟，
            // 进入全屏不重建、不丢弹幕；关闭弹幕/字幕时对应层不渲染。
            DanmakuOverlay(items: PlayerStore.shared.danmakuItems, time: PlayerStore.shared.danmakuTime)
                .allowsHitTesting(SettingsStore.shared.danmakuTapEnabled)
            if SettingsStore.shared.subtitleEnabled, !PlayerStore.shared.subtitleLines.isEmpty {
                VStack {
                    Spacer()
                    SubtitleOverlay(lines: PlayerStore.shared.subtitleLines, position: position)
                        .padding(.bottom, 60)
                        .padding(.horizontal, 20)
                }
                .allowsHitTesting(false)
            }

            // 手势层放在控件层之下：与详情页 PlayerView 共用 PlayerGestureCatcher，
            // 按钮/进度条/菜单在上方优先接收触摸；横竖屏都用当前布局尺寸换算坐标。
            GeometryReader { geo in
                PlayerGestureCatcher(
                    onDragEnd: { translation in
                        handleDrag(translation, in: geo.size)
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
                .onAppear {
                    if geo.size.width > geo.size.height { enteredLandscape = true }
                }
                .onChange(of: geo.size) { _, newSize in
                    handleViewportChange(newSize)
                }
            }

            if controlsVisible {
                VStack(spacing: 0) {
                    // 顶部：退出按钮在左，标题紧邻其右并靠左对齐
                    HStack(spacing: 10) {
                        Button {
                            dismiss()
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

                    HStack(spacing: 8) {
                        Text(timeText(Int(position)))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white)
                        // 高能波峰单独放在进度条上方一行，与进度条轨道不交叉、不重叠
                        VStack(spacing: 0) {
                            if SettingsStore.shared.showViewPoints, !PlayerStore.shared.playerViewPoints.isEmpty {
                                ViewPointWave(points: PlayerStore.shared.playerViewPoints, duration: PlayerStore.shared.duration)
                                    .frame(height: 13)
                                    .allowsHitTesting(false)
                                    .accessibilityIdentifier("viewpoint-wave-fullscreen")
                            }
                            PlaybackProgressBar(
                                position: position,
                                duration: max(PlayerStore.shared.duration, 1),
                                height: 2.5,
                                sponsorSegments: PlayerStore.shared.sponsorSegments,
                                previewContext: seekPreviewContext,
                                onScrub: { target in
                                    scrubValue = target
                                    isScrubbing = true
                                },
                                onCommit: { target in
                                    seekTo(target)
                                }
                            )
                            .frame(height: 22)
                        }
                        .frame(height: 36, alignment: .center)
                        Text(timeText(Int(max(PlayerStore.shared.duration - position, 0))))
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
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
            }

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
        .sheet(isPresented: $showSubtitleSettings) {
            SubtitleSettingsSheet()
        }
        // 进度条画面预览：全屏单独挂载时也确保当前分 P 的元数据与当前位置雪碧图已预取（与详情页共用缓存）
        .task(id: currentCID) {
            if let context = seekPreviewContext {
                await SeekPreviewStore.shared.prefetchSheet(bvid: context.bvid, cid: context.cid, at: PlayerStore.shared.position)
            }
        }
        .sheet(item: $downloadRequest) { DownloadQualitySheet(request: $0) }
        .animation(reduceMotion ? nil : MotionToken.menu, value: showMore)
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--screenshot-fullscreen-more") {
                showMore = true
            }
            OrientationManager.shared.enterLandscape()
        }
        // 设备物理旋转兜底：除了监测布局尺寸变化，也直接监听 UIDevice 方向；
        // 已进入横屏全屏后设备转到竖屏 → 关闭全屏覆盖层回到详情页，保持 AVPlayer 继续播放。
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
            let deviceOrientation = UIDevice.current.orientation
            if deviceOrientation.isLandscape {
                enteredLandscape = true
            } else if deviceOrientation.isPortrait, enteredLandscape, OrientationManager.shared.isInterfacePortrait {
                // 仅在界面方向也已回到竖屏时退出；按钮触发的程序化横屏期间物理设备可能仍竖置
                exitFullscreenForPortrait()
            }
        }
        // UI 自动化测试用：模拟「横屏全屏后设备转回竖屏」走同一退出路径（仅带该参数时触发）
        .task(id: enteredLandscape) {
            guard enteredLandscape, ProcessInfo.processInfo.arguments.contains("--simulate-portrait-return") else { return }
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            handleViewportChange(CGSize(width: 402, height: 874))
        }
        .onChange(of: PlayerStore.shared.position) { _, newPosition in
            if let pending = pendingSeekTarget, abs(newPosition - pending) <= 0.6 {
                clearPendingSeek()
            }
        }
        .onDisappear {
            clearPendingSeek()
            if longPressActive {
                PlayerStore.shared.applyLongPressSpeed(false)
                longPressActive = false
            }
            restoreBrightnessIfNeeded()
            OrientationManager.shared.exitPortrait()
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

    /// 横向滑动按屏幕宽度比例跳转进度；纵向滑动调亮度；开关与 PlayerView 同源
    private func handleDrag(_ translation: CGSize, in size: CGSize) {
        let dx = translation.width
        let dy = translation.height
        if abs(dx) > abs(dy), SettingsStore.shared.swipeVolumeEnabled {
            // 右滑快进 / 左滑快退：满屏宽度滑动幅度随时长增加，10 分钟视频约 90 秒、上限 300 秒
            let duration = max(PlayerStore.shared.duration, 1)
            let fullSwipe = min(300, max(15, duration * 0.15))
            let delta = Double(dx / max(size.width, 1)) * fullSwipe
            guard abs(delta) >= 1 else { revealControls(); return }
            NSLog("%@", "[FullscreenPlayer] swipe-seek dx=\(Int(dx)) width=\(Int(size.width)) duration=\(Int(duration)) delta=\(String(format: "%.1f", delta))")
            seek(by: delta)
        } else if abs(dy) > abs(dx), SettingsStore.shared.swipeBrightnessEnabled {
            // 下滑降亮度 / 上滑升亮度；首次手势前记录原始亮度，离开全屏时恢复
            if brightnessBeforeGesture == nil { brightnessBeforeGesture = UIScreen.main.brightness }
            let delta = CGFloat(-dy / 400)
            let old = UIScreen.main.brightness
            let newBrightness = min(1, max(0.05, old + delta))
            UIScreen.main.brightness = newBrightness
            NSLog("%@", "[FullscreenPlayer] swipe-brightness dy=\(Int(dy)) \(Int(old * 100))%->\(Int(newBrightness * 100))%")
            flash("亮度 \(Int(newBrightness * 100))%")
        } else if abs(dx) > abs(dy), !SettingsStore.shared.swipeVolumeEnabled {
            NSLog("%@", "[FullscreenPlayer] swipe-seek disabled")
        } else if abs(dy) > abs(dx), !SettingsStore.shared.swipeBrightnessEnabled {
            NSLog("%@", "[FullscreenPlayer] swipe-brightness disabled")
        }
        revealControls()
    }

    private func revealControls() {
        if !controlsVisible {
            withAnimation(reduceMotion ? nil : MotionToken.fade) { controlsVisible = true }
        }
    }

    private func restoreBrightnessIfNeeded() {
        if let original = brightnessBeforeGesture {
            UIScreen.main.brightness = original
            brightnessBeforeGesture = nil
            NSLog("%@", "[FullscreenPlayer] brightness restored to \(Int(original * 100))%")
        }
    }

    /// 界面方向变化：进入过横屏后转回竖屏则退出全屏回详情页；只关全屏覆盖层，不暂停/不重建播放器
    private func handleViewportChange(_ size: CGSize) {
        let isLandscape = size.width > size.height
        if isLandscape {
            enteredLandscape = true
        } else if enteredLandscape {
            exitFullscreenForPortrait()
        }
    }

    private func exitFullscreenForPortrait() {
        guard PlayerStore.shared.fullscreenPresented else { return }
        NSLog("%@", "[FullscreenPlayer] portrait detected -> dismiss fullscreen keep playback isPlaying=\(PlayerStore.shared.isPlaying) rate=\(player.rate)")
        // 先立即锁回竖屏并启动带重试的几何更新（可跨过 fullScreenCover 关闭动画），再关闭覆盖层；
        // 只关覆盖层，不 pause / replaceCurrentItem / close，底层 PlayerView 继续播放。
        OrientationManager.shared.exitPortrait()
        PlayerStore.shared.fullscreenPresented = false
        // 同时走 SwiftUI 环境的 dismiss：fullScreenCover 的 isPresented 绑定由系统关闭，确保只关闭覆盖层、不触碰 AVPlayer
        dismiss()
    }

    // MARK: - 全屏更多菜单

    /// 更多面板：内容高度小于可用高度时保持内容高度；超过时固定为可用高度并在面板内滚动
    private func fullscreenMoreMenu(maxHeight: CGFloat) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            fullscreenMoreMenuContent
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: FullscreenMoreMenuHeightKey.self, value: proxy.size.height)
                    }
                )
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 248)
        .frame(height: min(max(moreMenuContentHeight > 0 ? moreMenuContentHeight : maxHeight, 1), maxHeight))
        .appGlass(.card)
        .accessibilityIdentifier("fullscreen-more-menu")
        .onPreferenceChange(FullscreenMoreMenuHeightKey.self) { height in
            if abs(height - moreMenuContentHeight) > 0.5 { moreMenuContentHeight = height }
        }
    }

    private var subtitleDetail: String {
        guard SettingsStore.shared.subtitleEnabled else { return "关" }
        let tracks = PlayerStore.shared.subtitleTracks
        let wanted = PlayerStore.shared.subtitleTrackID
        if let track = tracks.first(where: { $0.id == wanted }) ?? tracks.first(where: { $0.lan.hasPrefix("zh") }) ?? tracks.first {
            return track.label
        }
        return "开"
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

            Button {
                showMore = false
                showSubtitleSettings = true
            } label: {
                fsRow(symbol: SettingsStore.shared.subtitleEnabled ? "captions.bubble.fill" : "captions.bubble",
                      title: "字幕设置", detail: subtitleDetail, chevron: true)
            }
            .buttonStyle(.plain)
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


/// 全屏更多面板内容高度测量
private struct FullscreenMoreMenuHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
