import SwiftUI

/// 设置项选择弹窗的统一呈现状态。
/// 由锚定胶囊提交选项与屏幕坐标，根视图的 `PickerOverlay` 在其附近绘制规整玻璃列表：
/// 不使用系统 `.popover` 的箭头/紧凑形态，避免长列表被拉成窄长气泡或顶出屏幕。
@MainActor
@Observable
final class PickerOverlayStore {
    struct Option: Identifiable {
        let id: Int
        let label: String
        let badge: Bool
        let selected: Bool
    }

    struct Presentation: Identifiable {
        let id = UUID()
        let options: [Option]
        /// 锚定胶囊在窗口坐标系中的 frame（pt）
        let anchor: CGRect
        let onSelect: (Int) -> Void
    }

    static let shared = PickerOverlayStore()
    private(set) var presentation: Presentation?

    func present(options: [Option], anchor: CGRect, onSelect: @escaping (Int) -> Void) {
        presentation = Presentation(options: options, anchor: anchor, onSelect: onSelect)
    }

    func dismiss() {
        presentation = nil
    }
}

/// 根视图挂载的选择弹窗承载层：无箭头、固定 14pt 圆角、按选项文字收紧宽度，
/// 锚点下方空间不足时自动翻到上方，并夹在屏幕安全范围内。
struct PickerOverlay: View {
    @State private var store = PickerOverlayStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let rowHeight: CGFloat = 38

    var body: some View {
        if let p = store.presentation {
            GeometryReader { geo in
                let screen = geo.size
                let contentHeight = CGFloat(p.options.count) * rowHeight + 12
                let intrinsic = p.options.map(Self.estimatedWidth).max() ?? 120
                let width = min(max(p.anchor.width, intrinsic), screen.width - 24)
                let height = min(contentHeight, screen.height - 24)
                let x = min(max(p.anchor.minX, 12), screen.width - width - 12)
                let below = p.anchor.maxY + 6
                let y = below + height <= screen.height - 16
                    ? below
                    : max(12, p.anchor.minY - height - 6)

                ZStack {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { store.dismiss() }

                    VStack(spacing: 0) {
                        ForEach(p.options) { option in
                            Button {
                                p.onSelect(option.id)
                                store.dismiss()
                            } label: {
                                HStack(spacing: 6) {
                                    Text(option.label)
                                        .font(.subheadline)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    if option.badge { VipBigBadge(size: 14) }
                                    if option.selected {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(SettingsStore.shared.accent.color)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .frame(height: rowHeight)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.label)
                            .accessibilityAddTraits(option.selected ? .isSelected : [])
                            .accessibilityIdentifier("picker-option-\(option.label)")
                        }
                    }
                    .padding(.vertical, 6)
                    .frame(width: width, height: height)
                    .background {
                        GlassCardSurface(shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .appSurfaceBorder(cornerRadius: 14)
                    .shadow(color: .black.opacity(0.14), radius: 12, x: 0, y: 4)
                    .position(x: x + width / 2, y: y + height / 2)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .ignoresSafeArea()
            .animation(reduceMotion ? nil : MotionToken.menu, value: p.id)
        }
    }

    /// 选项文字宽度的保守估算：中文按 15pt、ASCII 按 8pt，加左右内边距与对勾/会员徽标位。
    private static func estimatedWidth(_ option: PickerOverlayStore.Option) -> CGFloat {
        let text = option.label.reduce(CGFloat(0)) { $0 + ($1.isASCII ? 8 : 15) }
        return text + (option.badge ? 66 : 52)
    }
}
