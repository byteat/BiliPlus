import SwiftUI
import UIKit

/// 统一动效 token：默认阻尼 1.0（不过冲）；只有手势动量类交互保留轻微回弹。
enum MotionToken {
    static let press = Animation.spring(response: 0.16, dampingFraction: 1.0)
    static let selection = Animation.spring(response: 0.3, dampingFraction: 1.0)
    static let ui = Animation.spring(response: 0.28, dampingFraction: 1.0)
    static let fade = Animation.easeOut(duration: 0.16)
    static let gestureMomentum = Animation.spring(response: 0.34, dampingFraction: 0.82)
}

extension View {
    /// 在视觉尺寸外补足至少 44×44pt 的命中区，不改变视觉外观。
    func hitArea44(minWidth: CGFloat = 44, minHeight: CGFloat = 44) -> some View {
        frame(minWidth: minWidth, minHeight: minHeight)
            .contentShape(Rectangle())
    }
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
