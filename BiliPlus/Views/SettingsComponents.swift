import SwiftUI

// MARK: - 设置页通用组件

func colorFromHex(_ hex: String) -> Color {
    let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    var value: UInt64 = 0
    Scanner(string: cleaned).scanHexInt64(&value)
    return Color(
        .sRGB,
        red: Double((value >> 16) & 0xFF) / 255,
        green: Double((value >> 8) & 0xFF) / 255,
        blue: Double(value & 0xFF) / 255,
        opacity: 1
    )
}

@MainActor
func settingsBinding<T>(_ keyPath: ReferenceWritableKeyPath<SettingsStore, T>) -> Binding<T> {
    Binding(
        get: { SettingsStore.shared[keyPath: keyPath] },
        set: { SettingsStore.shared[keyPath: keyPath] = $0 }
    )
}

struct SettingsIconBadge: View {
    let symbol: String
    let tint: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(tint.gradient)
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: 29, height: 29)
    }
}

struct SettingsLinkRow<Destination: View>: View {
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    let symbol: String
    var tint: Color = SettingsStore.shared.accent.color
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                SettingsIconBadge(symbol: symbol, tint: tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .foregroundStyle(.primary)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                if let value, !value.isEmpty {
                    Text(value)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct SettingsFooterText: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
    }
}

struct SettingsGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        VStack(spacing: 0) {
            content()
        }
        .background {
            // 与 GlassCard 同一玻璃材质（半透明底 + Glass.regular + 浅色白提亮 / 深色压暗）
            GlassCardSurface(shape: shape)
        }
        .appSurfaceBorder(cornerRadius: 14)
    }
}

struct RowDivider: View {
    var body: some View {
        Divider().padding(.leading, 54)
    }
}

struct PlainToggleRow: View {
    let title: String
    var subtitle: String? = nil
    let isOn: Binding<Bool>

    var body: some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .tint(SettingsStore.shared.accent.color)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

struct PlainChoiceRow: View {
    let title: String
    var subtitle: String? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body).foregroundStyle(.primary)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct PlainPickerRow<Value: Hashable>: View {
    let title: String
    var subtitle: String? = nil
    let options: [(label: String, value: Value)]
    let selection: Binding<Value>
    var badgeFor: ((Value) -> Bool)? = nil

    /// 自绘选择弹窗：系统 Menu 会把对勾画在文字前面、宽度固定偏宽且右侧大片留白，
    /// 无法满足「对勾在文字之后、弹窗按文字收紧」的要求，这里改用锚定在选择胶囊上的 popover。
    @State private var showOptions = false

    private var selectedOption: (label: String, value: Value)? {
        options.first { $0.value == selection.wrappedValue }
    }

    /// 选中值不在当前选项里时直接回显原值（如清晰度列表尚未加载完成），胶囊不留空
    private var selectedLabel: String {
        if let selectedOption { return selectedOption.label }
        if let raw = selection.wrappedValue as? String { return raw }
        return ""
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            Button {
                showOptions = true
            } label: {
                // 选择胶囊：视觉高度约 30pt（字号 15 + 上下 6pt + 微高光描边），外层保留 44pt 命中区；
                // 文字左侧 18pt、右侧 11pt：文字略向右移，展开提示符靠近文字且不贴右缘，长文案单行缩放不溢出。
                HStack(spacing: 5) {
                    Text(selectedLabel)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if let badgeFor, let selected = selectedOption, badgeFor(selected.value) {
                        VipBigBadge(size: 15)
                    }
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.leading, 18)
                .padding(.trailing, 11)
                .padding(.vertical, 6)
                .glassBadge(.capsule)
                .frame(minWidth: 88, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // 按钮会继承根部 .tint(accent)，这里锁回主色保证胶囊文字清晰可读
            .tint(.primary)
            .layoutPriority(1)
            .accessibilityLabel(title)
            .accessibilityValue(selectedLabel)
            .accessibilityIdentifier("picker-\(title)")
            .popover(isPresented: $showOptions, attachmentAnchor: .point(.bottomTrailing), arrowEdge: .top) {
                optionList
                    .presentationCompactAdaptation(.popover)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    /// 弹窗内容：宽度按最长选项文字收紧（含选中对勾），对勾放在文字之后，选中行只变强调色不加底色。
    private var optionList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let isSelected = option.value == selection.wrappedValue
                Button {
                    selection.wrappedValue = option.value
                    showOptions = false
                } label: {
                    HStack(spacing: 6) {
                        Text(option.label)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if let badgeFor, badgeFor(option.value) {
                            VipBigBadge(size: 14)
                        }
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(SettingsStore.shared.accent.color)
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 38)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("picker-option-\(option.label)")
            }
        }
        .padding(.vertical, 6)
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct PlainSliderRow: View {
    let title: String
    let value: Binding<Double>
    let range: ClosedRange<Double>
    var step: Double = 0.1
    var identifier: String? = nil
    var valueText: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.body)
                Spacer()
                Text(valueText(value.wrappedValue))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Slider(value: value, in: range, step: step)
                .tint(SettingsStore.shared.accent.color)
                .accessibilityLabel(title)
                .accessibilityIdentifier(identifier ?? title)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

struct PlainStepperRow: View {
    let title: String
    var subtitle: String? = nil
    let value: Binding<Int>
    let range: ClosedRange<Int>

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Stepper("\(value.wrappedValue)", value: value, in: range)
                .labelsHidden()
            Text("\(value.wrappedValue)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(minWidth: 34, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

struct SettingsPageScaffold<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .background(WallpaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        // 设置二三级页面（含 NavigationLink 闭包推入与 Sheet 内）统一支持左缘右滑返回
        .edgeSwipeBack()
    }
}
