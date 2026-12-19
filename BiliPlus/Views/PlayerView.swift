import SwiftUI
import UIKit
import AVFoundation
import AVKit

/// 播放器：UIViewRepresentable 封装 AVPlayerLayer，状态统一由 PlayerStore.shared 驱动
struct PlayerView: View {
    @State private var player = AVPlayer()
    @State private var playerLayer: AVPlayerLayer = {
        let layer = AVPlayerLayer()
        layer.videoGravity = .resizeAspect
        layer.backgroundColor = UIColor.black.cgColor
        return layer
    }()
    @State private var timeObserver: Any?
    @State private var pipController: AVPictureInPictureController?
    @State private var showControls = true
    @State private var speedLocked = false
    @State private var longPressActive = false
    @State private var fill = true
    @State private var lastVolumeDrag: CGFloat = 0
    @State private var lastProgressSave: Date = .distantPast

    /// 公开可播的示例视频；无网络时封面占位仍然可见
    private let sampleURL = "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4"

    var body: some View {
        ZStack {
            PlayerLayerHost(layer: playerLayer)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay {
                    if let video = PlayerStore.shared.current {
                        CoverImage(url: video.coverURL, cornerRadius: 0)
                            .opacity(PlayerStore.shared.isPlaying ? 0 : 0.35)
                    }
                }

            if SettingsStore.shared.swipeVolume {
                volumeSwipeArea
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            }

            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation { showControls.toggle() }
                }

            if showControls {
                controls
                    .transition(.opacity)
            }
        }
        .clipped()
        .onAppear { setupPlayer() }
        .onDisappear {
            PlayerStore.shared.saveProgress()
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
        .onChange(of: PlayerStore.shared.pipRequested) { _, requested in
            if requested {
                // 进入画中画前先落盘当前进度
                PlayerStore.shared.saveProgress()
                if let pipController, !pipController.isPictureInPictureActive {
                    pipController.startPictureInPicture()
                }
                PlayerStore.shared.pipRequested = false
            } else {
                // 从画中画恢复：回跳到已保存的进度，而不是从头播放
                restoreProgressAfterPiP()
            }
        }
        .gesture(
            MagnifyGesture()
                .onEnded { value in
                    withAnimation {
                        fill = value.magnification >= 1
                        playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
                    }
                }
        )
    }

    // MARK: 控制层

    private var controls: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                if SettingsStore.shared.playerMode == .classic,
                   let video = PlayerStore.shared.current {
                    // 经典播放器：标题常驻在控制栏顶部，Mini 模式保持原有状态胶囊
                    Image(systemName: "play.rectangle.fill")
                        .font(.caption2)
                    Text(video.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                } else {
                    PillLabel(PlayerStore.shared.isPlaying ? "播放中" : "已暂停",
                              symbol: PlayerStore.shared.isPlaying ? "play.fill" : "pause.fill")
                    Spacer()
                }
                if SettingsStore.shared.swipeVolume {
                    PillLabel("音量 \(Int(PlayerStore.shared.volume * 100))%",
                              symbol: "speaker.wave.2.fill")
                }
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    PlayerStore.shared.toggle()
                } label: {
                    Image(systemName: PlayerStore.shared.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .frame(width: 30)
                }
                .buttonStyle(.plain)

                Text(timeText(Int(PlayerStore.shared.position)))
                    .font(.caption2)
                    .monospacedDigit()

                Slider(value: progressBinding, in: 0...max(PlayerStore.shared.duration, 1))
                    .tint(SettingsStore.shared.accent.color)

                Text(timeText(Int(PlayerStore.shared.duration)))
                    .font(.caption2)
                    .monospacedDigit()

                speedButton

                Button {
                    PlayerStore.shared.pipRequested = true
                } label: {
                    Image(systemName: "rectangle.on.rectangle.angled")
                        .font(.subheadline)
                        .frame(width: 28)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .appGlass(.capsule)
        }
        .padding(10)
        .foregroundStyle(.white)
    }

    /// 长按 2 倍速；上滑锁定、下滑恢复（官网 1069）
    private var speedButton: some View {
        Button {
            if !longPressActive {
                PlayerStore.shared.speed = PlayerStore.shared.speed == 2.0 ? 1.0 : 2.0
            }
        } label: {
            VStack(spacing: 0) {
                Text(PlayerStore.shared.speed == 2.0 ? "2x" : "1x")
                    .font(.caption2.weight(.bold))
                if speedLocked {
                    Image(systemName: "lock.fill").font(.system(size: 8))
                }
            }
            .frame(width: 32)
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
    }

    private var volumeSwipeArea: some View {
        Color.clear
            .frame(width: 54)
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

    private var progressBinding: Binding<Double> {
        Binding(
            get: { PlayerStore.shared.position },
            set: { newValue in
                PlayerStore.shared.position = newValue
                player.seek(to: CMTime(seconds: newValue, preferredTimescale: 600))
            }
        )
    }

    // MARK: 播放器生命周期

    /// 画中画恢复 / 重新进入播放器时，从已下载视频的存档位置继续
    private func restoreProgressAfterPiP() {
        guard let video = PlayerStore.shared.current else { return }
        let saved = PlayerStore.shared.resumableSeconds(for: video)
        guard saved > 0 else { return }
        let current = player.currentTime().seconds
        guard abs(current - saved) > 1 else { return }
        player.seek(to: CMTime(seconds: saved, preferredTimescale: 600))
        PlayerStore.shared.position = saved
    }

    private func setupPlayer() {
        if player.currentItem == nil, let url = URL(string: sampleURL) {
            player.replaceCurrentItem(with: AVPlayerItem(url: url))
        }
        if let video = PlayerStore.shared.current {
            let saved = PlayerStore.shared.resumableSeconds(for: video)
            if saved > 0 {
                player.seek(to: CMTime(seconds: saved, preferredTimescale: 600))
                PlayerStore.shared.position = saved
            }
        }
        player.volume = Float(PlayerStore.shared.volume)
        player.rate = PlayerStore.shared.isPlaying ? Float(PlayerStore.shared.speed) : 0

        let interval = CMTime(value: 1, timescale: 4)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
            let seconds = time.seconds
            Task { @MainActor in
                PlayerStore.shared.position = seconds
                // 已下载视频边播边存，避免画中画恢复后从头播放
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
