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
    /// 视觉胶囊上下内收，命中区仍保留 44pt；用于图标按钮胶囊，避免「图标小、胶囊大」
    var insetY: CGFloat = 0
    /// 导航 chrome（顶部 tabs / 底部 Dock）：按玻璃样式补自适应底色与描边，且玻璃只作用于背景，
    /// 内容（按钮、图标、选中印记）保持在玻璃层之上，不被玻璃折射投射。
    var chrome: Bool = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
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

    /// chrome 描边：无玻璃样式必须给轮廓（用户要求），增加对比度时也需要。
    private var needsOutline: Bool {
        colorSchemeContrast == .increased || (chrome && SettingsStore.shared.glassStyle.needsChromeOutline)
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            if SettingsStore.shared.usesGlassMaterial {
                // Reduce Transparency：回退为不透明底色，不再使用 glassEffect；
                // 叠在视频/图片上的控件用深色不透明底，保证白色图标/文字可读。
                content
                    .background {
                        materialShape
                            .fill(onMedia ? Color.black.opacity(0.72) : Color(uiColor: .secondarySystemGroupedBackground))
                            .padding(.vertical, insetY)
                    }
                    .overlay {
                        materialShape
                            .stroke(
                                Color(uiColor: .separator),
                                lineWidth: colorSchemeContrast == .increased ? 1.5 : 0.75
                            )
                            .padding(.vertical, insetY)
                    }
            } else {
                content
                    .background {
                        materialShape
                            .fill(Color(uiColor: .secondarySystemGroupedBackground))
                            .padding(.vertical, insetY)
                    }
                    .overlay {
                        materialShape
                            .stroke(Color(uiColor: .separator), lineWidth: 0.5)
                            .padding(.vertical, insetY)
                    }
            }
        } else if chrome {
            // 导航 chrome：真液态玻璃（有折射/光线变化）+ 按样式区分的自适应底色。
            // 玻璃只画在背景 shape 上；内容用 compositingGroup 隔离，避免 luminosity 冲淡图标。
            // 四种样式差异：clear 最透、regular 中等、tinted 染色、identity 无玻璃仅描边。
            content
                .compositingGroup()
                .background {
                    materialShape
                        .fill(SettingsStore.shared.glassStyle.chromeFill(isDark: colorScheme == .dark))
                        .glassEffect(SettingsStore.shared.glassStyle.chromeGlass(accent: SettingsStore.shared.accent.color), in: materialShape)
                        .padding(.vertical, insetY)
                }
                .overlay {
                    materialShape
                        .stroke(Color(uiColor: .separator), lineWidth: colorSchemeContrast == .increased ? 1.5 : 0.5)
                        .padding(.vertical, insetY)
                }
        } else {
            content
                .background {
                    materialShape
                        .fill(onMedia ? Color.black.opacity(0.32) : Color.clear)
                        // 媒体上的控件用中性 clear 玻璃，不受主题色染色（避免播放器控件被染成粉色），
                        // 同时保留亮媒体上的折射与可读性；非媒体控件跟随用户的玻璃样式设置。
                        .glassEffect(onMedia ? Glass.clear.interactive(true) : SettingsStore.shared.currentGlass(), in: materialShape)
                        .padding(.vertical, insetY)
                }
                .overlay {
                    if needsOutline {
                        materialShape
                            .stroke(Color(uiColor: .separator), lineWidth: colorSchemeContrast == .increased ? 1.5 : 0.5)
                            .padding(.vertical, insetY)
                    }
                }
        }
    }
}

