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
                    // 玻璃边缘高光由系统 glassEffect 自带，这里只保留系统分隔线（无玻璃样式时保证轮廓）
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

/// 横滑手势期间屏蔽卡片点击：与 UIKit pan 协调器同步维护
@MainActor
@Observable
final class DynamicGestureGate {
    var isHorizontalSwiping = false
    var lastHorizontalSwipe: Date = .distantPast

    /// 同步点击门禁：横滑进行中（isHorizontalSwiping 覆盖手势全程及松手后 0.4s）或距最近一次横向位移 <0.4s 时禁止点击
    var tapBlocked: Bool {
        isHorizontalSwiping || Date().timeIntervalSince(lastHorizontalSwipe) < 0.4
    }
}

/// 带横滑门禁的路由跳转：横滑手势进行中及结束后 0.4s 内拒绝执行跳转动作，
/// 在动作回调里同步判断，不依赖 SwiftUI `.allowsHitTesting` 刷新时机，彻底避免横滑松手误触。
struct GatedRouteLink<Content: View>: View {
    let route: Route
    var gate: DynamicGestureGate? = nil
    var plainStyle: Bool = false
    var glassCapsule: Bool = false
    @ViewBuilder var label: Content
    @Environment(\.biliPushPath) private var pushPath

    private func blockedBySwipe() -> Bool {
        gate?.tapBlocked ?? false
    }

    @ViewBuilder
    var body: some View {
        if pushPath != nil {
            Button(action: performPush) { label }
                .modifier(GatedButtonStyle(plain: plainStyle, glassCapsule: glassCapsule))
        } else {
            // 无 biliPushPath 环境绑定时退化为 NavigationLink，同样用响应式门禁标志拦截横滑期间点击
            NavigationLink(value: route) { label }
                .modifier(GatedButtonStyle(plain: plainStyle, glassCapsule: glassCapsule))
                .disabled(gate?.isHorizontalSwiping ?? false)
        }
    }

    private func performPush() {
        guard !blockedBySwipe(), let pushPath else { return }
        pushPath.wrappedValue.append(route)
    }
}

private struct GatedButtonStyle: ViewModifier {
    let plain: Bool
    let glassCapsule: Bool
    func body(content: Content) -> some View {
        if plain {
            content.buttonStyle(.plain)
        } else if glassCapsule {
            content
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .frame(maxWidth: .infinity, minHeight: 44)
                .tint(.primary)
        } else {
            content.buttonStyle(PressableButtonStyle())
        }
    }
}

// MARK: - 液态玻璃 Toast（轻提示，不弹窗、不拦截点击，2 秒自动消失）

private struct GlassToastModifier: ViewModifier {
    @Binding var text: String?
    var bottomPadding: CGFloat
    @State private var shown: String?
    @State private var task: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var animation: Animation { reduceMotion ? .linear(duration: 0.12) : .spring(response: 0.32, dampingFraction: 0.86) }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let shown {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(SettingsStore.shared.accent.color)
                        Text(shown)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(Glass.regular, in: Capsule())
                    .padding(.horizontal, 20)
                    .padding(.bottom, bottomPadding)
                    .allowsHitTesting(false)
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(shown)
                    .accessibilityIdentifier("glass-toast")
                }
            }
            .onChange(of: text) { _, newValue in
                guard let newValue, !newValue.isEmpty else { return }
                task?.cancel()
                withAnimation(animation) { shown = newValue }
                task = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(2000))
                    guard !Task.isCancelled else { return }
                    withAnimation(animation) { shown = nil }
                    if text == newValue { text = nil }
                }
            }
            .onDisappear { task?.cancel() }
    }
}

extension View {
    func glassToast(_ text: Binding<String?>, bottomPadding: CGFloat = 110) -> some View {
        modifier(GlassToastModifier(text: text, bottomPadding: bottomPadding))
    }
}

// MARK: - 进行中液态玻璃 Toast（外部布尔值严格驱动显隐，无自动消失定时器）

