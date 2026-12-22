import SwiftUI
import AVFoundation

/// 全局播放器状态：视频详情页与悬浮 Mini 播放器共享同一份状态与同一个 AVPlayer，
/// 离开详情页进入 Mini 播放器时音频不中断。
@MainActor
@Observable
final class PlayerStore {
    static let shared = PlayerStore()

    /// 全局唯一的播放器实例，由 PlayerStore 持有，页面销毁后仍可继续播放（Mini 播放器）。
    let player = AVPlayer()

    var current: Video?
    var isPlaying = false
    var isMini = false
    var speed: Double = 1.0
    var volume: Double = 0.8
    var position: Double = 0
    var duration: Double = 0
    var showDanmaku = true
    var selectedPageID: Int?
    var pipRequested = false
    /// 已成功装载到全局 AVPlayer 的流标识（video.id-cid-quality）：从 Mini 返回同一流时跳过重载
    var loadedStreamKey: String?

    // MARK: - 视频详情页玻璃浮层菜单与 PlayerView 内部状态的桥接（参考 ref_6236）
    var moreMenuPresented = false
    var fullscreenPresented = false
    /// 发弹幕请求计数：底部悬浮栏点击后 +1，PlayerView 监听并弹出弹幕输入面板
    var composerRequestToken = 0
    /// 听视频：隐藏画面只保留音频
    var audioOnly = false
    /// 从听视频页点击评论数后，通知视频详情页切到评论分段
    var pendingOpenComments = false
    /// 定时退出：当前视频播放结束后退出听视频页并停止播放
    var sleepAfterCurrent = false
    /// 当前已装载视频流的真实宽高比（由 AVPlayerItem.presentationSize 回填），供播放器自适应宽度
    var streamAspectRatio: CGFloat?
    /// 当前播放器可用清晰度与选中项（由 PlayerView 同步，供更多菜单展示）
    var playerQualityOptions: [PlayQuality] = []
    var playerQualityQN = 0
    var playerAudioQuality = "highest"
    var playerSelectQuality: ((Int) -> Void)?
    var playerSelectAudioQuality: ((String) -> Void)?
    /// 当前视频的高能看点（由 PlayerView 加载后同步，供更多面板展示入口）
    var playerViewPoints: [ViewPoint] = []
    /// 更多面板点击「高能看点」后 +1，PlayerView 监听并弹出看点列表
    var viewPointListRequestToken = 0
    /// 定时退出 App：到点暂停播放并发出通知（iOS 不允许 App 自行退出进程）
    var sleepDeadline: Date?
    private var sleepTask: Task<Void, Never>?

    func scheduleSleep(minutes: Int?) {
        sleepTask?.cancel()
        sleepTask = nil
        sleepDeadline = nil
        guard let minutes, minutes > 0 else {
            sleepAfterCurrent = false
            return
        }
        sleepAfterCurrent = false
        sleepDeadline = Date().addingTimeInterval(Double(minutes) * 60)
        sleepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Double(minutes) * 60))
            guard !Task.isCancelled else { return }
            guard let self else { return }
            self.sleepDeadline = nil
            self.sleepTask = nil
            if self.isPlaying {
                self.isPlaying = false
                self.syncRate()
            }
            NotificationCenter.default.post(name: .biliPlusSleepTimerFired, object: nil)
        }
    }

    /// 定时退出：当前播放项结束后由听视频页监听通知，关闭页面并停止播放。
    func scheduleSleepAfterCurrent() {
        sleepTask?.cancel()
        sleepTask = nil
        sleepDeadline = nil
        sleepAfterCurrent = true
    }

    /// 把当前 isPlaying / speed 同步到 AVPlayer（Mini 播放器里切换播放/暂停、长按倍速都依赖它）。
    func syncRate() {
        player.rate = isPlaying ? Float(speed) : 0
    }

    func play(_ video: Video, pageID: Int? = nil) {
        // 从 Mini 播放器回到同一个视频：保留当前进度与播放状态，不从头开始
        if current?.id == video.id, pageID == nil {
            isMini = false
            syncRate()
            return
        }
        saveProgress()
        if current?.id != video.id {
            loadedStreamKey = nil
            streamAspectRatio = nil
        } else if let pageID, pageID != selectedPageID {
            loadedStreamKey = nil
        }
        if current?.id == video.id, let pageID { selectedPageID = pageID }
        current = video
        selectedPageID = pageID ?? video.pages.first?.cid ?? video.cid
        duration = Double(video.duration)
        let saved = resumableSeconds(for: video)
        position = min(max(saved, 0), duration)
        speed = SettingsStore.shared.defaultSpeed
        isPlaying = SettingsStore.shared.autoPlayOnEnter
        isMini = false
        syncRate()
    }

    /// 续播进度：已下载视频（自动保存进度开启）或「记住播放进度」开启时读取。
    func resumableSeconds(for video: Video) -> Double {
        let downloaded = DownloadManager.shared.isDownloaded(video)
        if SettingsStore.shared.autoSaveDownloadedProgress, downloaded,
           let saved = PlaybackProgressStore.progress(for: video)?.seconds {
            return saved
        }
        if SettingsStore.shared.rememberPosition,
           let saved = PlaybackProgressStore.progress(for: video)?.seconds {
            return saved
        }
        return 0
    }

    /// 播放中定期落盘；画中画恢复与离开页面时也会调用
    func saveProgress() {
        guard let current else { return }
        let downloaded = DownloadManager.shared.isDownloaded(current)
        let shouldSave = (SettingsStore.shared.autoSaveDownloadedProgress && downloaded)
            || SettingsStore.shared.rememberPosition
        guard shouldSave else { return }
        PlaybackProgressStore.save(seconds: position, duration: duration, for: current)
    }

    func toggle() {
        guard current != nil else { return }
        isPlaying.toggle()
        syncRate()
    }

    func seek(to seconds: Double) {
        guard current != nil else { return }
        position = min(max(seconds, 0), duration)
    }

    func setSpeed(_ value: Double) {
        speed = value
        syncRate()
    }

    func mini() {
        guard current != nil else { return }
        isMini = true
    }

    func expand() { isMini = false }

    func close() {
        saveProgress()
        player.pause()
        player.replaceCurrentItem(with: nil)
        current = nil
        isPlaying = false
        isMini = false
        position = 0
        duration = 0
        loadedStreamKey = nil
        audioOnly = false
        pendingOpenComments = false
        sleepAfterCurrent = false
        streamAspectRatio = nil
        moreMenuPresented = false
        fullscreenPresented = false
        syncRate()
    }

    var currentPage: VideoPage? {
        guard let current else { return nil }
        return current.pages.first { $0.cid == selectedPageID }
    }

    private var speedBeforeLongPress: Double?

    /// 长按加速（默认 2.5x）/ 松手恢复长按前的速度
    func applyLongPressSpeed(_ state: Bool) {
        if state {
            if speedBeforeLongPress == nil { speedBeforeLongPress = speed }
            speed = max(SettingsStore.shared.longPressSpeed, 2.5)
        } else {
            if let previous = speedBeforeLongPress { speed = previous }
            speedBeforeLongPress = nil
        }
        syncRate()
    }
}


extension Notification.Name {
    static let biliPlusSleepTimerFired = Notification.Name("biliPlusSleepTimerFired")
    static let biliPlusOpenComments = Notification.Name("biliPlusOpenComments")
}
