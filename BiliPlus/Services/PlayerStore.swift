import SwiftUI

/// 全局播放器状态：视频详情页与悬浮 Mini 播放器共享同一份状态
@MainActor
@Observable
final class PlayerStore {
    static let shared = PlayerStore()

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

    func play(_ video: Video, pageID: Int? = nil) {
        // 已下载视频从上次进度续播，不再每次从头开始
        saveProgress()
        if current?.id == video.id, let pageID { selectedPageID = pageID }
        current = video
        selectedPageID = pageID ?? video.pages.first?.cid ?? video.cid
        duration = Double(video.duration)
        let saved = resumableSeconds(for: video)
        position = min(max(saved, 0), duration)
        speed = SettingsStore.shared.defaultSpeed
        isPlaying = SettingsStore.shared.autoPlayOnEnter
        isMini = false
    }

    /// 只有「已下载 + 开关开启」的视频才读取保存的进度
    func resumableSeconds(for video: Video) -> Double {
        guard SettingsStore.shared.autoSaveDownloadedProgress,
              DownloadManager.shared.isDownloaded(video) else { return 0 }
        return PlaybackProgressStore.progress(for: video)?.seconds ?? 0
    }

    /// 播放中定期落盘；画中画恢复与离开页面时也会调用
    func saveProgress() {
        guard SettingsStore.shared.autoSaveDownloadedProgress,
              let current,
              DownloadManager.shared.isDownloaded(current) else { return }
        PlaybackProgressStore.save(seconds: position, duration: duration, for: current)
    }

    func toggle() {
        guard current != nil else { return }
        isPlaying.toggle()
    }

    func seek(to seconds: Double) {
        guard current != nil else { return }
        position = min(max(seconds, 0), duration)
    }

    func mini() {
        guard current != nil else { return }
        isMini = true
    }

    func expand() { isMini = false }

    func close() {
        saveProgress()
        current = nil
        isPlaying = false
        isMini = false
        position = 0
        duration = 0
    }

    var currentPage: VideoPage? {
        guard let current else { return nil }
        return current.pages.first { $0.cid == selectedPageID }
    }

    /// 长按加速 / 恢复正常速度
    func applyLongPressSpeed(_ state: Bool) {
        speed = state ? SettingsStore.shared.longPressSpeed : SettingsStore.shared.defaultSpeed
    }
}
