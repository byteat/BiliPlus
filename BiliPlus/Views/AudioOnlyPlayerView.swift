import SwiftUI
import AVFoundation

/// 听视频：独立全屏播放页。只展示真实视频的封面、元数据、统计与播放控件，
/// 不挂载 AVPlayerLayer；复用 PlayerStore 的全局 AVPlayer 继续播放声音。
struct AudioOnlyPlayerView: View {
    /// 点击评论数：退出听视频页并回到当前视频的评论分段。
    let onOpenComments: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showPlaylist = false
    @State private var showSleep = false
    @State private var isScrubbing = false
    @State private var scrubValue: Double = 0
    /// 0.25s 周期观察者驱动的实时进度（不依赖 TimelineView 或 1s 全局节流）
    @State private var currentTime: Double = 0
    @State private var timeObserverToken: Any?
    @State private var descExpanded = false

    private var player: AVPlayer { PlayerStore.shared.player }
    private var video: Video? { PlayerStore.shared.current }

    private var duration: Double {
        let value = PlayerStore.shared.duration > 0
            ? PlayerStore.shared.duration
            : player.currentItem?.duration.seconds ?? 0
        return value.isFinite && value > 0 ? value : 0
    }

    private var publishedText: String {
        guard let video, let date = video.publishedAt else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return "发布于 \(formatter.string(from: date))"
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            ZStack {
                WallpaperBackground()

                if let video {
                    GeometryReader { geo in
                        VStack(spacing: 0) {
                            header
                            VStack(spacing: 14) {
                                cover(video, containerWidth: geo.size.width - 40)
                                information(video)
                                statistics(video)
                                descriptionSection(video)
                                Spacer(minLength: 0)
                                controls
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 8)
                            .padding(.bottom, 12)
                        }
                    }
                } else {
                    VStack(spacing: 10) {
                        ProgressView()
                        Text("正在准备播放…").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .sheet(isPresented: $showPlaylist) { playlistSheet }
        .sheet(isPresented: $showSleep) { sleepSheet }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { _ in
            guard PlayerStore.shared.sleepAfterCurrent else { return }
            PlayerStore.shared.close()
            PlayerStore.shared.audioOnly = false
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            // 听视频期间进后台兜底停一次自动画中画，音频由后台音频会话继续播放
            PlayerPictureInPictureRef.shared.suppressPiPIfNeeded()
        }
        .onAppear {
            guard timeObserverToken == nil else { return }
            timeObserverToken = player.addPeriodicTimeObserver(
                forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
                queue: .main
            ) { time in
                guard PlayerStore.shared.player.currentItem != nil else { return }
                currentTime = time.seconds.isFinite && time.seconds >= 0 ? time.seconds : 0
            }
            currentTime = player.currentTime().seconds.isFinite ? player.currentTime().seconds : PlayerStore.shared.position
        }
        .onDisappear {
            if let timeObserverToken {
                player.removeTimeObserver(timeObserverToken)
                self.timeObserverToken = nil
            }
        }
        .task(id: video?.id) {
            guard let video else { return }
            let stats = video.stats
            let needsDetail = (stats.like == 0 && stats.coin == 0 && stats.favorite == 0)
                || video.uploader.face.isEmpty || video.description.isEmpty
            guard needsDetail, let full = await BiliService.shared.video(bvid: video.bvid),
                  !Task.isCancelled, PlayerStore.shared.current?.bvid == video.bvid else { return }
            // 回填完整详情（头像/真实统计/简介），保留当前播放状态与进度，不重载流
            PlayerStore.shared.current = full
            PlayerStore.shared.duration = Double(full.duration)
        }
    }

    // MARK: - 顶部导航

    private var header: some View {
        HStack {
            Button {
                PlayerStore.shared.audioOnly = false
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel("退出听视频")

            Spacer(minLength: 0)

            Text("听视频")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            Button {
                showSleep = true
            } label: {
                Image(systemName: sleepActive ? "moon.zzz.fill" : "moon.zzz")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(sleepActive ? SettingsStore.shared.accent.color : .primary)
                    // 发光只作用于图标层，不破坏玻璃按钮身份
                    .shadow(color: sleepActive ? SettingsStore.shared.accent.color.opacity(0.7) : .clear, radius: 8)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(sleepActive ? "定时退出已启用，\(sleepStatusText)" : "定时退出")
        }
        .padding(.horizontal, 10)
    }

    // MARK: - 封面与信息

    private func cover(_ video: Video, containerWidth: CGFloat) -> some View {
        CoverImage(url: video.coverURL, cornerRadius: 22, expand: false, tapToZoom: true)
            .frame(width: coverWidth(containerWidth), height: coverWidth(containerWidth) * 9 / 16)
            .clipped()
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color(uiColor: .separator), lineWidth: 0.5)
            }
            .shadow(radius: 14, y: 6)
            .accessibilityLabel("视频封面")
    }

    private func coverWidth(_ containerWidth: CGFloat) -> CGFloat {
        // 80% 屏宽（iPhone 17 402pt → 约 321.6pt），不写死机型尺寸
        containerWidth * 0.80
    }

    private func information(_ video: Video) -> some View {
        VStack(spacing: 10) {
            Text(video.title)
                .font(.title3.bold())
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            HStack(spacing: 6) {
                AsyncAvatar(url: video.uploader.face, size: 34)
                Text(video.uploader.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                Text(video.bvid)
                if !publishedText.isEmpty {
                    Text("·")
                    Text(publishedText)
                }
                // 已显示完整发布时间（含时分），不再重复显示 relativeDate
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
    }

    // MARK: - 统计（评论数可点击进入评论区）

    private func statistics(_ video: Video) -> some View {
        DetailGlassCard(cornerRadius: 18) {
            HStack(spacing: 0) {
                stat(symbol: "hand.thumbsup", count: video.stats.like, label: "点赞")
                stat(symbol: "banknote", count: video.stats.coin, label: "投币")
                stat(symbol: "star", count: video.stats.favorite, label: "收藏")
                stat(symbol: "square.and.arrow.up", count: video.stats.share, label: "分享")
                Button(action: onOpenComments) {
                    statContent(symbol: "bubble.left", count: video.stats.reply)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("查看 \(video.stats.reply) 条评论")
            }
            .padding(.vertical, 12)
        }
    }

    private func stat(symbol: String, count: Int, label: String) -> some View {
        statContent(symbol: symbol, count: count)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(label) \(compactNumber(count))")
    }

    private func statContent(symbol: String, count: Int) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.primary)
            Text(compactNumber(count))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func descriptionSection(_ video: Video) -> some View {
        let text = video.description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(text)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(descExpanded ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if text.count > 60 {
                    Button(descExpanded ? "收起简介" : "展开简介") {
                        descExpanded.toggle()
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                    .frame(minHeight: 32)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                GlassCardSurface(shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
            )
        }
    }

    // MARK: - 播放控件

    private var controls: some View {
        let current = isScrubbing ? scrubValue : currentTime
        let total = duration

        return VStack(spacing: 10) {
            Slider(
                value: Binding(
                    get: { min(max(current, 0), max(total, 1)) },
                    set: { newValue in
                        scrubValue = newValue
                        seek(to: newValue)
                    }
                ),
                in: 0...max(total, 1),
                onEditingChanged: { editing in
                    isScrubbing = editing
                }
            )
            .tint(SettingsStore.shared.accent.color)
            .frame(height: 40)
            .accessibilityLabel("播放进度")
            .accessibilityValue("\(timeText(Int(current))) / \(timeText(Int(total)))")

            HStack {
                Text(timeText(Int(current)))
                Spacer()
                Text(timeText(Int(total)))
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .monospacedDigit()

            // 主播放控件单独一行：后退 / 播放 / 前进
            HStack(spacing: 52) {
                circleButton("gobackward.10", label: "后退 10 秒", size: 52) { seek(by: -10) }

                circleButton(
                    PlayerStore.shared.isPlaying ? "pause.fill" : "play.fill",
                    label: PlayerStore.shared.isPlaying ? "暂停" : "播放",
                    size: 72
                ) {
                    PlayerStore.shared.toggle()
                }

                circleButton("goforward.10", label: "前进 10 秒", size: 52) { seek(by: 10) }
            }
            .frame(maxWidth: .infinity)

            // 辅助控件单独一行：倍速 / 播放列表 / 定时退出
            HStack(spacing: 48) {
                speedButton
                circleButton("list.bullet", label: "播放列表", size: 48) { showPlaylist = true }
                sleepButton
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var sleepButton: some View {
        Button { showSleep = true } label: {
            VStack(spacing: 2) {
                Image(systemName: sleepActive ? "moon.zzz.fill" : "moon.zzz")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(sleepActive ? SettingsStore.shared.accent.color : .primary)
                    .shadow(color: sleepActive ? SettingsStore.shared.accent.color.opacity(0.7) : .clear, radius: 8)
                Text(sleepActive ? sleepStatusText : "定时")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(sleepActive ? SettingsStore.shared.accent.color : .secondary)
                    .lineLimit(1)
            }
            .frame(width: 56, height: 56)
            .appGlass(.circle)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(sleepActive ? "定时退出已启用，\(sleepStatusText)，点按调整" : "定时退出")
    }

    private var sleepStatusText: String {
        if PlayerStore.shared.sleepAfterCurrent { return "播完" }
        if let deadline = PlayerStore.shared.sleepDeadline {
            let minutes = max(1, Int(ceil(deadline.timeIntervalSinceNow / 60)))
            return "\(minutes)分"
        }
        return "定时"
    }

    private var speedButton: some View {
        let options: [Double] = [1.0, 1.25, 1.5, 2.0, 2.5]
        return Button {
            let index = options.firstIndex(where: { abs($0 - PlayerStore.shared.speed) < 0.01 }) ?? 0
            PlayerStore.shared.setSpeed(options[(index + 1) % options.count])
        } label: {
            Text(speedText(PlayerStore.shared.speed))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: 48, height: 48)
                .appGlass(.circle)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel("播放速度，当前 \(speedText(PlayerStore.shared.speed))，点按切换")
    }

    private func circleButton(_ symbol: String, label: String, size: CGFloat = 44, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size > 50 ? 22 : 17, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: size, height: size)
                .appGlass(.circle)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(label)
    }

    private func speedText(_ value: Double) -> String {
        value == value.rounded() ? String(format: "%.1fx", value) : String(format: "%gx", value)
    }

    private func seek(by delta: Double) {
        let live = player.currentTime().seconds
        let current = live.isFinite && live >= 0 ? live : PlayerStore.shared.position
        seek(to: current + delta)
    }

    private func seek(to seconds: Double) {
        let target = min(max(seconds, 0), duration)
        PlayerStore.shared.seek(to: target)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        scrubValue = target
    }

    // MARK: - 播放列表

    private var playlistSheet: some View {
        NavigationStack {
            List {
                if let video {
                    Section("分 P") {
                        ForEach(video.pages) { page in
                            Button {
                                PlayerStore.shared.play(video, pageID: page.cid)
                                showPlaylist = false
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: page.cid == PlayerStore.shared.selectedPageID ? "checkmark.circle.fill" : "play.circle")
                                        .foregroundStyle(page.cid == PlayerStore.shared.selectedPageID ? SettingsStore.shared.accent.color : .secondary)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("P\(page.page) \(page.part)")
                                            .font(.subheadline)
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.center)
                                            .lineLimit(nil)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Text(timeText(page.duration))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if video?.pages.isEmpty ?? true {
                    Text("当前视频没有分 P").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("播放列表")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { showPlaylist = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - 定时退出

    private var sleepSheet: some View {
        NavigationStack {
            List {
                Section("定时退出") {
                    sleepOption("关闭", detail: "不自动停止", selected: !sleepActive) {
                        PlayerStore.shared.scheduleSleep(minutes: nil)
                        showSleep = false
                    }
                    ForEach([5, 10, 15, 30, 60], id: \.self) { minutes in
                        sleepOption("\(minutes) 分钟后", detail: "到点暂停播放并关闭听视频", selected: minuteSelected(minutes)) {
                            PlayerStore.shared.scheduleSleep(minutes: minutes)
                            showSleep = false
                        }
                    }
                    sleepOption("当前播放完退出", detail: "本视频结束后关闭听视频", selected: PlayerStore.shared.sleepAfterCurrent) {
                        PlayerStore.shared.scheduleSleepAfterCurrent()
                        showSleep = false
                    }
                }
                Section {
                    Text("iOS 不允许 App 自行退出进程；到点会暂停播放并关闭听视频页。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("定时退出")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { showSleep = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var sleepActive: Bool {
        PlayerStore.shared.sleepDeadline != nil || PlayerStore.shared.sleepAfterCurrent
    }

    private func minuteSelected(_ minutes: Int) -> Bool {
        guard let deadline = PlayerStore.shared.sleepDeadline else { return false }
        return abs(deadline.timeIntervalSinceNow - Double(minutes * 60)) < 60
    }

    private func sleepOption(_ title: String, detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? SettingsStore.shared.accent.color : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline).foregroundStyle(.primary)
                    Text(detail).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
