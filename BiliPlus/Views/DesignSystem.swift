import SwiftUI
import UIKit

/// 统一动效 token：默认阻尼 1.0（不过冲）；只有手势动量类交互保留轻微回弹。
enum MotionToken {
    // 数值化弹簧：按压反馈 ω≈17.3, ζ≈0.70 → stiffness=300, damping=24，回弹干净不拖沓
    static let press = Animation.interpolatingSpring(stiffness: 300, damping: 24)
    // 选中胶囊滑动：ω=15, ζ=0.78 → stiffness=225, damping=23.4
    static let selection = Animation.interpolatingSpring(stiffness: 225, damping: 23.4)
    // 液态玻璃选中镜片：略带回弹的液体感（参考图选中态镜片鼓起、内容放大）
    static let lens = Animation.spring(response: 0.42, dampingFraction: 0.72)
    // 页面与面板：ω=14, ζ=0.86 → stiffness=196, damping=24.1
    static let ui = Animation.interpolatingSpring(stiffness: 196, damping: 24.1)
    // 菜单弹出：轻微过冲后迅速稳定，缩放与透明度共用一条弹簧
    static let menu = Animation.interpolatingSpring(stiffness: 320, damping: 26)
    static let fade = Animation.easeOut(duration: 0.16)
    // 手势惯性：ω=12, ζ=0.80 → stiffness=144, damping=19.2
    static let gestureMomentum = Animation.interpolatingSpring(stiffness: 144, damping: 19.2)
}

/// 选中态统一 token：顶部胶囊与底部 Dock 共用浅色强调底纹 + 强调色文字/图标；
/// 形状统一为内收胶囊（Dock 在 56pt 外胶囊内上下各内收 6pt，与外轮廓同心）。
enum SelectionToken {
    static let tintOpacity: Double = 0.16
    static let dockInsetX: CGFloat = 4
    static let dockInsetY: CGFloat = 6
    /// 液态玻璃选中镜片相对普通按钮的放大比例（参考图选中项图标与文字约放大 1.2 倍，
    /// 镜片略微鼓出胶囊外轮廓；这里取 1.12 兼顾 44pt 命中区与不遮挡相邻项）
    static let lensScale: CGFloat = 1.16
    static func fill(_ accent: Color) -> Color { accent.opacity(tintOpacity) }
}

extension View {
    /// 在视觉尺寸外补足至少 44×44pt 的命中区，不改变视觉外观。
    func hitArea44(minWidth: CGFloat = 44, minHeight: CGFloat = 44) -> some View {
        frame(minWidth: minWidth, minHeight: minHeight)
            .contentShape(Rectangle())
    }
}

enum TopChromeMetrics {
    static let buttonSize: CGFloat = 40
    static let buttonSpacing: CGFloat = 8
    static let rightInset: CGFloat = 14
}

/// 语义描边：使用系统 separator，Increase Contrast 时加粗；替代写死透明度的描边。
struct AppSurfaceBorder: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    func body(content: Content) -> some View {
        content.overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(
                    Color(uiColor: .separator),
                    lineWidth: colorSchemeContrast == .increased ? 1.5 : 0.5
                )
        )
    }
}

extension View {
    func appSurfaceBorder(cornerRadius: CGFloat) -> some View {
        modifier(AppSurfaceBorder(cornerRadius: cornerRadius))
    }
}

/// 版本号唯一来源：实际构建产物 Info.plist（由 project.yml 的 MARKETING_VERSION / CURRENT_PROJECT_VERSION 写入）。
enum AppVersion {
    static var short: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }
    static var display: String { "\(short) (\(build))" }
}

/// 把对 PlayerStore.position（4Hz 更新）的 Observation 依赖隔离在子视图内部，
/// 避免播放器整页 body（ZStack/手势/AVPlayerLayer/玻璃控件）随播放时钟每秒重算 4 次。
struct PlayerPositionReader<Content: View>: View {
    let content: (Double) -> Content
    init(@ViewBuilder content: @escaping (Double) -> Content) {
        self.content = content
    }
    var body: some View {
        content(PlayerStore.shared.position)
    }
}
