import SwiftUI

/// 详情页玻璃卡片（阶段 6 用户新要求）：
/// - 卡片使用真正的 Liquid Glass 材质，背后可见视频封面背景图；
/// - 背景图透出程度由 `detailCardGlassOpacity` 调节（0 更不透明、1 更透），可逆可测；
/// - Reduce Transparency 时降级为系统不透明底色，避免文字不可读；
/// - 这是用户明确要求「详情页卡片采用玻璃」的例外场景，仅用于详情页，不影响其它内容卡片。
struct DetailGlassCard<Content: View>: View {
    let cornerRadius: CGFloat
    let content: Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    init(cornerRadius: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let transparency = SettingsStore.shared.detailCardGlassOpacity
        content
            .background {
                DetailGlassBackground(shape: AnyShape(shape))
            }
            .overlay {
                shape.stroke(
                    Color(uiColor: .separator),
                    lineWidth: colorSchemeContrast == .increased ? 1.5 : 0.5
                )
            }
    }
}

/// 详情卡片与详情/评论胶囊共用的玻璃背景：保证两者底色、材质、透出程度完全一致。
struct DetailGlassBackground: View {
    let shape: AnyShape
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            shape.fill(Color(uiColor: .secondarySystemGroupedBackground))
        } else {
            ZStack {
                // 可调遮挡层：transparency 越高越透，背后封面图透出越多（与卡片共用同一设置项）
                shape.fill(Color(uiColor: .systemBackground).opacity(1 - SettingsStore.shared.detailCardGlassOpacity))
                // 真正的玻璃材质层，采样其下方的封面图
                shape.glassEffect(Glass.regular, in: shape)
            }
        }
    }
}