extension View {
    /// 全 App 统一的液态玻璃入口，跟随设置里的玻璃样式与主题色实时变化；
    /// Reduce Transparency 时回退为系统不透明底色。
    /// insetY：只内收视觉胶囊高度，命中区不变。
    /// chrome：导航 chrome 专用，按样式补自适应底色与描边。
    func appGlass(_ shape: GlassShape = .capsule, onMedia: Bool = false, insetY: CGFloat = 0, chrome: Bool = false) -> some View {
        modifier(AppGlassModifier(shape: shape, onMedia: onMedia, insetY: insetY, chrome: chrome))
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
            .scaleEffect(reduceMotion ? 1 : (isPressed ? 0.95 : 1))
            .opacity(isPressed ? 0.88 : 1)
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
    @Environment(\.colorScheme) private var colorScheme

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
                        // 深色模式沿用分组底纹约 0.10 的规范，避免卡片发白
                        shape.fill(Color(uiColor: .systemBackground).opacity(colorScheme == .dark ? 0.10 : 0.42))
                        shape.glassEffect(Glass.regular, in: shape)
                        // 深色下玻璃会提亮采样内容，额外压暗保证与系统深色卡片一致
                        if colorScheme == .dark {
                            shape.fill(Color.black.opacity(0.36))
                        } else {
                            // 浅色下玻璃材质偏灰，叠一层白提亮，卡片保持干净通透
                            shape.fill(Color.white.opacity(0.30))
                        }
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
                            .foregroundStyle(selection == item ? SettingsStore.shared.accent.color : .secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background {
                                if selection == item {
                                    if reduceMotion {
                                        Capsule()
                                            .fill(SelectionToken.fill(SettingsStore.shared.accent.fillColor))
                                    } else {
                                        Capsule()
                                            .fill(SelectionToken.fill(SettingsStore.shared.accent.fillColor))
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
    /// 点击是否进入全屏看图（视频卡片封面由外层 NavigationLink 处理，故默认关闭）
    var tapToZoom: Bool = false
    @State private var image: UIImage?

    init(url: String, cornerRadius: CGFloat = 12, expand: Bool = true, tapToZoom: Bool = false) {
        self.url = url
        self.cornerRadius = cornerRadius
        self.expand = expand
        self.tapToZoom = tapToZoom
        // 已预取/缓存过的图片首帧直接显示，不闪占位图
        _image = State(initialValue: RemoteImageLoader.shared.cachedImage(for: url))
    }

    var body: some View {
        Group {
            if tapToZoom {
                // 仅全屏看图场景才附加点击手势；默认不拦截外层 NavigationLink 的点击
                cover
                    .onTapGesture {
                        if !url.isEmpty { ImageLightboxState.shared.present(url: url) }
                    }
            } else {
                cover
            }
        }
        .task(id: url) {
            if let cached = RemoteImageLoader.shared.cachedImage(for: url) {
                image = cached
                return
            }
            image = nil
            image = await RemoteImageLoader.shared.image(for: url)
        }
    }

    private var cover: some View {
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
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var placeholder: some View {
        // 文章规范：无图时用中性系统填充，不铺彩色渐变或装饰性光晕
        ZStack {
            Color(uiColor: .secondarySystemFill)
            Image(systemName: "play.rectangle")
                .font(.title3)
                .foregroundStyle(.secondary)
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

    init(url: String, size: CGFloat, symbol: String = "person.crop.circle.fill") {
        self.url = url
        self.size = size
        self.symbol = symbol
        _image = State(initialValue: RemoteImageLoader.shared.cachedImage(for: url))
    }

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
            if let cached = RemoteImageLoader.shared.cachedImage(for: url) {
                image = cached
                return
            }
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

/// 用户等级徽标：LV0–LV6，颜色随等级由浅到深，LV6 为 B 站粉 #FB7299；大会员在右侧显示「大」标识。
struct LevelBadge: View {
    let level: Int
    var isVip: Bool = false

    /// 等级配色：LV0 中性灰，LV1→LV5 由浅粉逐级加深，LV6 为 B 站粉 #FB7299（不要太扎眼但要能分辨）
    static func tint(for level: Int) -> Color {
        switch max(0, min(level, 6)) {
        case 0: return Color(red: 0.62, green: 0.62, blue: 0.67)   // #9E9EAB
        case 1: return Color(red: 0.80, green: 0.68, blue: 0.73)   // #CCADBA
        case 2: return Color(red: 0.84, green: 0.62, blue: 0.70)   // #D69EB3
        case 3: return Color(red: 0.88, green: 0.57, blue: 0.66)   // #E091A8
        case 4: return Color(red: 0.92, green: 0.52, blue: 0.63)   // #EB84A1
        case 5: return Color(red: 0.95, green: 0.49, blue: 0.61)   // #F27D9C
        default: return Color(red: 0.984, green: 0.447, blue: 0.600) // #FB7299 B 站粉
        }
    }

    var body: some View {
        let lv = max(0, level)
        let tint = Self.tint(for: lv)
        HStack(spacing: 3) {
            Text("LV\(lv)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .background(tint.opacity(lv >= 6 ? 0.20 : 0.14), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            if isVip {
                Text("大")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 16, height: 16)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 1.0, green: 0.56, blue: 0.72), Color(red: 0.984, green: 0.447, blue: 0.600)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                    )
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isVip ? "等级 LV\(lv)，大会员" : "等级 LV\(lv)")
        .accessibilityIdentifier("user-level-badge")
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
