import SwiftUI
import UIKit
import AVFoundation

/// 横屏/全屏播放器：复用同一个 AVPlayer，支持弹幕与进度拖动。
struct FullscreenPlayerView: View {
    let player: AVPlayer
    let video: Video
    let danmakuItems: [DanmakuItem]
    let subtitleLines: [SubtitleLine]

    @Environment(\.dismiss) private var dismiss
    @State private var layer: AVPlayerLayer = {
        let layer = AVPlayerLayer()
        layer.videoGravity = .resizeAspect
        layer.backgroundColor = UIColor.black.cgColor
        return layer
    }()
    @State private var showControls = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            FullscreenLayerHost(layer: layer)
                .ignoresSafeArea()

            if SettingsStore.shared.danmakuEnabled && PlayerStore.shared.showDanmaku {
                DanmakuOverlay(items: danmakuItems)
                    .ignoresSafeArea()
            }

            if SettingsStore.shared.subtitleEnabled, !subtitleLines.isEmpty {
                VStack {
                    Spacer()
                    SubtitleOverlay(lines: subtitleLines, position: PlayerStore.shared.position)
                        .padding(.bottom, 90)
                        .padding(.horizontal, 40)
                }
            }

            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { showControls.toggle() }
                }
                .onTapGesture(count: 2) {
                    seek(by: 10)
                }

            if showControls {
                controls
                    .transition(.opacity)
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            layer.player = player
        }
        .onDisappear {
            layer.player = nil
        }
    }

    private var controls: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .appGlass(.circle)
                        .hitArea44()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("退出全屏")

                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Button {
                    PlayerStore.shared.showDanmaku.toggle()
                } label: {
                    Image(systemName: PlayerStore.shared.showDanmaku
                          ? "bubble.left.and.bubble.right.fill"
                          : "bubble.left.and.bubble.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .appGlass(.circle)
                        .hitArea44()
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            Spacer()

            HStack(spacing: 10) {
                Button {
                    PlayerStore.shared.toggle()
                } label: {
                    Image(systemName: PlayerStore.shared.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .hitArea44()
                }
                .buttonStyle(.plain)

                Text(timeText(Int(PlayerStore.shared.position)))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 44, alignment: .leading)

                PlayerScrubber(
                    position: PlayerStore.shared.position,
                    duration: max(PlayerStore.shared.duration, 1),
                    accent: SettingsStore.shared.accent.color
                ) { seconds in
                    PlayerStore.shared.seek(to: seconds)
                    player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
                }
                .frame(height: 28)

                Text(timeText(Int(PlayerStore.shared.duration)))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 48, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.black.opacity(0.4), in: Capsule())
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .background(
            LinearGradient(
                colors: [.black.opacity(0.5), .clear, .black.opacity(0.5)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
        )
    }

    private func seek(by delta: Double) {
        let current = player.currentTime().seconds.isFinite ? player.currentTime().seconds : PlayerStore.shared.position
        let target = min(max(current + delta, 0), max(PlayerStore.shared.duration, 0))
        _ = player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        PlayerStore.shared.position = target
    }
}

private struct FullscreenLayerHost: UIViewRepresentable {
    let layer: AVPlayerLayer

    func makeUIView(context: Context) -> FullscreenHostView {
        let view = FullscreenHostView()
        view.attach(layer)
        return view
    }

    func updateUIView(_ uiView: FullscreenHostView, context: Context) {
        uiView.attach(layer)
    }
}

private final class FullscreenHostView: UIView {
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
