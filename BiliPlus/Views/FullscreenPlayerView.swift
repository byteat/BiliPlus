import SwiftUI
import AVFoundation

/// 全屏播放：复用全局 AVPlayer（不重新解析线路、不丢进度），只提供退出全屏、播放暂停与进度拖动。
struct FullscreenPlayerView: View {
    let video: Video
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isScrubbing = false
    @State private var scrubValue: Double = 0
    @State private var controlsVisible = true

    private var player: AVPlayer { PlayerStore.shared.player }
    private var position: Double { isScrubbing ? scrubValue : PlayerStore.shared.position }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            SystemPlayerView(player: player, allowsPiP: false)
                .ignoresSafeArea()

            if controlsVisible {
                VStack {
                    HStack {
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

                        Spacer()

                        Text(video.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .appGlass(.capsule, onMedia: true)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)

                    Spacer()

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

                    Spacer()

                    HStack(spacing: 10) {
                        Text(timeText(Int(position)))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white)
                        ZStack(alignment: .leading) {
                            Slider(
                                value: Binding(
                                    get: { position },
                                    set: { newValue in
                                        scrubValue = newValue
                                        if !isScrubbing { isScrubbing = true }
                                    }
                                ),
                                in: 0...max(PlayerStore.shared.duration, 1),
                                onEditingChanged: { editing in
                                    if editing {
                                        scrubValue = PlayerStore.shared.position
                                        isScrubbing = true
                                    } else {
                                        let target = scrubValue
                                        isScrubbing = false
                                        _ = player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
                                        PlayerStore.shared.position = target
                                    }
                                }
                            )
                            .tint(.white)
                            .accessibilityLabel("播放进度")
                            // 高能进度条（全屏）：与内联一致按 from/to 比例叠加高亮，不拦截拖动
                            if SettingsStore.shared.showViewPoints, !PlayerStore.shared.playerViewPoints.isEmpty {
                                GeometryReader { geo in
                                    let total = max(PlayerStore.shared.duration, 1)
                                    ForEach(PlayerStore.shared.playerViewPoints) { vp in
                                        let x = geo.size.width * CGFloat(vp.from / total)
                                        let w = max(2, geo.size.width * CGFloat((vp.to - vp.from) / total))
                                        Capsule()
                                            .fill(SettingsStore.shared.accent.color.opacity(0.9))
                                            .frame(width: w, height: 4)
                                            .position(x: x + w / 2, y: geo.size.height / 2 + 8)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .allowsHitTesting(false)
                                .accessibilityIdentifier("viewpoint-highlights-fullscreen")
                            }
                        }
                        Text(timeText(Int(max(PlayerStore.shared.duration - position, 0))))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 48)
                    .appGlass(.capsule, onMedia: true)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onTapGesture {
            withAnimation(reduceMotion ? nil : MotionToken.fade) { controlsVisible.toggle() }
        }
    }
}
