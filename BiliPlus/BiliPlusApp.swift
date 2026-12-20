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
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 听视频 / 锁屏播放 / 画中画需要先激活后台音频会话
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        try? session.setActive(true)
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--probe-keychain") || args.contains("--probe-keychain-read") {
            let line = args.contains("--probe-keychain")
                ? CredentialStore.probeKeychainWrite()
                : CredentialStore.probeKeychainRead()
            if let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                try? line.write(to: dir.appendingPathComponent("probe-keychain.txt"), atomically: true, encoding: .utf8)
            }
        }
        return true
    }
}