private struct GlassBusyToastModifier: ViewModifier {
    @Binding var isPresented: Bool
    var text: String
    var bottomPadding: CGFloat
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var animation: Animation { reduceMotion ? .linear(duration: 0.12) : .spring(response: 0.32, dampingFraction: 0.86) }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if shown {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(text)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(Glass.regular, in: Capsule())
                    .padding(.horizontal, 20)
                    .padding(.bottom, bottomPadding)
                    .allowsHitTesting(false)
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(text)
                    .accessibilityIdentifier("glass-toast")
                }
            }
            .onChange(of: isPresented, initial: true) { _, newValue in
                withAnimation(animation) { shown = newValue }
            }
            .onDisappear { shown = false }
    }
}

extension View {
    func glassBusyToast(isPresented: Binding<Bool>, text: String = "正在刷新", bottomPadding: CGFloat = 108) -> some View {
        modifier(GlassBusyToastModifier(isPresented: isPresented, text: text, bottomPadding: bottomPadding))
    }
}

// MARK: - 液态玻璃按钮（平常态 / 选中态）

/// 选中/激活态的玻璃胶囊：直接用系统玻璃材质（可选强调色轻染），不手绘白雾、高光渐变或投影。
/// accent 为 nil 时是中性玻璃；传入 accent 时带强调色轻染（用于独立按钮的激活态，如已点赞/已关注）。
struct RestingGlassPill: View {
    let shape: AnyShape
    var accent: Color? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Group {
            if reduceTransparency {
                if colorScheme == .dark, let accent {
                    // 深色：强调色实底（略压暗），配白色标签保证高对比度
                    ZStack {
                        shape.fill(accent)
                        shape.fill(Color.black.opacity(0.22))
                    }
                } else {
                    shape.fill(accent?.opacity(0.26) ?? Color(uiColor: .secondarySystemGroupedBackground))
                }
            } else if let accent {
                if colorScheme == .dark {
                    // 深色选中态：之前 accent 0.18 + tint 0.30 在深色卡片上变成暗粉底 + 粉字，对比度不足。
                    // 改为强调色饱和玻璃底（压暗约 22% 保证白字对比度 ≥ 4.5），配套白色标签。
                    ZStack {
                        shape.fill(accent)
                        shape.fill(Color.black.opacity(0.22))
                        shape.glassEffect(Glass.regular.tint(accent.opacity(0.35)), in: shape)
                    }
                } else {
                    // 浅色：原生玻璃 + 轻染，保持强调色文字可读
                    shape.fill(accent.opacity(0.10))
                        .glassEffect(Glass.regular.tint(accent.opacity(0.22)), in: shape)
                }
            } else {
                shape.fill(Color.clear)
                    .glassEffect(Glass.regular, in: shape)
            }
        }
        .allowsHitTesting(false)
    }
}

/// 独立按钮的液态玻璃底：平常态为原生通透玻璃（按压缩放由 PressableButtonStyle + 玻璃 interactive 提供）；
/// 选中/激活态换成系统玻璃 + 强调色轻染。不手绘高光描边或色散。
struct LiquidGlassButtonModifier: ViewModifier {
    let shape: GlassShape
    let selected: Bool
    let accent: Color
    let onMedia: Bool
    let insetY: CGFloat

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var s: AnyShape { shape.anyShape }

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
                if !selected && (reduceTransparency || contrast == .increased) {
                    s.stroke(
                        Color(uiColor: .separator),
                        lineWidth: contrast == .increased ? 1.5 : 0.75
                    )
                    .padding(.vertical, insetY)
                }
            }
    }
}

    /// 原生气质的分段/标签按钮：选中=系统 prominent 玻璃（强调色），未选中=系统中性玻璃按钮。
/// 按下/长按由 iOS 原生 `.glass` / `.glassProminent` 驱动（整体略放大并液化融合），不再手绘镜片。
struct GlassTabButton<Label: View>: View {
    let selected: Bool
    var accent: Color? = nil
    /// 原生玻璃按钮的控件尺寸：分段/胶囊类按钮默认用小号，避免占据过多版面
    var controlSize: ControlSize = .small
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        // 始终是同一个 Button 身份（不要按 selected 走 if/else 换分支）：选中时只变 tint 颜色。
        // 之前分支切换会重建系统玻璃按钮，滑动/点击切换时系统玻璃把标签文字做出现/消失的缩放模糊，
        // 表现为文字大小跳变；单一身份后文字位置、字重、字号全程不变，仅颜色变化。
        Button(action: action) { label().multilineTextAlignment(.center) }
            .buttonStyle(.glass)
            .tint(selected ? (accent ?? SettingsStore.shared.accent.color) : Color.primary)
            .controlSize(controlSize)
    }
}

