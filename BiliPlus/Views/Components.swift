import SwiftUI
import UIKit

enum GlassShape {
    case capsule
    case rounded
    case circle
}

extension View {
    /// 全 App 统一的液态玻璃入口，跟随设置里的玻璃样式与主题色实时变化
    @ViewBuilder
    func appGlass(_ shape: GlassShape = .capsule) -> some View {
        switch shape {
        case .capsule:
            self.glassEffect(SettingsStore.shared.currentGlass(), in: Capsule())
        case .rounded:
            self.glassEffect(
                SettingsStore.shared.currentGlass(),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
        case .circle:
            self.glassEffect(SettingsStore.shared.currentGlass(), in: Circle())
        }
    }
}

/// 按下去立刻有反馈的按钮样式：轻微缩放 + 弹簧回弹（遵循 Apple 流体交互原则）
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.8), value: configuration.isPressed)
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

    var body: some View {
        content
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.04), radius: 10, x: 0, y: 2)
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

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(items) { item in
                    Button {
                        if SettingsStore.shared.vibrationFeedback {
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            selection = item
                        }
                    } label: {
                        Text(label(item))
                            .font(.subheadline.weight(selection == item ? .semibold : .regular))
                            .foregroundStyle(selection == item ? SettingsStore.shared.accent.color : .secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background {
                                if selection == item {
                                    Capsule()
                                        .fill(SettingsStore.shared.accent.color.opacity(0.13))
                                        .matchedGeometryEffect(id: "segment", in: namespace)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 4)
        }
        .scrollClipDisabled()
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
