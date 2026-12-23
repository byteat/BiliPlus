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

    func enterLandscape() {
        guard !portraitLock else { return }
        NSLog("%@", "[Orientation] enterLandscape")
        allowLandscape = true
        isReturningToPortrait = false
        orientationTask?.cancel()
        refreshSupportedOrientations()
        // 等 UIKit 重新向 AppDelegate 查询 supportedInterfaceOrientations 后再请求旋转；
        // 并持续检查界面方向，未生效则重试，直到真正横屏或超时。
        orientationTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard let self, !Task.isCancelled, self.allowLandscape else { return }
            await self.drive(toLandscape: true, mask: .landscapeRight, maxAttempts: 4, interval: 300_000_000)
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
        // 不再只在 0.2s 后请求一次：fullScreenCover 正在关闭时 presentedViewController 尚未让出，
        // 此时 requestGeometryUpdate(.portrait) 容易失败/被忽略。这里在转场期间持续重试并复核
        // effectiveGeometry.interfaceOrientation，直到详情页真正恢复竖屏。
        orientationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled, !self.allowLandscape else { return }
            await self.drive(toLandscape: false, mask: .portrait, maxAttempts: 10, interval: 250_000_000)
            guard !Task.isCancelled else { return }
            if self.allowLandscape {
                return
            }
            if let orientation = self.interfaceOrientation, orientation.isPortrait {
                NSLog("%@", "[Orientation] portrait restored")
            } else {
                // 极端情况下系统仍拒绝几何更新：通过 UIKit 强制设备方向作为兜底，避免详情页停在横屏
                NSLog("%@", "[Orientation] portrait not restored by geometry update -> fallback device orientation")
                UIDevice.current.setValue(UIInterfaceOrientation.portrait.rawValue, forKey: "orientation")
                self.refreshSupportedOrientations()
                self.request(.portrait)
            }
            self.isReturningToPortrait = false
        }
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
            try? await Task.sleep(nanoseconds: interval)
        }
        NSLog("%@", "[Orientation] drive to \(toLandscape ? "landscape" : "portrait") maxAttempts=\(maxAttempts) current=\(String(describing: interfaceOrientation?.rawValue))")
    }

    private func refreshSupportedOrientations() {
        guard let scene = windowScene else { return }
        for window in scene.windows {
            updateSupportedOrientations(for: window.rootViewController)
        }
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
            NSLog("%@", "[Orientation] request failed allow=\(self.allowLandscape): \(error.localizedDescription)")
            let wantsLandscape = mask.contains(.landscape)
            if retry, self.allowLandscape == wantsLandscape {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                    guard let self, self.allowLandscape == wantsLandscape else { return }
                    self.request(mask, retry: false)
                }
            }
        }
    }
}
