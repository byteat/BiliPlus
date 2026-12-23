import SwiftUI
import UIKit

enum GlassShape {
    case capsule
    case rounded
    case card
    case circle

    var anyShape: AnyShape {
        switch self {
        case .capsule: return AnyShape(Capsule())
        case .rounded: return AnyShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        case .card: return AnyShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        case .circle: return AnyShape(Circle())
        }
    }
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
                    ZStack {
                        materialShape
                            .stroke(Color(uiColor: .separator), lineWidth: colorSchemeContrast == .increased ? 1.5 : 0.5)
                        if colorSchemeContrast != .increased {
                            // 液态玻璃高光边：左上亮、右下柔，玻璃边缘有折射感
                            materialShape
                                .stroke(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(colorScheme == .dark ? 0.42 : 0.88),
                                            Color.white.opacity(0.05),
                                            Color.white.opacity(colorScheme == .dark ? 0.10 : 0.32)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 0.9
                                )
                        }
                    }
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
                    ZStack {
                        if needsOutline {
                            materialShape
                                .stroke(Color(uiColor: .separator), lineWidth: colorSchemeContrast == .increased ? 1.5 : 0.5)
                        }
                        if colorSchemeContrast != .increased {
                            // 液态玻璃按钮高光边（平常态）：左上亮、右下柔
                            materialShape
                                .stroke(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(colorScheme == .dark ? 0.40 : 0.85),
                                            Color.white.opacity(0.08),
                                            Color.white.opacity(colorScheme == .dark ? 0.10 : 0.38)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 0.9
                                )
                        }
                    }
                    .padding(.vertical, insetY)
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

// MARK: - 液态玻璃按钮（平常态 / 选中态）

/// 选中态的柔和玻璃胶囊（参考图第一张：选中项为强调色文字/图标 + 一块比页面略暗的柔和玻璃底）。
/// accent 为 nil 时是中性玻璃；传入 accent 时带轻染色（用于独立按钮的激活态，如已点赞/已关注）。
struct RestingGlassPill: View {
    let shape: AnyShape
    var accent: Color? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Group {
            if reduceTransparency {
                shape.fill(accent?.opacity(0.26) ?? Color(uiColor: .secondarySystemGroupedBackground))
            } else {
                ZStack {
                    if let accent {
                        shape.fill(accent.opacity(colorScheme == .dark ? 0.22 : 0.12))
                    }
                    shape.fill(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.22))
                    shape.glassEffect(Glass.regular, in: shape)
                }
                .overlay {
                    ZStack {
                        // 玻璃之上的轻微提亮：选中胶囊比页面略暗的柔和浅底（参考图第一张约暗 8%）
                        shape.fill(Color.white.opacity(colorScheme == .dark ? 0.05 : 0.55))
                        shape.stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.36 : 0.78),
                                    Color.white.opacity(0.06),
                                    (accent ?? Color.white).opacity(colorScheme == .dark ? 0.25 : 0.30)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: contrast == .increased ? 1.5 : 0.8
                        )
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// 点按/长按态的液态玻璃透镜（参考图第二张）：鼓出外层胶囊的高亮镜片。
/// 平常不绘制；仅在按钮被按下时显示，松手回到选中态的柔和玻璃胶囊。
/// 视觉取自参考图：镜片透出并折射下方内容，顶部有一条亮高光，主题色轻染，
/// 边缘一圈白色高光描边，底部带柔和辉光，整体略微鼓出外层胶囊。
struct LiquidGlassLensBackground: View {
    let shape: AnyShape
    var accent: Color = SettingsStore.shared.accent.color

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            if reduceTransparency {
                shape.fill(accent.opacity(0.30))
            } else {
                // 选中态镜片：真玻璃折射下方内容，再叠高亮雾面把底图明显提亮（参考图里透出的底图被提亮约 +40 亮度）
                if colorScheme == .dark {
                    shape.fill(accent.opacity(0.22))
                    shape.glassEffect(Glass.regular.tint(accent.opacity(0.30)).interactive(true), in: shape)
                    shape.fill(Color.white.opacity(0.14))
                } else {
                    shape.fill(accent.opacity(0.04))
                    shape.glassEffect(Glass.regular.interactive(true), in: shape)
                    // 高亮白雾：浅色下镜片比外层胶囊更亮、更接近白色（参考图透镜区接近纯白）
                    shape.fill(Color.white.opacity(0.86))
                }
                // 顶部高光带：镜片上缘更亮，向下过渡到透明
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.26 : 0.64),
                            Color.white.opacity(colorScheme == .dark ? 0.04 : 0.04),
                            Color.white.opacity(0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
        .overlay {
            ZStack {
                // 玻璃之上的提亮白雾：确保镜片在浅色下接近纯白、在深色下比外层胶囊更亮
                shape.fill(Color.white.opacity(reduceTransparency ? 0 : (colorScheme == .dark ? 0.07 : 0.52)))
                // 色散亮边：白 → 粉 → 黄 → 青绿 → 白，模拟液态玻璃透镜边缘的棱镜色散（参考图左缘的粉/桃/黄/青）
                if !reduceTransparency && colorScheme != .dark {
                    shape.stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [
                                Color.white.opacity(0.95),
                                Color(red: 1.0, green: 0.72, blue: 0.84).opacity(0.70),
                                Color(red: 1.0, green: 0.92, blue: 0.66).opacity(0.70),
                                Color(red: 0.72, green: 0.96, blue: 0.86).opacity(0.65),
                                Color(red: 0.70, green: 0.90, blue: 1.0).opacity(0.65),
                                Color.white.opacity(0.95)
                            ]),
                            center: .center,
                            angle: .degrees(-40)
                        ),
                        lineWidth: contrast == .increased ? 1.8 : 1.3
                    )
                }
                shape.stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.98),
                            Color.white.opacity(0.30),
                            accent.opacity(colorScheme == .dark ? 0.55 : 0.30)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: contrast == .increased ? 1.6 : 0.9
                )
            }
        }
        // 透镜下方柔和灰影（参考图选中态透镜下方 lum≈242 的渐隐阴影），深色下用强调色微光
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.16), radius: 12, x: 0, y: 6)
        .shadow(color: accent.opacity(colorScheme == .dark ? 0.36 : 0.14), radius: 8, x: 0, y: 2)
        .allowsHitTesting(false)
    }
}