extension View {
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

/// 滚动列表内大卡片的轻量玻璃质感底：保留半透明层次、顶部微高光与细描边，但不做逐卡实时背景采样。
/// 用于动态卡片等长列表（每屏多张 real glass 卡片在滚动时会持续触发多次背景模糊导致掉帧）。
struct ListGlassCardSurface<S: InsettableShape>: View {
    let shape: S
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            shape.fill(Color(uiColor: .secondarySystemGroupedBackground))
        } else {
            ZStack {
                // 半透明质感底：浅色为略压暗的灰白玻璃色（页面 #EFEFF4 上约 #DCDCE1），深色为半透明深灰
                shape.fill(
                    colorScheme == .dark
                        ? Color.white.opacity(0.075)
                        : Color(red: 0.55, green: 0.55, blue: 0.60).opacity(0.24)
                )
                // 顶部微高光，模拟玻璃受光面；静态渐变零实时采样成本
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.06 : 0.22),
                            Color.white.opacity(0)
                        ],
                        startPoint: .top,
                        endPoint: .center
                    )
                )
            }
        }
    }
}

/// 滚动列表内轻量玻璃按钮底：静态半透明填充 + 顶部微高光 + 细描边，零 `.glassEffect` 实时采样。
/// 用于动态卡片内部按钮（关注、操作胶囊、内嵌视频/投票卡），解决逐卡多枚 real glass 在滚动时掉帧。
/// `selected` 时按深浅色切换为强调色轻染/压暗，按压反馈由 PressableButtonStyle 提供。
struct ListGlassPillSurface<S: InsettableShape>: View {
    let shape: S
    var selected: Bool = false
    var accent: Color = SettingsStore.shared.accent.color
    var tintAlpha: CGFloat = 0.14
    var lightLift: CGFloat = 0
    var highlightColor: Color = .primary
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            if selected && colorScheme == .dark {
                // Reduce Transparency 深色选中态同样用强调色实底 + 黑 22% 压暗，保证白字对比度
                ZStack {
                    shape.fill(accent)
                    shape.fill(Color.black.opacity(0.22))
                }
            } else {
                ZStack {
                    if selected && lightLift > 0 {
                        shape.fill(Color.white.opacity(lightLift))
                    }
                    shape.fill(
                        selected
                            ? accent.opacity(tintAlpha)
                            : Color(uiColor: .secondarySystemGroupedBackground)
                    )
                }
            }
        } else {
            ZStack {
                if selected && lightLift > 0 && colorScheme != .dark {
                    shape.fill(Color.white.opacity(lightLift))
                }
                shape.fill(
                    selected
                        ? (colorScheme == .dark ? accent.opacity(0.82) : accent.opacity(tintAlpha))
                        : (colorScheme == .dark ? Color.white.opacity(0.07) : Color.white.opacity(0.34))
                )
                if selected {
                    shape.fill(Color.black.opacity(colorScheme == .dark ? 0.22 : 0))
                }
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.08 : 0.28),
                            Color.white.opacity(0)
                        ],
                        startPoint: .top,
                        endPoint: .center
                    )
                )
            }
            .overlay(
                shape.stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.24 : 0.70),
                            Color.white.opacity(0.04)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.7
                )
            )
        }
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

