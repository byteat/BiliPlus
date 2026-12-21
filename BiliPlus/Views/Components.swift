import SwiftUI
import UIKit

enum GlassShape {
    case capsule
    case rounded
    case card
    case circle
}

private struct AppGlassModifier: ViewModifier {
    let shape: GlassShape
    var onMedia: Bool = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    private var materialShape: AnyShape {
        switch shape {
        case .capsule:
            return AnyShape(Capsule())
        case .rounded:
            return AnyShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        case .card:
            return AnyShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        case .circle:
            return AnyShape(Circle())
        }
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            if SettingsStore.shared.usesGlassMaterial {
                // Reduce Transparency：回退为不透明底色，不再使用 glassEffect；
                // 叠在视频/图片上的控件用深色不透明底，保证白色图标/文字可读。
                content
                    .background(
                        onMedia ? AnyShapeStyle(Color.black.opacity(0.72)) : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)),
                        in: materialShape
                    )
                    .overlay(
                        materialShape.stroke(
                            Color(uiColor: .separator),
                            lineWidth: colorSchemeContrast == .increased ? 1.5 : 0.75
                        )
                    )
            } else {
                content
            }
        } else {
            content
                .glassEffect(SettingsStore.shared.currentGlass(), in: materialShape)
                .overlay {
                    if colorSchemeContrast == .increased {
                        materialShape.stroke(Color(uiColor: .separator), lineWidth: 1)
                    }
                }
        }
    }
}

extension View {
    /// 全 App 统一的液态玻璃入口，跟随设置里的玻璃样式与主题色实时变化；
    /// Reduce Transparency 时回退为系统不透明底色。
    func appGlass(_ shape: GlassShape = .capsule, onMedia: Bool = false) -> some View {
        modifier(AppGlassModifier(shape: shape, onMedia: onMedia))
    }
}

/// 按下去立刻有反馈的按钮样式：默认阻尼 1.0 的短弹簧，只做 scale(0.97) 与轻微透明度变化；
/// Reduce Motion 开启时取消缩放，只保留透明度反馈。
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableButtonBody(isPressed: configuration.isPressed) {
            configuration.label
        }
    }
}

private struct PressableButtonBody<Content: View>: View {
    let isPressed: Bool
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content()
            .scaleEffect(reduceMotion ? 1 : (isPressed ? 0.97 : 1))
            .opacity(isPressed ? 0.9 : 1)
            .animation(reduceMotion ? MotionToken.fade : MotionToken.press, value: isPressed)
    }
}

/// 内容卡片：遵循 HIG，把 Liquid Glass 留给导航与控件层；内容使用系统分组卡片保证可读性。
struct GlassCard<Content: View>: View {
    let cornerRadius: CGFloat
    let content: Content

    init(cornerRadius: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                if reduceTransparency {
                    // Reduce Transparency：不透明系统底色，保证文字可读
                    shape.fill(Color(uiColor: .secondarySystemGroupedBackground))
                } else {
                    // 阶段 6：全 App 卡片统一真液态玻璃；半透明 tint 保证深浅色文字可读
                    ZStack {
                        shape.fill(Color(uiColor: .systemBackground).opacity(0.42))
                        shape.glassEffect(Glass.regular, in: shape)
                    }
                }
            }
            .overlay(
                shape.stroke(
                    Color(uiColor: .separator),
                    lineWidth: colorSchemeContrast == .increased ? 1.5 : 0.5
                )
            )
            .shadow(color: .black.opacity(colorSchemeContrast == .increased ? 0 : 0.04), radius: 10, x: 0, y: 2)
    }
}

/// 真正的液态玻璃面板，仅用于导航/浮动控件等场景。
struct LiquidGlassPanel<Content: View>: View {
    let shape: GlassShape
    let content: Content

    init(shape: GlassShape = .capsule, @ViewBuilder content: () -> Content) {
        self.shape = shape
        self.content = content()
    }

    var body: some View {
        content.appGlass(shape)
    }
}

/// 干净的分段切换（PiliPlus 风格）：选中淡品牌色胶囊，不使用玻璃滥用。
struct SegmentedPills<T: Hashable & Identifiable>: View {
    let items: [T]
    let label: (T) -> String
    @Binding var selection: T

    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(items) { item in
                    Button {
                        withAnimation(reduceMotion ? nil : MotionToken.selection) {
                            selection = item
                        }
                    } label: {
                        Text(label(item))
                            .font(.subheadline.weight(selection == item ? .semibold : .regular))
                            .foregroundStyle(selection == item ? .primary : .secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background {
                                if selection == item {
                                    if reduceMotion {
                                        Capsule()
                                            .fill(SettingsStore.shared.accent.fillColor.opacity(0.16))
                                    } else {
                                        Capsule()
                                            .fill(SettingsStore.shared.accent.fillColor.opacity(0.16))
                                            .matchedGeometryEffect(id: "segment", in: namespace)
                                    }
                                }
                            }
                            .frame(minHeight: 44)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == item ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4)
        }
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: selection) { _, _ in
            SettingsStore.shared.vibrationFeedback
        }
    }
}

struct CoverImage: View {
    let url: String
    var cornerRadius: CGFloat = 12
    /// 是否让内部占满可用空间；沉浸式大图卡片传 false，避免与 aspectRatio 冲突导致裁切
    var expand: Bool = true
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder
            }
        }
        .modifier(CoverFrame(expand: expand))
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .clipped()
        .task(id: url) {
            image = nil
            image = await RemoteImageLoader.shared.image(for: url)
        }
    }

    private var placeholder: some View {
        let seed = abs(url.unicodeScalars.reduce(0) { $0 + Int($1.value) })
        let palettes: [[Color]] = [
            [.blue.opacity(0.75), .indigo.opacity(0.55)],
            [.purple.opacity(0.7), .pink.opacity(0.45)],
            [.teal.opacity(0.7), .blue.opacity(0.5)],
            [.orange.opacity(0.65), .pink.opacity(0.45)],
        ]
        let colors = palettes[seed % palettes.count]
        return ZStack {
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "play.rectangle.fill")
                .font(.title2)
                .foregroundStyle(.white.opacity(0.85))
                .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
        }
    }
}

private struct CoverFrame: ViewModifier {
    let expand: Bool
    func body(content: Content) -> some View {
        if expand {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            content
        }
    }
}

struct AsyncAvatar: View {
    let url: String
    let size: CGFloat
    var symbol: String = "person.crop.circle.fill"
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .clipped()
        .task(id: url) {
            image = nil
            image = await RemoteImageLoader.shared.image(for: url)
        }
    }

    private var fallback: some View {
        ZStack {
            SettingsStore.shared.accent.color.opacity(0.25)
            Image(systemName: symbol).foregroundStyle(SettingsStore.shared.accent.color)
        }
        .frame(width: size, height: size)
    }
}

struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 38)).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(message).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: .infinity)
    }
}

struct PillLabel: View {
    let text: String
    let symbol: String?

    init(_ text: String, symbol: String? = nil) {
        self.text = text
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol) }
            Text(text)
        }
        .font(.caption2.weight(.medium))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
    }
}

/// 阶段 6：顶部最右侧搜索按钮（底栏搜索钮移除后，各主 tab 通用入口）
struct TopSearchButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: 40, height: 40)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .hitArea44()
        .appGlass(.circle)
        .accessibilityLabel("搜索")
        .accessibilityIdentifier("top-search-button")
    }
}
