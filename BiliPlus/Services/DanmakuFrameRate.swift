import QuartzCore
import Foundation

/// 弹幕画布帧率区间控制（仅作用于 DanmakuCanvasView 的 CADisplayLink）：
/// - 播放弹幕时始终保证 preferred ≥ 60Hz（满足用户「至少 60Hz」要求）；
/// - 拖动进度条、横竖屏切换、播放器滑动手势等瞬时交互期间请求 120Hz（preferred 120、minimum 60、maximum 120）；
/// - 非 ProMotion 设备由系统按屏幕上限自动钳制（例如 maxScreenFPS=60 时仍为 60Hz）。
///
/// 全 App 列表滚动的 ProMotion 自适应（快滑升 120Hz、慢滑/静止降帧）直接使用 iOS 原生
/// UIScrollView / SwiftUI ScrollView 的系统级帧率调度，App 不叠加自研控帧层。
@MainActor
final class DanmakuFrameRate {
    static let shared = DanmakuFrameRate()

    private(set) var isBoosted = false
    private var settleTask: Task<Void, Never>?

    var range: CAFrameRateRange {
        isBoosted
            ? CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            : CAFrameRateRange(minimum: 60, maximum: 120, preferred: 60)
    }

    /// 标记一次瞬时交互（滑动、进度条拖动、进出全屏），0.6 秒内无后续交互自动回落 preferred 60Hz。
    func boost() {
        if !isBoosted {
            isBoosted = true
            notify()
        }
        settleTask?.cancel()
        settleTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard let self, !Task.isCancelled else { return }
            self.isBoosted = false
            self.notify()
        }
    }

    func reset() {
        settleTask?.cancel()
        settleTask = nil
        if isBoosted {
            isBoosted = false
            notify()
        }
    }

    private func notify() {
        NotificationCenter.default.post(name: .biliPlusDanmakuFrameRateDidChange, object: nil)
    }
}

extension Notification.Name {
    static let biliPlusDanmakuFrameRateDidChange = Notification.Name("biliPlusDanmakuFrameRateDidChange")
}