/// 分段切换：一组原生玻璃按钮（选中=系统 prominent 强调色玻璃，未选中=中性玻璃胶囊）。
/// 按下/长按由 iOS 原生 `.glass` 驱动（整体略放大并融合），不再手绘镜片或额外叠外层玻璃。
struct SegmentedPills<T: Hashable & Identifiable>: View {
    let items: [T]
    let label: (T) -> String
    @Binding var selection: T

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(items) { item in
                        let isSelected = selection == item
                        GlassTabButton(selected: isSelected, action: {
                            withAnimation(reduceMotion ? nil : MotionToken.lens) {
                                selection = item
                            }
                        }) {
                            Text(label(item))
                                .font(.subheadline.weight(.medium))
                                .multilineTextAlignment(.center)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 3)
                                .contentShape(Capsule())
                        }
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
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
    /// 可选点击门禁（如动态页横滑冷却期间阻止封面触发全屏看图）
    var tapBlocked: (() -> Bool)? = nil
    /// 已观看进度 0...1：有值时紧贴封面底部绘制细进度条（部分观看为比例填充，看完为满格）。
    var progress: Double? = nil
    @State private var image: UIImage?

    init(url: String, cornerRadius: CGFloat = 12, expand: Bool = true, tapToZoom: Bool = false, progress: Double? = nil, tapBlocked: (() -> Bool)? = nil) {
        self.url = url
        self.cornerRadius = cornerRadius
        self.expand = expand
        self.tapToZoom = tapToZoom
        self.progress = progress
        self.tapBlocked = tapBlocked
        // 已预取/缓存过的图片首帧直接显示，不闪占位图
        _image = State(initialValue: RemoteImageLoader.shared.cachedImage(for: url))
    }

    var body: some View {
        Group {
            if tapToZoom {
                // 仅全屏看图场景才附加点击手势；默认不拦截外层 NavigationLink 的点击
                cover
                    .onTapGesture {
                        if let tapBlocked, tapBlocked() { return }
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
        .overlay(alignment: .bottom) {
            if let progress, progress > 0.001 {
                WatchProgressBar(fraction: progress)
            }
        }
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

/// B 站粉主色：#FB7299（认证图标、等级前闪电、大会员「大」徽标共用）
let biliPink = Color(red: 0.984, green: 0.447, blue: 0.600)

/// 大会员「大」徽标：用于等级徽标与清晰度会员标识，size 与所在行高相称。
struct VipBigBadge: View {
    var size: CGFloat = 16

    var body: some View {
        Text("大")
            .font(.system(size: size * 0.64, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                LinearGradient(
                    colors: [Color(red: 1.0, green: 0.56, blue: 0.72), biliPink],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
            )
            .accessibilityLabel("大会员")
    }
}

/// 认证图标：参考 PiliPlus 的认证徽标但改用 B 站粉圆角盾形 + 对勾，个人/机构以图标区分。
/// 复用在 UP 主空间、评论区（动态页由管理员按同一组件接入）。
struct OfficialVerifyBadge: View {
    let type: Int
    var size: CGFloat = 15

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(biliPink)
            Image(systemName: type == 1 ? "building.2.fill" : "checkmark")
                .font(.system(size: size * 0.62, weight: .black))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
            .accessibilityLabel(type == 1 ? "机构认证" : "个人认证")
    }
}

/// 等级徽标：闪电图标为 B 站粉，LV0–LV6 数字随等级由浅到深、LV6 为 B 站粉 #FB7299；大会员在右侧显示「大」标识。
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
        default: return biliPink // #FB7299 B 站粉
        }
    }

    var body: some View {
        let lv = max(0, level)
        let tint = Self.tint(for: lv)
        HStack(spacing: 3) {
            HStack(spacing: 2) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(biliPink)
                Text("LV\(lv)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(biliPink.opacity(lv >= 6 ? 0.18 : 0.11), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            if isVip {
                VipBigBadge(size: 16)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isVip ? "等级 LV\(lv)，大会员" : "等级 LV\(lv)")
        .accessibilityIdentifier("user-level-badge")
        .fixedSize()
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

/// 视频封面底部观看进度条：紧贴封面图片底部（位于圆角裁切内），底轨半透明黑 + 强调色填充。
struct WatchProgressBar: View {
    let fraction: Double
    var height: CGFloat = 3

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.black.opacity(0.28))
                Rectangle()
                    .fill(SettingsStore.shared.accent.color)
                    .frame(width: max(geo.size.width * CGFloat(min(max(fraction, 0), 1)), 0))
            }
        }
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
