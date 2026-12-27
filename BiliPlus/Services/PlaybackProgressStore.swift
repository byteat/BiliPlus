import Foundation

struct PlaybackProgress: Codable, Hashable {
    var seconds: Double
    var duration: Double
    var updatedAt: Date
}

/// 已下载视频的播放进度持久化。每次播放中定期写入，画中画恢复或再次打开时读取。
@MainActor
enum PlaybackProgressStore {
    private static let storageKey = "biliplus.playback.progress"

    private static var cache: [String: PlaybackProgress] = {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([String: PlaybackProgress].self, from: data)
        else { return [:] }
        return decoded
    }()

    static func progress(for video: Video) -> PlaybackProgress? {
        guard let item = cache[video.id], item.seconds > 0 else { return nil }
        // 视频时长变化或进度已接近结尾时不再续播
        guard item.seconds < item.duration - 3 else { return nil }
        return item
    }

    static func save(seconds: Double, duration: Double, for video: Video) {
        // 允许保存到片尾：续播接口 progress(for:) 仍会过滤临近结尾的进度，但封面进度条需要「已看完」也能显示满格
        guard duration > 0, seconds > 0 else { return }
        cache[video.id] = PlaybackProgress(
            seconds: min(seconds, duration),
            duration: duration,
            updatedAt: Date()
        )
        persist()
    }

    /// 封面进度条用：已保存的观看进度比例 0...1（含已看完）。
    static func displayFraction(for video: Video) -> Double? {
        guard let item = cache[video.id], item.duration > 0, item.seconds > 0 else { return nil }
        return min(1, item.seconds / item.duration)
    }

    /// 是否存在任何本地观看进度记录（用于把部分观看过的视频视为已看）。
    static func hasRecord(forID id: String) -> Bool {
        guard let item = cache[id] else { return false }
        return item.seconds > 0
    }

    static func clear(for video: Video) {
        guard cache.removeValue(forKey: video.id) != nil else { return }
        persist()
    }

    private static func persist() {
        guard let data = try? JSONEncoder().encode(cache) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}

/// 封面进度条统一查询：优先取观看历史（服务端/本地记录，含已看完），否则取本地播放进度（含下载/离线）。
@MainActor
enum VideoWatchProgress {
    static func fraction(for video: Video) -> Double? {
        // 服务端/内存历史可能保留旧的 0 进度，和本地真实落盘进度取较大值，
        // 避免「实际能续播、封面进度条却显示未看过」。
        let history = AccountStore.shared.history.first(where: { $0.id == video.id })
            .map { min(max($0.progress, 0), 1) }
        let local = PlaybackProgressStore.displayFraction(for: video)
        switch (history, local) {
        case let (h?, l?): return max(h, l)
        case let (h?, nil): return h
        case let (nil, l?): return l
        case (nil, nil): return nil
        }
    }

    /// 历史条目自带进度（历史页直接用，避免重复查找）。
    static func fraction(forEntry entry: HistoryEntry) -> Double {
        min(max(entry.progress, 0), 1)
    }
}
