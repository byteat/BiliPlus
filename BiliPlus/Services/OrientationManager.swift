import UIKit

/// 方向管理：普通页面固定竖屏；只有全屏播放器允许横屏，退出全屏恢复竖屏。
@MainActor
final class OrientationManager {
    static let shared = OrientationManager()
    private(set) var allowLandscape = false
    /// 听视频页内存态竖屏锁：冷启动默认 false，为 true 时屏蔽重力感应自动横屏
    private(set) var portraitLock = false
    /// 从全屏横屏回竖屏的转场期间为 true，供详情页避免因瞬时方向通知再次自动进全屏
    private(set) var isReturningToPortrait = false
    private var orientationTask: Task<Void, Never>?

    private var windowScene: UIWindowScene? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    }

    /// 当前界面方向（用于判断几何更新是否真正生效，而不是只看设备物理方向）
    var interfaceOrientation: UIInterfaceOrientation? {
        windowScene?.effectiveGeometry.interfaceOrientation
    }

    var isInterfacePortrait: Bool {
        interfaceOrientation?.isPortrait == true
    }

    /// 取证快照：一次打印窗口几何、设备方向、掩码与全屏状态（仅诊断，不含任何账号信息）
    func snapshot(_ tag: String) {
        NSLog("%@", "[OrientDiag] \(tag) geo=\(interfaceOrientation?.rawValue ?? 0) dev=\(UIDevice.current.orientation.rawValue) allow=\(allowLandscape) fs=\(PlayerStore.shared.fullscreenPresented) task=\(orientationTask != nil)")
    }

    /// 手动全屏的横屏目标：跟随设备实际横屏方向，避免设备左横却锁 .landscapeRight
    /// 导致窗口与设备物理方向相反（用户看到画面倒置 180°）。竖屏手持时沿用默认右横。
    func preferredLandscapeMask() -> UIInterfaceOrientationMask {
        switch UIDevice.current.orientation {
        case .landscapeLeft: return .landscapeLeft
        case .landscapeRight: return .landscapeRight
        default:
            // 设备未给出横屏物理方向时，沿用当前窗口横屏方向，避免连续切换时左右反复翻转
            if let current = interfaceOrientation, current == .landscapeLeft { return .landscapeLeft }
            return .landscapeRight
        }
    }

    func enterLandscape() {
        guard !portraitLock else { return }
        if allowLandscape {
            refreshSupportedOrientations()
            // 已在允许横屏且任务运行中：不重置计时，只补一次刷新
            if orientationTask != nil { return }
        }
        NSLog("%@", "[Orientation] enterLandscape")
        allowLandscape = true
        isReturningToPortrait = false
        orientationTask?.cancel()
        refreshSupportedOrientations()
        refreshStatusBarAppearance()
        // 调用方在进入全屏前先调用 enterLandscape()，使 AppDelegate 在 cover 呈现阶段就返回支持横屏，
        // 让系统把「呈现全屏」与「横屏旋转」合并到同一次连续过渡；这里立即开始请求并 150ms 间隔重试，
        // 重试前刷新 supportedInterfaceOrientations，避免对着未刷新的 portrait 掩码空转请求。
        orientationTask = Task { @MainActor [weak self] in
            guard let self, !Task.isCancelled, self.allowLandscape else { return }
            await self.drive(toLandscape: true, mask: self.preferredLandscapeMask(), maxAttempts: 12, interval: 80_000_000)
            self.orientationTask = nil
        }
    }

    /// 设置/解除听视频竖屏锁；加锁时强制回竖屏
    func setPortraitLock(_ locked: Bool) {
        guard portraitLock != locked else { return }
        portraitLock = locked
        if locked {
            exitPortrait()
        } else {
            refreshSupportedOrientations()
        }
    }

    func exitPortrait() {
        NSLog("%@", "[Orientation] exitPortrait allowLandscape=\(allowLandscape)")
        // 只有在确实处于横屏（或已允许横屏）退竖屏时才置防抖标志；
        // 竖屏下调用 exitPortrait 不置标志，避免随后转横屏被误挡。
        let wasLandscape = allowLandscape || (interfaceOrientation?.isLandscape == true)
        allowLandscape = false
        isReturningToPortrait = wasLandscape
        orientationTask?.cancel()
        refreshSupportedOrientations()
        refreshStatusBarAppearance()
        // 不再只在 0.2s 后请求一次：fullScreenCover 正在关闭时 presentedViewController 尚未让出，
        // 此时 requestGeometryUpdate(.portrait) 容易失败/被忽略。这里在转场期间持续重试并复核
        // effectiveGeometry.interfaceOrientation，直到详情页真正恢复竖屏。
        orientationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            guard !Task.isCancelled, !self.allowLandscape else { return }
            await self.drive(toLandscape: false, mask: .portrait, maxAttempts: 10, interval: 100_000_000)
            guard !Task.isCancelled else { return }
            if self.allowLandscape {
                return
            }
            if let orientation = self.interfaceOrientation, orientation.isPortrait {
                NSLog("%@", "[Orientation] portrait restored")
            } else {
                // 不再用私有 API 强改 UIDevice 方向：它会与物理方向失步，导致后续再进全屏时
                // 出现 180° 倒置。几何更新失败时保留重试，下一轮 drive 会继续校正。
                NSLog("%@", "[Orientation] portrait not restored by geometry update current=\(String(describing: self.interfaceOrientation?.rawValue))")
            }
            self.isReturningToPortrait = false
        }
    }

    // MARK: - PiliPlus 方向模式 helper（utils/fullscreen.dart 原生等价）

    /// portraitUpMode：只允许竖屏并请求回到竖屏
    func portraitUpMode() {
        allowLandscape = false
        isReturningToPortrait = isInterfacePortrait == false
        orientationTask?.cancel()
        refreshSupportedOrientations()
        refreshStatusBarAppearance()
        request(.portrait)
    }

    /// portraitDownMode：倒置竖屏（BiliPlus 常规流程不触达，保底等价实现）
    func portraitDownMode() {
        allowLandscape = false
        orientationTask?.cancel()
        refreshSupportedOrientations()
        request(.portrait)
    }

    /// landscapeMode：按设备方向锁横屏（PiliPlus landscapeLeftMode/landscapeRightMode）
    func landscapeMode(_ orientation: UIDeviceOrientation) {
        let mask: UIInterfaceOrientationMask = orientation == .landscapeLeft ? .landscapeLeft
            : orientation == .landscapeRight ? .landscapeRight
            : preferredLandscapeMask()
        landscapeMode(mask)
    }

    /// 按 UIInterfaceOrientationMask 锁横屏（手动按钮跟随设备实际横屏方向时使用）
    func landscapeMode(_ mask: UIInterfaceOrientationMask) {
        allowLandscape = true
        isReturningToPortrait = false
        orientationTask?.cancel()
        refreshSupportedOrientations()
        refreshStatusBarAppearance()
        orientationTask = Task { @MainActor [weak self] in
            guard let self, !Task.isCancelled, self.allowLandscape else { return }
            await self.drive(toLandscape: true, mask: mask, maxAttempts: 12, interval: 80_000_000)
            self.orientationTask = nil
        }
    }

    /// 等待窗口几何真正旋转到横屏（PiliPlus `await changeOrientation` 的原生等价）。
    /// 全屏 cover 必须等这一步完成再呈现，否则第一帧会以竖屏几何出现、随后才转横屏。
    func awaitLandscape(timeout: TimeInterval = 0.5) async {
        let started = Date()
        let deadline = Date().addingTimeInterval(timeout)
        while allowLandscape, Date() < deadline {
            if let orientation = interfaceOrientation, orientation.isLandscape {
                NSLog("%@", "[Orientation] awaitLandscape done wait=\(String(format: "%.3f", Date().timeIntervalSince(started)))s")
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        NSLog("%@", "[Orientation] awaitLandscape timeout wait=\(String(format: "%.3f", Date().timeIntervalSince(started)))s current=\(String(describing: interfaceOrientation?.rawValue))")
    }

    /// 等待窗口几何真正旋转回竖屏后再关闭全屏 cover，避免详情页短暂横屏或闪帧。
    func awaitPortrait(timeout: TimeInterval = 0.5) async {
        let started = Date()
        let deadline = Date().addingTimeInterval(timeout)
        while !allowLandscape, Date() < deadline {
            if let orientation = interfaceOrientation, orientation.isPortrait {
                NSLog("%@", "[Orientation] awaitPortrait done wait=\(String(format: "%.3f", Date().timeIntervalSince(started)))s")
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        NSLog("%@", "[Orientation] awaitPortrait timeout wait=\(String(format: "%.3f", Date().timeIntervalSince(started)))s current=\(String(describing: interfaceOrientation?.rawValue))")
    }

    /// fullMode：放开全部方向跟随设备
    func fullMode() {
        allowLandscape = true
        orientationTask?.cancel()
        refreshSupportedOrientations()
    }

    /// PiliPlus resetScreenRotation：horizontalScreen ? fullMode : portraitUpMode
    func resetScreenRotation(horizontalScreen: Bool) {
        if horizontalScreen { fullMode() } else { portraitUpMode() }
    }

    private func drive(toLandscape: Bool, mask: UIInterfaceOrientationMask, maxAttempts: Int, interval: UInt64) async {
        for attempt in 1...maxAttempts {
            if Task.isCancelled { return }
            guard allowLandscape == toLandscape else { return }
            refreshSupportedOrientations()
            if let orientation = interfaceOrientation {
                if toLandscape ? orientation.isLandscape : orientation.isPortrait {
                    NSLog("%@", "[Orientation] reached \(toLandscape ? "landscape" : "portrait") attempt=\(attempt)")
                    return
                }
            }
            request(mask)
            // 首次请求后给系统连续完成旋转动画的时间（250ms），避免短间隔重复
            // requestGeometryUpdate 打断正在进行的旋转造成可见卡顿；awaitLandscape/
            // awaitPortrait 会以 10ms 粒度独立观测到位并推进 cover 状态。
            let wait = attempt == 1 ? max(interval, 250_000_000) : interval
            try? await Task.sleep(nanoseconds: wait)
        }
        NSLog("%@", "[Orientation] drive to \(toLandscape ? "landscape" : "portrait") maxAttempts=\(maxAttempts) current=\(String(describing: interfaceOrientation?.rawValue))")
    }

    private func refreshSupportedOrientations() {
        guard let scene = windowScene else { return }
        for window in scene.windows {
            updateSupportedOrientations(for: window.rootViewController)
        }
    }

    /// 立即通知所有视图控制器重新评估 prefersStatusBarHidden：
    /// 让 SwiftUI 的 `.statusBarHidden(true)` 在旋转开始前生效，避免竖屏状态栏左侧内容在横屏后残留。
    private func refreshStatusBarAppearance() {
        guard let scene = windowScene else { return }
        for window in scene.windows {
            updateStatusBarAppearance(for: window.rootViewController)
        }
    }

    private func updateStatusBarAppearance(for vc: UIViewController?) {
        guard let vc else { return }
        vc.setNeedsStatusBarAppearanceUpdate()
        for child in vc.children { updateStatusBarAppearance(for: child) }
        updateStatusBarAppearance(for: vc.presentedViewController)
    }

    /// 递归通知所有子控制器与 presented 链：fullScreenCover 的宿主往往在子控制器树内，
    /// 只通知 root / presentedViewController 会漏掉真正被查询的容器。
    private func updateSupportedOrientations(for vc: UIViewController?) {
        guard let vc else { return }
        vc.setNeedsUpdateOfSupportedInterfaceOrientations()
        for child in vc.children {
            updateSupportedOrientations(for: child)
        }
        updateSupportedOrientations(for: vc.presentedViewController)
    }

    private func request(_ mask: UIInterfaceOrientationMask, retry: Bool = true) {
        guard let scene = windowScene else { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { [weak self] error in
            guard let self else { return }
            guard retry else { return }
            NSLog("%@", "[Orientation] request failed allow=\(self.allowLandscape): \(error.localizedDescription)")
        }
    }
}
