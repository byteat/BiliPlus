import SwiftUI
import UIKit
import AVFoundation
import Combine

/// 播放器：AVPlayerLayer + 弹幕层 + 控件层。封面始终作为兜底背景，视频源不可用时不会黑屏。
struct PlayerView: View {
    let video: Video
    var pgcEpisode: BangumiEpisode? = nil
    var seasonID: Int? = nil

    @State private var player = AVPlayer()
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
    @State private var inWatchLater = false
    @State private var actionNotice: String?
    @State private var danmakuItems: [DanmakuItem] = []
    @State private var sponsorSegments: [SponsorSegment] = []
    @State private var lastSkipKey = ""
    @State private var showDanmakuComposer = false
    @State private var showReport = false
    @State private var reportReason = 6
    @State private var reportDetail = ""
    @State private var subtitleLines: [SubtitleLine] = []
    @State private var streamRetryCount = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(reduceMotion ? MotionToken.fade : .snappy(duration: 0.22), value: actionNotice)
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
                        .appGlass(.capsule, onMedia: true)
                        .hitArea44()
                }

                Spacer()

                // 发弹幕
                Button { showDanmakuComposer = true } label: {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .appGlass(.capsule, onMedia: true)
                        .hitArea44()
                }
                .accessibilityLabel("发送弹幕")

                // 弹幕开关
                Button { PlayerStore.shared.showDanmaku.toggle() } label: {
                    Image(systemName: PlayerStore.shared.showDanmaku
                          ? "bubble.left.and.bubble.right.fill" : "bubble.left.and.bubble.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(PlayerStore.shared.showDanmaku ? .white : .white.opacity(0.6))
                        .frame(width: 30, height: 30)
                        .appGlass(.capsule, onMedia: true)
                        .hitArea44()
                }
                .accessibilityLabel(PlayerStore.shared.showDanmaku ? "关闭弹幕" : "开启弹幕")

                // 下载
                Button {
                    DownloadManager.shared.enqueue(video, quality: SettingsStore.shared.downloadQuality)
                    showNotice("已开始下载")
                } label: {
                    Image(systemName: "arrow.down.to.line")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .appGlass(.capsule, onMedia: true)
                        .hitArea44()
                }
                .accessibilityLabel("下载")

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

    // MARK: - 播放器生命周期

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

        // 画中画由系统播放器 AVPlayerViewController 自动管理
    }

    private func teardownPlayer() {
        if let token = timeObserver {
            player.removeTimeObserver(token)
        }
        timeObserver = nil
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
