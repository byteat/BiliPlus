import SwiftUI

/// 无滑块播放进度条：细轨道 + 已播放填充，整条可拖动/点按定位；不绘制圆形滑块。
struct PlaybackProgressBar: View {
    let position: Double
    let duration: Double
    var trackColor: Color = Color.white.opacity(0.28)
    var fillColor: Color = .white
    var height: CGFloat = 3
    let onScrub: (Double) -> Void
    let onCommit: (Double) -> Void

    @State private var dragging = false
    @State private var dragValue: Double = 0

    private var shown: Double { dragging ? dragValue : position }
    private var progress: CGFloat {
        guard duration > 0 else { return 0 }
        return CGFloat(min(max(shown / duration, 0), 1))
    }

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackColor)
                    .frame(height: height)
                Capsule()
                    .fill(fillColor)
                    .frame(width: max(width * progress, 0), height: height)
            }
            // 文章规范：滑块按住时放大成透镜；这里整条进度轨道在拖动时纵向放大，松手弹回
            .scaleEffect(y: dragging ? 1.75 : 1.0, anchor: .center)
            .animation(MotionToken.press, value: dragging)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let ratio = min(max(value.location.x / width, 0), 1)
                        let target = Double(ratio) * max(duration, 0)
                        if !dragging {
                            dragging = true
                        }
                        dragValue = target
                        onScrub(target)
                    }
                    .onEnded { value in
                        let ratio = min(max(value.location.x / width, 0), 1)
                        let target = Double(ratio) * max(duration, 0)
                        dragValue = target
                        dragging = false
                        onCommit(target)
                    }
            )
            .accessibilityElement()
            .accessibilityLabel("播放进度")
            .accessibilityValue("\(timeText(Int(shown))) / \(timeText(Int(duration)))")
            .accessibilityAdjustableAction { direction in
                let step = max(duration * 0.02, 5)
                switch direction {
                case .increment: onCommit(min(shown + step, duration))
                case .decrement: onCommit(max(shown - step, 0))
                @unknown default: break
                }
            }
        }
        .frame(height: 30)
    }
}
