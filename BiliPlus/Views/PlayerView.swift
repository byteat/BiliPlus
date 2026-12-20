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

    @State private var player = AVPlayer()
    @State private var playerLayer: AVPlayerLayer = {
        let layer = AVPlayerLayer()
        layer.videoGravity = .resizeAspect
        // 透明背景：视频首帧尚未就绪或加载失败时露出封面
        layer.backgroundColor = UIColor.clear.cgColor
        return layer
    }()
    @State private var timeObserver: Any?
    @State private var pipController: AVPictureInPictureController?
    @State private var showControls = true
    @State private var speedLocked = false
    @State private var longPressActive = false
    @State private var fill = true
    @State private var lastVolumeDrag: CGFloat = 0
    @State private var lastBrightnessDrag: CGFloat = 0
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
    @State private var inWatchLater = false
    @State private var actionNotice: String?
    @State private var danmakuItems: [DanmakuItem] = []
    @State private var sponsorSegments: [SponsorSegment] = []
    @State private var lastSkipKey = ""
    @State private var showDanmakuComposer = false
    @State private var showReport = false
    @State private var reportReason = 6
    @State private var reportDetail = ""
    @State private var showFullscreen = false
    @State private var subtitleLines: [SubtitleLine] = []
    @State private var streamRetryCount = 0

    private var currentCID: Int {
        PlayerStore.shared.selectedPageID ?? video.cid
    }

    private var currentQualityLabel: String {
        qualities.first { $0.qn == selectedQuality }?.label ?? "1080P"
    }

    private var streamTaskKey: String {
        "\(currentCID)-\(selectedQuality)-\(pgcEpisode?.id ?? 0)"
    }

    var body: some View {
        ZStack {
            // 1. 系统原生播放器（自带控件、全屏、画中画、音量/亮度手势）
            SystemPlayerView(player: player, allowsPiP: true)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 2. 顶部工具条（画质/弹幕/发弹幕/下载/稍后再看/分享）
            topTools

            // 3. 弹幕层与字幕层（叠加在系统播放器之上，不拦截触摸）
            if !streamError {
                DanmakuOverlay(items: danmakuItems)
                    .allowsHitTesting(false)
                if SettingsStore.shared.subtitleEnabled, !subtitleLines.isEmpty {
                    VStack {
                        Spacer()
                        SubtitleOverlay(lines: subtitleLines, position: PlayerStore.shared.position)
                            .padding(.bottom, 60)
                            .padding(.horizontal, 20)
                    }
                    .allowsHitTesting(false)
                }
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
                .background(.black.opacity(0.5), in: Capsule())
                .allowsHitTesting(false)
            } else if streamError {
                Button {
                    Task { await loadStream(cid: currentCID) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text("视频源加载失败，点按重试")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(.black.opacity(0.55), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.25), lineWidth: 0.5))
                }
                .buttonStyle(.plain)
            }

            if let actionNotice {
                Text(actionNotice)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.62), in: Capsule())
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(.snappy(duration: 0.22), value: actionNotice)
        .clipped()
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
        .sheet(isPresented: $showDanmakuComposer) {
            DanmakuComposerView(
                bvid: video.bvid,
                cid: currentCID,
                position: PlayerStore.shared.position
            ) { item in
                if let item {
                    danmakuItems.append(item)
                    showNotice("弹幕已发送")
                }
            }
        }
        .preferredColorScheme(SettingsStore.shared.darkPlayer ? .dark : nil)
        .onAppear { setupPlayer() }
        .task(id: streamTaskKey) {
            await loadStream(cid: currentCID)
        }
        .task(id: currentCID) {
            let cid = currentCID
            if SettingsStore.shared.subtitleEnabled {
                let tracks = await BiliService.shared.subtitleTracks(bvid: video.bvid, cid: cid)
                let preferred = tracks.first { $0.lan.hasPrefix("zh") } ?? tracks.first
                if let preferred, !Task.isCancelled {
                    subtitleLines = await BiliService.shared.subtitleLines(for: preferred)
                } else {
                    subtitleLines = []
                }
            } else {
                subtitleLines = []
            }
        }
        .task(id: currentCID) {
            lastSkipKey = ""
            let items = await BiliService.shared.danmaku(
                cid: currentCID,
                aid: video.aid,
                duration: video.duration
            )
            if !Task.isCancelled {
                danmakuItems = items
            }
            let segments = await BiliService.shared.sponsorSegments(bvid: video.bvid, cid: currentCID)
            if !Task.isCancelled {
                sponsorSegments = segments
            }
        }
        .onDisappear {
            PlayerStore.shared.saveProgress()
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
        .onReceive(player.publisher(for: \.currentItem?.status)) { status in
            guard status == .failed, let error = player.currentItem?.error else { return }
            // CDN 401/403 或解码失败时自动切换线路重试
            if streamRetryCount < 2 {
                streamRetryCount += 1
                showNotice("播放线路异常，正在重试（\\(streamRetryCount)/2）")
                Task {
                    try? await Task.sleep(for: .milliseconds(400))
                    await loadStream(cid: currentCID)
                }
            } else {
                streamError = true
                showNotice("播放失败：\\(error.localizedDescription)")
            }
        }
        .onChange(of: PlayerStore.shared.pipRequested) { _, requested in
            if requested {
                PlayerStore.shared.saveProgress()
                if let pipController, !pipController.isPictureInPictureActive {
                    pipController.startPictureInPicture()
                }
                PlayerStore.shared.pipRequested = false
            } else {
                restoreProgressAfterPiP()
            }
        }
        .simultaneousGesture(
            MagnifyGesture()
                .onEnded { value in
                    withAnimation {
                        fill = value.magnification >= 1
                        playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
                    }
                }
        )
    }

    // MARK: - 顶部工具条（系统播放器之外的功能入口）

    private var topTools: some View {
        VStack {
            HStack(spacing: 8) {
                // 画质
                Menu {
                    ForEach(qualities) { option in
                        Button {
                            selectedQuality = option.qn
                            Task { await loadStream(cid: currentCID) }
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
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .appGlass(.capsule)
                }

                Spacer()

                // 发弹幕
                Button { showDanmakuComposer = true } label: {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .appGlass(.capsule)
                }

                // 弹幕开关
                Button { PlayerStore.shared.showDanmaku.toggle() } label: {
                    Image(systemName: PlayerStore.shared.showDanmaku
                          ? "bubble.left.and.bubble.right.fill" : "bubble.left.and.bubble.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(PlayerStore.shared.showDanmaku ? .white : .white.opacity(0.6))
                        .frame(width: 30, height: 30)
                        .appGlass(.capsule)
                }

                // 下载
                Button {
                    DownloadManager.shared.enqueue(video, quality: SettingsStore.shared.downloadQuality)
                    showNotice("已开始下载")
                } label: {
                    Image(systemName: "arrow.down.to.line")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .appGlass(.capsule)
                }

                // 更多（稍后再看/不感兴趣/举报）
                Menu {
                    Button(inWatchLater ? "移出稍后再看" : "稍后再看") {
                        Task {
                            let result: ActionResult = inWatchLater
                                ? await BiliService.shared.removeFromWatchLater(aid: video.aid)
                                : await BiliService.shared.addToWatchLater(aid: video.aid, bvid: video.bvid)
                            if result.ok { inWatchLater.toggle() }
                            showNotice(result.message)
                        }
                    }
                    Button("不感兴趣") {
                        Task {
                            let result = await BiliService.shared.dislikeVideo(aid: video.aid, disliked: true)
                            showNotice(result.message)
                        }
                    }
                    Button("举报", role: .destructive) { showReport = true }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .appGlass(.capsule)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 6)
            Spacer()
        }
        .allowsHitTesting(true)
    }

    // MARK: - 遮罩与控件

    private var scrims: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(0.62), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: 82)
            Spacer(minLength: 0)
            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.72)], startPoint: .top, endPoint: .bottom)
                .frame(height: 96)
        }
        .allowsHitTesting(false)
    }

    private var controls: some View {
        GlassEffectContainer(spacing: 8) {
            VStack(spacing: 8) {
                topBar
                Spacer(minLength: 0)
                bottomBar
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .foregroundStyle(.white)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            if SettingsStore.shared.playerMode == .classic {
                Image(systemName: "play.rectangle.fill")
                    .font(.caption2)
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .layoutPriority(1)
            } else {
                Text(PlayerStore.shared.isPlaying ? "播放中" : "已暂停")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
            }

            Spacer(minLength: 4)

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
                HStack(spacing: 3) {
                    Text(currentQualityLabel)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                }
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 9)
                .frame(height: 28)
                .appGlass(.capsule)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                PlayerStore.shared.showDanmaku.toggle()
            } label: {
                Image(systemName: PlayerStore.shared.showDanmaku
                      ? "bubble.left.and.bubble.right.fill"
                      : "bubble.left.and.bubble.right")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 32, height: 28)
                    .appGlass(.capsule)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PlayerStore.shared.showDanmaku ? "关闭弹幕" : "开启弹幕")

            Menu {
                Button("发弹幕") { showDanmakuComposer = true }
                Button("画中画") { PlayerStore.shared.pipRequested = true }
                Button("下载视频（\(SettingsStore.shared.downloadQuality)）") {
                    DownloadManager.shared.enqueue(video, quality: SettingsStore.shared.downloadQuality)
                }
                Button(inWatchLater ? "移出稍后再看" : "稍后再看") {
                    Task {
                        let result: ActionResult
                        if inWatchLater {
                            result = await BiliService.shared.removeFromWatchLater(aid: video.aid)
                        } else {
                            result = await BiliService.shared.addToWatchLater(aid: video.aid, bvid: video.bvid)
                        }
                        if result.ok { inWatchLater.toggle() }
                        showNotice(result.message)
                    }
                }
                Button("不感兴趣") {
                    Task {
                        let result = await BiliService.shared.dislikeVideo(
                            aid: video.aid, disliked: true
                        )
                        showNotice(result.message)
                    }
                }
                Button("举报", role: .destructive) {
                    showReport = true
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 32, height: 28)
                    .appGlass(.capsule)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("更多")
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 8) {
            Button {
                PlayerStore.shared.toggle()
                if PlayerStore.shared.isPlaying {
                    // 用户主动播放时从头开始或从上次位置开始（由 seek 状态决定）
                    if player.currentTime().seconds < 0.1, PlayerStore.shared.position > 1 {
                        player.seek(to: CMTime(seconds: PlayerStore.shared.position, preferredTimescale: 600))
                    }
                }
            } label: {
                Image(systemName: PlayerStore.shared.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PlayerStore.shared.isPlaying ? "暂停" : "播放")

            Text(timeText(Int(PlayerStore.shared.position)))
                .font(.caption2.monospacedDigit())
                .frame(width: 36, alignment: .leading)

            PlayerScrubber(
                position: PlayerStore.shared.position,
                duration: max(PlayerStore.shared.duration, 1),
                accent: SettingsStore.shared.accent.color
            ) { seconds in
                PlayerStore.shared.seek(to: seconds)
                player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
            }
            .frame(height: 26)

            Text(timeText(Int(PlayerStore.shared.duration)))
                .font(.caption2.monospacedDigit())
                .frame(width: 40, alignment: .trailing)

            speedButton
            Button {
                showFullscreen = true
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 28, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("全屏")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .appGlass(.capsule)
        .foregroundStyle(.white)
    }

    /// 长按 2 倍速；上滑锁定、下滑恢复（官网 1069）
    private var speedButton: some View {
        Button {
            if !longPressActive {
                PlayerStore.shared.speed = PlayerStore.shared.speed == 2.0 ? 1.0 : 2.0
            }
        } label: {
            HStack(spacing: 2) {
                Text(PlayerStore.shared.speed == 2.0 ? "2x" : "1x")
                    .font(.caption2.weight(.bold))
                if speedLocked {
                    Image(systemName: "lock.fill").font(.system(size: 7))
                }
            }
            .frame(minWidth: 26, minHeight: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in
                    longPressActive = true
                    PlayerStore.shared.applyLongPressSpeed(true)
                }
        )
        .gesture(
            DragGesture(minimumDistance: 24)
                .onChanged { value in
                    if value.translation.height < -40 {
                        speedLocked = true
                        PlayerStore.shared.applyLongPressSpeed(true)
                    } else if value.translation.height > 40 {
                        speedLocked = false
                        PlayerStore.shared.applyLongPressSpeed(false)
                    }
                }
                .onEnded { _ in
                    longPressActive = false
                    if !speedLocked { PlayerStore.shared.applyLongPressSpeed(false) }
                }
        )
        .accessibilityLabel("倍速")
    }

    private var brightnessSwipeArea: some View {
        Color.clear
            .frame(width: 48)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        let delta = (lastBrightnessDrag - value.translation.height) / 300
                        lastBrightnessDrag = value.translation.height
                        UIScreen.main.brightness = min(max(UIScreen.main.brightness + delta, 0), 1)
                    }
                    .onEnded { _ in lastBrightnessDrag = 0 }
            )
    }

    private func handlePlaybackEnded() {
        guard SettingsStore.shared.autoPlayNext else { return }
        if let episode = pgcEpisode {
            NotificationCenter.default.post(name: .biliPlusNextEpisode, object: episode.id)
            return
        }
        guard let current = PlayerStore.shared.current else { return }
        let pages = current.pages
        guard pages.count > 1,
              let selected = PlayerStore.shared.selectedPageID,
              let index = pages.firstIndex(where: { $0.cid == selected }),
              index + 1 < pages.count else { return }
        let next = pages[index + 1]
        PlayerStore.shared.play(current, pageID: next.cid)
        showNotice("即将播放 \(next.part)")
    }

    private var volumeSwipeArea: some View {
        Color.clear
            .frame(width: 48)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        let delta = (lastVolumeDrag - value.translation.height) / 360
                        lastVolumeDrag = value.translation.height
                        PlayerStore.shared.volume = min(max(PlayerStore.shared.volume + delta, 0), 1)
                        player.volume = Float(PlayerStore.shared.volume)
                    }
                    .onEnded { _ in lastVolumeDrag = 0 }
            )
    }

    // MARK: - 播放器生命周期

    /// 画中画恢复 / 重新进入播放器时，从已下载视频的存档位置继续
    private func restoreProgressAfterPiP() {
        guard let current = PlayerStore.shared.current else { return }
        let saved = PlayerStore.shared.resumableSeconds(for: current)
        guard saved > 0 else { return }
        let currentTime = player.currentTime().seconds
        guard abs(currentTime - saved) > 1 else { return }
        player.seek(to: CMTime(seconds: saved, preferredTimescale: 600))
        PlayerStore.shared.position = saved
    }

    /// 获取真实播放流（DASH 合轨，失败回退合流 MP4；优先本地已下载文件），并恢复播放位置。
    private func loadStream(cid: Int) async {
        isLoadingStream = true
        streamError = false
        defer { isLoadingStream = false }

        let resumePosition = PlayerStore.shared.position > 1 ? PlayerStore.shared.position : 0
        var item: AVPlayerItem?

        if let local = DownloadManager.shared.localURL(for: video) {
            item = makeAssetItem(url: local)
        } else if let stream = await resolveStream(cid: cid) {
            if !stream.qualities.isEmpty { qualities = stream.qualities }
            if stream.duration > 0 { PlayerStore.shared.duration = stream.duration }

            if let videoTrack = stream.bestVideoTrack(
                preferring: selectedQuality,
                codecPreference: SettingsStore.shared.defaultCodec
            ) {
                if let audioTrack = stream.audioTrack(preference: SettingsStore.shared.defaultAudioQuality),
                   let composition = await makeComposition(
                    videoURL: videoTrack.url,
                    audioURL: audioTrack.url
                   ) {
                    item = AVPlayerItem(asset: composition)
                } else {
                    item = makeAssetItem(url: videoTrack.url)
                }
            } else if let muxed = stream.muxedURL {
                item = makeAssetItem(url: muxed)
            }
        }

        guard !Task.isCancelled else { return }
        guard let item else {
            streamError = true
            return
        }

        player.replaceCurrentItem(with: item)
        player.volume = Float(PlayerStore.shared.volume)

        let saved = PlayerStore.shared.resumableSeconds(for: video)
        let target = resumePosition > 0 ? resumePosition : saved
        if target > 0 {
            _ = await player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
            PlayerStore.shared.position = target
        }
        player.rate = PlayerStore.shared.isPlaying ? Float(PlayerStore.shared.speed) : 0
    }

    private func seek(by delta: Double) {
        let current = player.currentTime().seconds.isFinite ? player.currentTime().seconds : PlayerStore.shared.position
        let target = min(max(current + delta, 0), max(PlayerStore.shared.duration, 0))
        _ = player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        PlayerStore.shared.position = target
        showNotice(delta >= 0 ? "快进 \(Int(delta)) 秒" : "快退 \(Int(-delta)) 秒")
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

    private func resolveStream(cid: Int) async -> PlayStream? {
        if let episode = pgcEpisode, let sid = seasonID {
            return await BiliService.shared.pgcPlayStream(
                episodeID: episode.id,
                seasonID: sid,
                cid: episode.cid > 0 ? episode.cid : nil,
                bvid: episode.bvid,
                preferredQuality: selectedQuality
            )
        }
        return await BiliService.shared.playStream(
            for: video,
            cid: cid > 0 ? cid : nil,
            preferredQuality: selectedQuality
        )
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
                _ = await player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
                PlayerStore.shared.position = target
                showNotice("已跳过 \(segment.label)")
            }
            return
        }
    }

    private func makeAssetItem(url: URL) -> AVPlayerItem {
        let asset = AVURLAsset(
            url: url,
            options: ["AVURLAssetHTTPHeaderFieldsKey": APIClient.playbackHeaders]
        )
        return AVPlayerItem(asset: asset)
    }

    private func makeComposition(videoURL: URL, audioURL: URL) async -> AVMutableComposition? {
        let composition = AVMutableComposition()
        let videoAsset = AVURLAsset(
            url: videoURL,
            options: ["AVURLAssetHTTPHeaderFieldsKey": APIClient.playbackHeaders]
        )
        let audioAsset = AVURLAsset(
            url: audioURL,
            options: ["AVURLAssetHTTPHeaderFieldsKey": APIClient.playbackHeaders]
        )
        do {
            guard let sourceVideo = try await videoAsset.loadTracks(withMediaType: .video).first else {
                return nil
            }
            let videoDuration = try await videoAsset.load(.duration)
            let compVideo = composition.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid
            )
            try compVideo?.insertTimeRange(
                CMTimeRange(start: .zero, duration: videoDuration),
                of: sourceVideo,
                at: .zero
            )

            if let sourceAudio = try await audioAsset.loadTracks(withMediaType: .audio).first {
                let audioDuration = try await audioAsset.load(.duration)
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
                PlayerStore.shared.position = seconds
                checkSponsorSkip(at: seconds)
                if Date().timeIntervalSince(lastProgressSave) >= 2 {
                    PlayerStore.shared.saveProgress()
                    lastProgressSave = Date()
                }
            }
        }

        if AVPictureInPictureController.isPictureInPictureSupported() {
            pipController = AVPictureInPictureController(playerLayer: playerLayer)
            pipController?.canStartPictureInPictureAutomaticallyFromInline = true
        }
    }

    private func teardownPlayer() {
        if let token = timeObserver {
            player.removeTimeObserver(token)
        }
        timeObserver = nil
        pipController = nil
    }
}

