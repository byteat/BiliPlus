import UIKit

/// 播放期间的防自动熄屏控制（区分「播视频」与「听视频」）：
/// - 播视频（详情页 / 全屏横屏，audioOnly == false）且正在播放、处于前台：isIdleTimerDisabled = true，不自动熄屏；
/// - 即使手动锁屏/熄屏，AVPlayer 也不 pause/停止（后台音频会话保证音频继续、进度连续）；
/// - 暂停、播放结束、离开视频页、退到后台：恢复 isIdleTimerDisabled = false；
/// - 听视频模式（audioOnly == true）：始终允许自动熄屏，不阻止系统休眠。
@MainActor
final class PlaybackIdleTimer {
    static let shared = PlaybackIdleTimer()

    private var isForeground = UIApplication.shared.applicationState != .background
    private var started = false
    private var lastState = ""

    private func observingIfNeeded() {
        guard !started else { return }
        started = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(didEnterBackground),
            name: UIApplication.didEnterBackgroundNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(willEnterForeground),
            name: UIApplication.willEnterForegroundNotification, object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// 由 PlayerStore.syncRate / audioOnly 切换调用；只写状态，不影响 AVPlayer 播放/暂停
    func sync(isPlaying: Bool, audioOnly: Bool) {
        observingIfNeeded()
        let shouldDisable = isPlaying && !audioOnly && isForeground
        let app = UIApplication.shared
        if app.isIdleTimerDisabled != shouldDisable {
            app.isIdleTimerDisabled = shouldDisable
        }
        let state = "playing=\(isPlaying) audioOnly=\(audioOnly) foreground=\(isForeground) disabled=\(shouldDisable)"
        guard state != lastState else { return }
        lastState = state
        NSLog("%@", "[IdleTimer] \(state)")
    }

    @objc private func didEnterBackground() {
        isForeground = false
        let store = PlayerStore.shared
        sync(isPlaying: store.isPlaying, audioOnly: store.audioOnly)
        // 熄屏/锁屏进入后台时保持后台音频会话激活，避免系统中断导致播放停止
        if store.isPlaying { store.activateAudioSession() }
        NSLog("%@", "[IdleTimer] didEnterBackground rate=\(store.player.rate) position=\(String(format: "%.2f", store.player.currentTime().seconds)) isPlaying=\(store.isPlaying) audioOnly=\(store.audioOnly) disabled=\(UIApplication.shared.isIdleTimerDisabled)")
    }

    @objc private func willEnterForeground() {
        isForeground = true
        let store = PlayerStore.shared
        sync(isPlaying: store.isPlaying, audioOnly: store.audioOnly)
        // 若系统转场期间把 AVPlayer.rate 置 0，恢复播放而不重置进度
        if store.isPlaying, store.player.rate == 0 { store.syncRate() }
        NSLog("%@", "[IdleTimer] willEnterForeground rate=\(store.player.rate) position=\(String(format: "%.2f", store.player.currentTime().seconds)) isPlaying=\(store.isPlaying) audioOnly=\(store.audioOnly) disabled=\(UIApplication.shared.isIdleTimerDisabled)")
    }
}