/// 独立按钮的液态玻璃底：平常态为通透玻璃（带高光描边，内容清晰在玻璃之上）；
/// 选中/激活态换成染色高光镜片，与平常态形成明显区分。
struct LiquidGlassButtonModifier: ViewModifier {
    let shape: GlassShape
    let selected: Bool
    let accent: Color
    let onMedia: Bool
    let insetY: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var s: AnyShape { shape.anyShape }

    private var rim: some View {
        s.stroke(
            LinearGradient(
                colors: selected
                    ? [Color.white.opacity(0.95), Color.white.opacity(0.30), accent.opacity(0.45)]
                    : [Color.white.opacity(colorScheme == .dark ? 0.42 : 0.85), Color.white.opacity(0.10), Color.white.opacity(colorScheme == .dark ? 0.16 : 0.45)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            lineWidth: contrast == .increased ? 1.6 : (selected ? 1.0 : 0.8)
        )
    }

    func body(content: Content) -> some View {
        content
            .background {
                if reduceTransparency {
                    s.fill(
                        selected
                            ? accent.opacity(0.30)
                            : Color(uiColor: onMedia ? .black.withAlphaComponent(0.72) : .secondarySystemGroupedBackground)
                    )
                    .padding(.vertical, insetY)
                } else if selected {
                    RestingGlassPill(shape: s, accent: accent)
                        .padding(.vertical, insetY)
                } else {
                    s.fill(onMedia ? Color.black.opacity(0.32) : Color.clear)
                        .glassEffect(onMedia ? Glass.clear.interactive(true) : SettingsStore.shared.currentGlass(), in: s)
                        .padding(.vertical, insetY)
                }
            }
            .overlay {
                if !selected {
                    if reduceTransparency {
                        s.stroke(Color(uiColor: .separator), lineWidth: contrast == .increased ? 1.5 : 0.75)
                            .padding(.vertical, insetY)
                    } else {
                        rim.padding(.vertical, insetY)
                    }
                }
            }
    }
}

/// 分段胶囊 / Dock / 详情页 Tab 的液态玻璃按钮样式：
/// - 未选中：透明（只在外层玻璃胶囊上显示文字/图标，强调色文字由调用方设置）；
/// - 选中（平常）：强调色内容 + 柔和玻璃胶囊（可 matchedGeometryEffect 在兄弟间滑动）；
/// - 点按/长按（isPressed）：整体放大，背景换成鼓出外层胶囊的高亮液态玻璃透镜（色散亮边 + 柔光投影）。
struct LiquidGlassTabButtonStyle: ButtonStyle {
    var selected: Bool
    var accent: Color
    var shape: GlassShape = .capsule
    /// 选中胶囊相对按钮 frame 的扩展量
    var expandX: CGFloat = 4
    var expandY: CGFloat = 6
    /// 是否绘制选中态（Dock 的选中印记由外层统一绘制，这里传 false）
    var showsRestingSelected: Bool = true
    /// 与兄弟项共享的命名空间：选中胶囊在切换时做液体滑动
    var namespace: Namespace.ID? = nil
    var matchedID: String = "tab"
    var pressedScale: CGFloat = 1.12
    /// 未选中且未按下时的文字颜色
    var unselectedColor: Color = .primary

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            // 平常态：选中=强调色、未选中=默认色；点按/长按时内容也变为强调色（参考图第二张）
            .foregroundStyle((selected || pressed) ? accent : unselectedColor)
            .background {
                if pressed {
                    // 点按/长按：高亮液态玻璃透镜，比选中胶囊再向外鼓出一圈
                    LiquidGlassLensBackground(shape: shape.anyShape, accent: accent)
                        .padding(.horizontal, -expandX - 4)
                        .padding(.vertical, -expandY - 4)
                } else if selected && showsRestingSelected {
                    Group {
                        if reduceMotion || namespace == nil {
                            RestingGlassPill(shape: shape.anyShape)
                        } else {
                            RestingGlassPill(shape: shape.anyShape)
                                .matchedGeometryEffect(id: matchedID, in: namespace!)
                        }
                    }
                    .padding(.horizontal, -expandX)
                    .padding(.vertical, -expandY)
                }
            }
            .scaleEffect(reduceMotion ? 1 : (pressed ? pressedScale : 1))
            .animation(
                reduceMotion ? nil : (pressed ? .spring(response: 0.30, dampingFraction: 0.68) : MotionToken.lens),
                value: pressed
            )
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension View {
    /// 分段胶囊 / Dock 的选中镜片：仅选中时绘制液态玻璃镜片。
    /// 调用方负责把镜片放进与兄弟项共享的命名空间（matchedGeometryEffect）或按槽位偏移，做液体滑动。
    @MainActor
    func liquidGlassLens(shape: GlassShape = .capsule, accent: Color? = nil) -> some View {
        background {
            LiquidGlassLensBackground(shape: shape.anyShape, accent: accent ?? SettingsStore.shared.accent.color)
        }
    }

    /// 独立按钮统一入口：平常态通透玻璃，选中/激活态染色高光镜片。
    @MainActor
    func liquidGlassButton(
        _ shape: GlassShape = .capsule,
        selected: Bool = false,
        accent: Color? = nil,
        onMedia: Bool = false,
        insetY: CGFloat = 0
    ) -> some View {
        modifier(LiquidGlassButtonModifier(shape: shape, selected: selected, accent: accent ?? SettingsStore.shared.accent.color, onMedia: onMedia, insetY: insetY))
    }

    /// 输入框 / 文本域的原生液态玻璃底：可交互玻璃（聚焦时带强调色描边），
    /// 对应 Apple 原生搜索框、表单输入框的玻璃形态。调用方负责内容内边距。
    @MainActor
    func glassField(_ shape: GlassShape = .capsule, focused: Bool = false) -> some View {
        modifier(GlassFieldModifier(shape: shape, focused: focused))
    }

    /// 小徽标 / 标签的玻璃胶囊（等级、计数、状态、来源等），透明底玻璃不抢内容。
    @MainActor
    func glassBadge(_ shape: GlassShape = .capsule, accent: Color? = nil, onMedia: Bool = false) -> some View {
        modifier(GlassBadgeModifier(shape: shape, accent: accent, onMedia: onMedia))
    }
}

struct GlassFieldModifier: ViewModifier {
    var shape: GlassShape = .capsule
    var focused: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let s = shape.anyShape
        content
            .background {
                if reduceTransparency {
                    s.fill(Color(uiColor: .secondarySystemGroupedBackground))
                } else {
                    s.fill(Color.white.opacity(colorScheme == .dark ? 0.06 : 0.24))
                        .glassEffect(SettingsStore.shared.currentGlass(), in: s)
                }
            }
            .overlay {
                s.stroke(
                    focused
                        ? SettingsStore.shared.accent.color.opacity(0.85)
                        : Color(uiColor: .separator).opacity(0.75),
                    lineWidth: focused ? 1.5 : (contrast == .increased ? 1.2 : 0.6)
                )
            }
            .contentShape(shape.anyShape)
    }
}

struct GlassBadgeModifier: ViewModifier {
    var shape: GlassShape = .capsule
    var accent: Color? = nil
    /// 叠在视频/封面等媒体之上：用 clear 玻璃 + 约 35% 黑色压暗层保证白字可读（HIG: clear 玻璃仅用于媒体上）
    var onMedia: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let s = shape.anyShape
        content
            .background {
                if reduceTransparency {
                    s.fill(onMedia ? Color.black.opacity(0.72) : (accent?.opacity(0.24) ?? Color(uiColor: .tertiarySystemFill)))
                } else if onMedia {
                    s.fill(Color.black.opacity(0.35))
                        .glassEffect(Glass.clear, in: s)
                } else if let accent {
                    RestingGlassPill(shape: s, accent: accent)
                } else {
                    s.fill(Color.white.opacity(colorScheme == .dark ? 0.05 : 0.20))
                        .glassEffect(Glass.regular, in: s)
                }
            }
    }
}

/// 顶栏 / 底栏的玻璃吸边（scroll edge effect）：内容从栏后穿过时被模糊、提亮，
/// 向内容一侧渐隐。用于自定义导航栏 / 吸底工具条，替代纯色或渐变实底。
struct GlassBarBackground: View {
    var edge: VerticalEdge = .top
    var fadeRatio: CGFloat = 0.22
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            Rectangle()
                .fill(Color(uiColor: colorScheme == .dark ? .black : .systemGroupedBackground))
        } else {
            Rectangle()
                .fill(Color(uiColor: colorScheme == .dark ? .black : .systemGroupedBackground).opacity(colorScheme == .dark ? 0.18 : 0.22))
                .glassEffect(Glass.regular, in: Rectangle())
                .overlay(alignment: edge == .top ? .bottom : .top) {
                    LinearGradient(
                        colors: [Color.white.opacity(colorScheme == .dark ? 0.14 : 0.45), Color.white.opacity(0)],
                        startPoint: edge == .top ? .top : .bottom,
                        endPoint: edge == .top ? .bottom : .top
                    )
                    .frame(height: 0.8)
                }
                .mask {
                    if edge == .top {
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black, location: 1 - fadeRatio),
                                .init(color: .clear, location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    } else {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0),
                                .init(color: .black, location: fadeRatio),
                                .init(color: .black, location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                }
        }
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

/// 内容卡片的液态玻璃底：与 GlassCard 同一套材质参数（半透明 tint + 真玻璃 + 浅色白提亮 / 深色压暗）。
/// 供 GlassCard 与动态页等需要自定义圆角/内边距的卡片复用。
struct GlassCardSurface<S: InsettableShape>: View {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if reduceTransparency {
            // Reduce Transparency：不透明系统底色，保证文字可读
            shape.fill(Color(uiColor: .secondarySystemGroupedBackground))
        } else {
            // 全 App 卡片统一真液态玻璃；半透明 tint 保证深浅色文字可读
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
}

/// 内容卡片：液态玻璃底（半透明 tint + 真玻璃折射 + 自适应提亮/压暗），文字在玻璃之上保持可读。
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
                GlassCardSurface(shape: shape)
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let accent = SettingsStore.shared.accent.color
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(items) { item in
                    let isSelected = selection == item
                    Button {
                        withAnimation(reduceMotion ? nil : MotionToken.lens) {
                            selection = item
                        }
                    } label: {
                        Text(label(item))
                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .frame(minHeight: 44)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(
                        LiquidGlassTabButtonStyle(
                            selected: isSelected,
                            accent: accent,
                            expandX: 4,
                            expandY: 2,
                            namespace: namespace,
                            matchedID: "segment",
                            unselectedColor: .secondary
                        )
                    )
                }
            }
            .padding(4)
            .appGlass(.capsule, chrome: true)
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
        .glassBadge(.capsule)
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
        .buttonStyle(PressableButtonStyle())
        .hitArea44()
        .appGlass(.circle)
        .accessibilityLabel("搜索")
        .accessibilityIdentifier("top-search-button")
    }
}
