import SwiftUI
import UIKit
import AVFoundation

@main
struct BiliPlusApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        OrientationManager.shared.portraitLock ? .portrait
            : (OrientationManager.shared.allowLandscape ? .allButUpsideDown : .portrait)
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 听视频 / 锁屏播放 / 画中画需要先激活后台音频会话
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        try? session.setActive(true)
        let args = ProcessInfo.processInfo.arguments
#if DEBUG
        // 仅 Debug 走查：模拟熄屏/锁屏触发的后台→前台通知序列，验证播放连续性与 idle timer 状态
        if args.contains("--simulate-lock-cycle") {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(6))
                NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
                try? await Task.sleep(for: .seconds(2))
                NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
            }
        }
#endif
        if args.contains("--probe-backup") {
            Task { @MainActor in
                let line = BiliBackupService.probeSummary()
                if let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                    try? line.write(to: dir.appendingPathComponent("probe-backup.txt"), atomically: true, encoding: .utf8)
                }
            }
        }
        if args.contains("--probe-restore") {
            Task { @MainActor in
                let line = BiliBackupService.probeRestoreRoundTrip()
                if let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                    try? line.write(to: dir.appendingPathComponent("probe-restore.txt"), atomically: true, encoding: .utf8)
                }
            }
        }
        if args.contains("--probe-keychain") || args.contains("--probe-keychain-read") || args.contains("--probe-credential-load") {
            let line: String
            if args.contains("--probe-keychain") {
                line = CredentialStore.probeKeychainWrite()
            } else if args.contains("--probe-credential-load") {
                line = CredentialStore.probeCredentialLoad()
            } else {
                line = CredentialStore.probeKeychainRead()
            }
            if let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                try? line.write(to: dir.appendingPathComponent("probe-keychain.txt"), atomically: true, encoding: .utf8)
            }
        }
        if args.contains("--probe-imtext") {
            if let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                try? BiliService.probeIMText().write(to: dir.appendingPathComponent("probe-imtext.txt"), atomically: true, encoding: .utf8)
            }
        }
        return true
    }
}
