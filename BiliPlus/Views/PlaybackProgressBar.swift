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
    /// 高能进度条看点片段：无数据时为空，波形底部紧贴轨道上沿，不伪造数据
    var viewPoints: [ViewPoint] = []
    var waveIdentifier: String = "viewpoint-wave"
    var controlHeight: CGFloat = 30
    /// 进度条画面预览上下文（详情页/全屏播放器传入；本地离线文件或缺少 id 时为 nil，不请求不显示）
    var previewContext: SeekPreviewContext? = nil
    let onScrub: (Double) -> Void
    let onCommit: (Double) -> Void

    @State private var dragging = false
    @State private var dragValue: Double = 0
    /// 点击/拖动进度条时的预览时间与手指横坐标（轨道坐标系），松手即清空
    @State private var previewTime: Double?
    @State private var previewFingerX: CGFloat = 0
    private static let previewGap: CGFloat = 18
    private let waveHeight: CGFloat = 13
    private static let wavePreviewGap: CGFloat = 10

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
            let hasWave = !viewPoints.isEmpty
            let trackCenterY = extraTop + controlHeight / 2
            let trackTop = trackCenterY - height / 2
            let waveBottom = trackTop
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackColor)
                    .frame(height: height)
                    .position(x: width / 2, y: trackCenterY)
                Capsule()
                    .fill(fillColor)
                    .frame(width: width * progress, height: height)
                    // 填充从左缘按已播放比例增长，而不是以轨道中心为锚点居中
                    .position(x: width * progress / 2, y: trackCenterY)
                if duration > 0 {
                    ForEach(sponsorSegments, id: \.self) { segment in
                        let start = CGFloat(min(max(segment.start / duration, 0), 1)) * width
                        let end = CGFloat(min(max(segment.end / duration, 0), 1)) * width
                        let segmentWidth = max(end - start, 2)
                        Capsule()
                            .fill(Self.sponsorColor(for: segment.category))
                            .frame(width: segmentWidth, height: height + 1.5)
                            .position(x: start + segmentWidth / 2, y: trackCenterY)
                    }
                }
                if hasWave {
                    ViewPointWave(points: viewPoints, duration: duration)
                        .frame(width: width, height: waveHeight)
                        .position(x: width / 2, y: waveBottom - waveHeight / 2)
                        .allowsHitTesting(false)
                        .accessibilityIdentifier(waveIdentifier)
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
                        updatePreview(time: target, fingerX: value.location.x, barWidth: width)
                    }
                    .onEnded { value in
                        let ratio = min(max(value.location.x / width, 0), 1)
                        let target = Double(ratio) * max(duration, 0)
                        dragValue = target
                        dragging = false
                        previewTime = nil
                        onCommit(target)
                    }
            )
            .overlay(alignment: .topLeading) {
                previewOverlay(barWidth: width, waveTop: hasWave ? waveBottom - waveHeight : 0)
            }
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
        .frame(height: controlHeight + extraTop)
    }

    /// 有高能波峰时只在顶部补足容纳空间，让波峰底部紧贴轨道上沿而不需要父级额外留空。
    private var extraTop: CGFloat {
        guard !viewPoints.isEmpty else { return 0 }
        return max(0, waveHeight + 2 - (controlHeight / 2 - height / 2))
    }

    // MARK: - 画面预览（跟随手指，位于进度条上方，不参与命中测试）

    private func updatePreview(time: Double, fingerX: CGFloat, barWidth: CGFloat) {
        guard let context = previewContext, duration > 0 else {
            previewTime = nil
            return
        }
        previewTime = time
        previewFingerX = min(max(fingerX, 0), barWidth)
        SeekPreviewStore.shared.requestMetadata(bvid: context.bvid, cid: context.cid)
    }

    @ViewBuilder
    private func previewOverlay(barWidth: CGFloat, waveTop: CGFloat) -> some View {
        if let previewTime, let context = previewContext {
            let store = SeekPreviewStore.shared
            if !store.isUnavailable(cid: context.cid) {
                let bubbleSize = previewBubbleSize(context: context, barWidth: barWidth, store: store)
                // 有高能波峰时气泡整体上移到波峰上方，不与波形重叠；无波峰维持原间距
                let gap = waveTop > 0 ? Self.wavePreviewGap : Self.previewGap
                SeekPreviewBubble(time: previewTime, context: context, size: bubbleSize)
                    .frame(width: bubbleSize.width, height: bubbleSize.height)
                    .offset(
                        x: previewCenterX(bubbleWidth: bubbleSize.width, barWidth: barWidth, fingerX: previewFingerX) - bubbleSize.width / 2,
                        y: waveTop - bubbleSize.height - gap
                    )
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
    }

    /// 缩略图尺寸：高度取播放器给定的上限，宽度按接口画面宽高比计算；超过轨道可用宽度时等比缩小。
    /// 元数据未就绪时只给加载时间胶囊一个 92×32pt 的位置，不占位假画面。
    private func previewBubbleSize(context: SeekPreviewContext, barWidth: CGFloat, store: SeekPreviewStore) -> CGSize {
        guard let data = store.metadata(for: context.cid) else {
            return CGSize(width: 92, height: 32)
        }
        let aspect = min(max(data.aspect, 0.45), 2.6)
        var height = max(context.preferredHeight, 32)
        var width = height * aspect
        let maxWidth = max(barWidth - 12, 64)
        if width > maxWidth {
            width = maxWidth
            height = width / aspect
        }
        return CGSize(width: width, height: height)
    }

    /// 气泡水平中心跟随手指，并夹在轨道宽度内（左右各留 4pt），避免超出播放器左右边界。
    private func previewCenterX(bubbleWidth: CGFloat, barWidth: CGFloat, fingerX: CGFloat) -> CGFloat {
        let margin: CGFloat = 4
        let half = bubbleWidth / 2
        let minX = min(margin + half, barWidth / 2)
        let maxX = max(barWidth - margin - half, barWidth / 2)
        return min(max(fingerX, minX), maxX)
    }
}
