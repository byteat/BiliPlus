import SwiftUI

/// 无滑块播放进度条：细轨道 + 已播放填充，整条可拖动/点按定位；不绘制圆形滑块。
struct PlaybackProgressBar: View {
    let position: Double
    let duration: Double
    var trackColor: Color = Color.white.opacity(0.28)
    var fillColor: Color = .white
    var height: CGFloat = 3
    /// 空降助手片段标记：按类别用不同颜色在轨道上标出时间段
    var sponsorSegments: [SponsorSegment] = []
    let onScrub: (Double) -> Void
    let onCommit: (Double) -> Void

    @State private var dragging = false
    @State private var dragValue: Double = 0

    private var shown: Double { dragging ? dragValue : position }
    private var progress: CGFloat {
        guard duration > 0 else { return 0 }
        return CGFloat(min(max(shown / duration, 0), 1))
    }

    /// 不同跳过类型固定可区分颜色（与空降助手设置项一一对应）
    static func sponsorColor(for category: String) -> Color {
        switch category {
        case "sponsor", "exclusive_access": return .orange
        case "intro": return .blue
        case "outro", "endcards": return .purple
        case "interaction": return .green
        case "recap", "preview": return .cyan
        case "filler", "music_offtopic", "poi_hook": return .yellow
        default: return .pink
        }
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
                if duration > 0 {
                    ForEach(sponsorSegments, id: \.self) { segment in
                        let start = CGFloat(min(max(segment.start / duration, 0), 1)) * width
                        let end = CGFloat(min(max(segment.end / duration, 0), 1)) * width
                        let segmentWidth = max(end - start, 2)
                        Capsule()
                            .fill(Self.sponsorColor(for: segment.category))
                            .frame(width: segmentWidth, height: height + 1.5)
                            .offset(x: start)
                    }
                }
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
