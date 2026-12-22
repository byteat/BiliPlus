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
    @State private var controlsVisible = true
    @State private var showMore = false
    @State private var showDanmakuSettings = false
    @State private var notice: String?

    private var player: AVPlayer { PlayerStore.shared.player }
    private var position: Double { isScrubbing ? scrubValue : PlayerStore.shared.position }
    private var currentCID: Int { PlayerStore.shared.selectedPageID ?? (video.cid > 0 ? video.cid : (video.pages.first?.cid ?? 0)) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            SystemPlayerView(player: player, allowsPiP: false)
                .ignoresSafeArea()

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
                            .lineLimit(1)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("fullscreen-title")

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)

                    Spacer()

                    HStack(spacing: 22) {
                        circleButton("gobackward.15", label: "后退 15 秒", size: 44) {
                            seek(by: -15)
                        }
                        Button {
                            PlayerStore.shared.toggle()
                        } label: {
                            Image(systemName: PlayerStore.shared.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 70, height: 70)
                                .background(Color.black.opacity(0.38), in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressableButtonStyle())
                        .appGlass(.circle, onMedia: true)
                        .accessibilityLabel(PlayerStore.shared.isPlaying ? "暂停" : "播放")
                        circleButton("goforward.15", label: "前进 15 秒", size: 44) {
                            seek(by: 15)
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
                                onScrub: { target in
                                    scrubValue = target
                                    isScrubbing = true
                                },
                                onCommit: { target in
                                    isScrubbing = false
                                    player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
                                    PlayerStore.shared.position = target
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
                // 菜单只覆盖自身区域：打开时顶部退出、中间播放/快进按钮仍可直接点击
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        fullscreenMoreMenu
                    }
                }
                .padding(.trailing, 16)
                .padding(.bottom, 66)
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
                        .background(.black.opacity(0.65), in: Capsule())
                        .padding(.bottom, 120)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .contentShape(Rectangle())
        .onTapGesture {
            if showMore {
                withAnimation(reduceMotion ? nil : MotionToken.ui) { showMore = false }
            } else {
                withAnimation(reduceMotion ? nil : MotionToken.fade) { controlsVisible.toggle() }
            }
        }
        .sheet(isPresented: $showDanmakuSettings) {
            NavigationStack { DanmakuSettingsView() }
        }
        .animation(reduceMotion ? nil : MotionToken.menu, value: showMore)
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--screenshot-fullscreen-more") {
                showMore = true
            }
            OrientationManager.shared.enterLandscape()
        }
        .onDisappear {
            OrientationManager.shared.exitPortrait()
        }
    }

    // MARK: - 全屏更多菜单

    private var fullscreenMoreMenu: some View {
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
                let cid = currentCID
                DownloadManager.shared.enqueue(video, cid: cid, quality: SettingsStore.shared.downloadQuality)
                flash("已开始下载")
            } label: {
                fsRow(symbol: "arrow.down.circle", title: "下载", detail: SettingsStore.shared.downloadQuality, chevron: false)
            }
            .buttonStyle(.plain)

            Button {
                SettingsStore.shared.subtitleEnabled.toggle()
                flash(SettingsStore.shared.subtitleEnabled ? "字幕已开启" : "字幕已关闭")
            } label: {
                fsRow(symbol: SettingsStore.shared.subtitleEnabled ? "captions.bubble.fill" : "captions.bubble",
                      title: "字幕设置", detail: SettingsStore.shared.subtitleEnabled ? "开" : "关", chevron: false)
            }
            .buttonStyle(.plain)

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
                                isSelected: { $0 == PlayerStore.shared.playerQualityQN }) { qn in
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
        .frame(width: 248)
        .appGlass(.card)
        .accessibilityIdentifier("fullscreen-more-menu")
    }

    @State private var expandedRow: String?

    @ViewBuilder
    private func fsExpandableRow<T: Equatable>(id: String, symbol: String, title: String, detail: String?, options: [(String, T)], isSelected: @escaping (T) -> Bool, onSelect: @escaping (T) -> Void) -> some View {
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
                .background(Color.black.opacity(0.38), in: Circle())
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
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        PlayerStore.shared.position = target
        flash(delta >= 0 ? "快进 \(Int(delta)) 秒" : "快退 \(Int(-delta)) 秒")
    }

    private func flash(_ text: String) {
        notice = text
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            if notice == text { notice = nil }
        }
    }
}
