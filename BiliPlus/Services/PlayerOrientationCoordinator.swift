import SwiftUI
import UIKit

/// PiliPlus 播放器方向状态机的原生等价实现。
///
/// 参考源码（只读参考，未复制代码）：
/// - `lib/plugin/pl_player/controller.dart` 600–680 行 `_onOrientationChanged` 状态机
/// - `lib/plugin/pl_player/controller.dart` 1501–1545 行 `triggerFullScreen`
/// - `lib/plugin/pl_player/utils/fullscreen.dart` 方向 helper（portraitUpMode / landscapeMode / fullMode）
///
/// 行为规则（与 PiliPlus 一致）：
/// - 单一入口 `triggerFullScreen(status:isManualFS:orientation:)`：`isFullScreen == status` 直接返回；
///   `_fsProcessing` 防重入；`isManualFS` 记录本次是否手动触发。
/// - 重力事件按当前状态分派：横屏方向且未全屏 → 进入全屏（gravity 触发，isManualFS=false）；
///   竖屏方向且处于「重力进入的全屏」（!isManualFS）→ 退出全屏；手动全屏不被重力退出；
///   其余情况只校正方向模式（portraitUpMode / landscapeMode）。
/// - 手动按钮：横屏视频请求横屏旋转（PiliPlus auto 模式 changeOrientation else 分支），
///   竖屏视频不请求旋转、锁竖屏（PiliPlus auto 模式 isVertical 分支 → portraitUpMode）。
/// - `horizontalScreen` 全局设置 BiliPlus 未提供，固定 false（与 PiliPlus 默认「竖屏锁回」一致）。
@MainActor
final class PlayerOrientationCoordinator {
    static let shared = PlayerOrientationCoordinator()

    /// 全屏状态唯一事实来源是 PlayerStore.fullscreenPresented（PiliPlus isFullScreen）
    private var isFullScreen: Bool { PlayerStore.shared.fullscreenPresented }
    /// 本次全屏是否手动触发（PiliPlus isManualFS）：手动全屏不被重力退出
    private(set) var isManualFS = true
    /// 当前视频是否竖屏（PiliPlus _isVertical，由视频宽高比写入）
    private(set) var isVertical = false
    /// PiliPlus GlobalData().horizontalScreen；BiliPlus 无该设置，固定 false
    private let horizontalScreen = false
    /// PiliPlus _fsProcessing：方向切换防重入
    private var fsProcessing = false
    /// 防重入期间到达的最新意图（last-wins）：不吞掉连续切换请求
    private var pendingIntent: Bool?
    /// 听视频模式屏蔽重力（PiliPlus iOS `!visible` 守卫的等价口径）
    private var suppressed = false

    /// 全屏状态变化回调：详情页据此 present/dismiss 全屏 cover
    var onFullScreenChanged: ((Bool) -> Void)?

    private init() {
        // PiliPlus 在控制器构造时订阅系统方向流；这里订阅等价的 UIDevice 通知
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleDeviceOrientationChange),
            name: UIDevice.orientationDidChangeNotification, object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// 听视频/其他场景屏蔽重力全屏（进入时顺带退回竖屏）
    func setSuppressed(_ value: Bool) {
        guard suppressed != value else { return }
        suppressed = value
        if value {
            portraitUpMode()
        }
    }

    /// 视频宽高比就绪后写入（PiliPlus videoDetailController 写入 _isVertical）
    func updateVertical(_ vertical: Bool) {
        isVertical = vertical
    }

    /// 订阅后主动喂一次当前物理方向（PiliPlus 的方向流订阅即携带当前值）
    func pollCurrentOrientation() {
        guard !suppressed, !PlayerStore.shared.audioOnly else { return }
        apply(UIDevice.current.orientation)
    }

    @objc private func handleDeviceOrientationChange() {
        guard !suppressed, !PlayerStore.shared.audioOnly else { return }
        apply(UIDevice.current.orientation)
    }

    /// PiliPlus `_onOrientationChanged` 状态机
    private func apply(_ orientation: UIDeviceOrientation) {
        switch orientation {
        case .portrait:
            if !horizontalScreen && isFullScreen {
                // 仅重力进入的全屏（!isManualFS）被重力回竖退出；手动全屏保持
                if !isManualFS {
                    triggerFullScreen(status: false, isManualFS: false)
                }
            } else {
                portraitUpMode()
            }
        case .portraitUpsideDown:
            // PiliPlus: if (!horizontalScreen) return; portraitDownMode();
            guard horizontalScreen else { return }
            portraitDownMode()
        case .landscapeLeft, .landscapeRight:
            if !horizontalScreen && !isFullScreen {
                triggerFullScreen(status: true, isManualFS: false, orientation: orientation)
            } else {
                landscapeMode(orientation)
            }
        default:
            break
        }
    }

