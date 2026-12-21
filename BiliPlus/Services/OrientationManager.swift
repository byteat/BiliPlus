import UIKit

/// 方向管理：普通页面固定竖屏；只有全屏播放器允许横屏，退出全屏恢复竖屏。
@MainActor
final class OrientationManager {
    static let shared = OrientationManager()
    var allowLandscape = false

    private var windowScene: UIWindowScene? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    }

    func enterLandscape() {
        NSLog("%@", "[Orientation] enterLandscape")
        allowLandscape = true
        refreshSupportedOrientations()
        // 等 UIKit 重新向 AppDelegate 查询 supportedInterfaceOrientations 后再请求旋转
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, self.allowLandscape else { return }
            self.request(.landscapeRight)
        }
    }

    func exitPortrait() {
        allowLandscape = false
        refreshSupportedOrientations()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, !self.allowLandscape else { return }
            self.request(.portrait)
        }
    }

    private func refreshSupportedOrientations() {
        guard let scene = windowScene else { return }
        for window in scene.windows {
            window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            var parent = window.rootViewController?.presentedViewController
            while let vc = parent {
                vc.setNeedsUpdateOfSupportedInterfaceOrientations()
                parent = vc.presentedViewController
            }
        }
    }

    private func request(_ mask: UIInterfaceOrientationMask, retry: Bool = true) {
        guard let scene = windowScene else { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { [weak self] error in
            guard let self else { return }
            NSLog("%@", "[Orientation] request failed allow=\(self.allowLandscape): \(error.localizedDescription)")
            let wantsLandscape = mask.contains(.landscape)
            if retry, self.allowLandscape == wantsLandscape {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    guard let self, self.allowLandscape == wantsLandscape else { return }
                    self.request(mask, retry: false)
                }
            }
        }
        UIViewController.attemptRotationToDeviceOrientation()
    }
}