// MARK: - 自定义进度条（替代系统 Slider，避免在深色玻璃上出现超大滑块）

struct PlayerScrubber: View {
    let position: Double
    let duration: Double
    let accent: Color
    let onSeek: (Double) -> Void

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let ratio = duration > 0 ? min(max(position / duration, 0), 1) : 0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.28))
                    .frame(height: 4)
                Capsule()
                    .fill(accent)
                    .frame(width: max(4, width * ratio), height: 4)
                Circle()
                    .fill(.white)
                    .frame(width: 12, height: 12)
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                    .offset(x: max(0, min(width - 12, width * ratio - 6)))
            }
            .frame(height: 24)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let next = min(max(value.location.x / width, 0), 1)
                        onSeek(next * duration)
                    }
            )
        }
        .frame(height: 24)
    }
}

extension Notification.Name {
    static let biliPlusNextEpisode = Notification.Name("biliPlusNextEpisode")
}

// MARK: - AVPlayerLayer 底层封装

private struct PlayerLayerHost: UIViewRepresentable {
    let layer: AVPlayerLayer

    func makeUIView(context: Context) -> PlayerHostView {
        let host = PlayerHostView()
        host.attach(layer)
        return host
    }

    func updateUIView(_ uiView: PlayerHostView, context: Context) {
        uiView.attach(layer)
    }
}

private final class PlayerHostView: UIView {
    private var attached: AVPlayerLayer?

    func attach(_ layer: AVPlayerLayer) {
        guard attached !== layer else { return }
        attached?.removeFromSuperlayer()
        attached = layer
        layer.frame = bounds
        self.layer.addSublayer(layer)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        attached?.frame = bounds
    }
}