    // MARK: - 全屏开关（PiliPlus triggerFullScreen）

    /// 单一入口。`orientation` 为重力事件携带的方向；手动按钮传 nil。
    func triggerFullScreen(status: Bool, isManualFS: Bool, orientation: UIDeviceOrientation? = nil) {
        OrientationManager.shared.snapshot("trigger status=\(status) request=\(orientation?.rawValue ?? -1)")
        if isFullScreen == status {
            OrientationManager.shared.snapshot("trigger ignored sameState")
            pendingIntent = nil
            return
        }
        if fsProcessing {
            OrientationManager.shared.snapshot("trigger queued fsProcessing")
            pendingIntent = status
            return
        }
        fsProcessing = true
        pendingIntent = nil
        self.isManualFS = isManualFS
        // 与 PiliPlus `await changeOrientation` → `_setFullScreen(status)` 保持同一先后顺序：
        // 先完成窗口几何旋转，再切换 fullscreenPresented 呈现/关闭 cover，
        // 避免 cover 在竖屏几何下先出一帧再旋转（「先竖后横」闪帧）。
        Task { @MainActor in
            defer {
                // 无 400ms 定时防抖：连续切换的意图由 pendingIntent 补执行，
                // 否则状态机与 cover/方向会失步；同一拍只保留最后一个意图。
                self.fsProcessing = false
                if let next = self.pendingIntent, self.isFullScreen != next {
                    self.pendingIntent = nil
                    self.triggerFullScreen(status: next, isManualFS: isManualFS)
                }
            }
            if status {
                // hideSystemBar：BiliPlus 由 statusBarHidden(fullscreenPresented) 承担
                self.changeOrientation(isVertical: self.isVertical, orientation: orientation)
                // 横屏视频 / 重力横屏：等窗口真正到横屏再呈现 cover；
                // 竖屏视频手动全屏锁竖屏，无需等待旋转，立即呈现。
                if orientation != nil || !self.isVertical {
                    await OrientationManager.shared.awaitLandscape()
                }
                NSLog("%@", "[Fullscreen] present targetLandscape=\(orientation != nil || !self.isVertical)")
                // 禁用 fullScreenCover 默认上滑动画：方向已经到位，cover 直接覆盖全屏，
                // 不再与旋转动画串行叠加造成约 2s 的可见停顿。
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    self.onFullScreenChanged?(true)
                }
            } else {
                // showSystemBar：状态栏随 fullscreenPresented 恢复
                // 退出先把共享播放层移回详情页容器（静帧覆盖两侧），避免 cover 渐隐露出黑底
                PlayerLayerHost.shared.eagerlyDetachFullscreen()
                self.resetScreenRotation()
                await OrientationManager.shared.awaitPortrait()
                NSLog("%@", "[Fullscreen] dismiss")
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    self.onFullScreenChanged?(false)
                }
            }
        }
    }

    /// PiliPlus `changeOrientation`（auto/gravity 等价口径）：
    /// - 重力事件（orientation != nil）：强制与设备方向匹配的横屏；
    /// - 手动按钮（orientation == nil）：竖屏视频锁竖屏不旋转，横屏视频转横屏。
    private func changeOrientation(isVertical: Bool, orientation: UIDeviceOrientation?) {
        if let orientation {
            landscapeMode(orientation)
        } else if isVertical {
            portraitUpMode()
        } else {
            // 手动按钮：跟随设备实际横屏方向，避免左横设备被锁成右横导致 180° 倒置
            landscapeMode(OrientationManager.shared.preferredLandscapeMask())
        }
    }

    // MARK: - 方向模式（PiliPlus utils/fullscreen.dart 的原生等价，委托 OrientationManager）

    func portraitUpMode() { OrientationManager.shared.portraitUpMode() }
    func portraitDownMode() { OrientationManager.shared.portraitDownMode() }
    func landscapeMode(_ orientation: UIDeviceOrientation) { OrientationManager.shared.landscapeMode(orientation) }
    func landscapeMode(_ mask: UIInterfaceOrientationMask) { OrientationManager.shared.landscapeMode(mask) }
    func fullMode() { OrientationManager.shared.fullMode() }
    /// PiliPlus resetScreenRotation：horizontalScreen ? fullMode : portraitUpMode
    func resetScreenRotation() { OrientationManager.shared.resetScreenRotation(horizontalScreen: horizontalScreen) }
}
