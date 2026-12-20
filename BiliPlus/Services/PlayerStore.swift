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
        current = nil
        isPlaying = false
        isMini = false
        position = 0
        duration = 0
        loadedStreamKey = nil
        syncRate()
    }

    var currentPage: VideoPage? {
        guard let current else { return nil }
        return current.pages.first { $0.cid == selectedPageID }
    }

    /// 长按加速 / 恢复正常速度
    func applyLongPressSpeed(_ state: Bool) {
        speed = state ? SettingsStore.shared.longPressSpeed : SettingsStore.shared.defaultSpeed
        syncRate()
    }
}
