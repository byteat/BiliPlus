import Foundation

struct PlaybackProgress: Codable, Hashable {
    var seconds: Double
    var duration: Double
    var updatedAt: Date
}

/// 已下载视频的播放进度持久化。每次播放中定期写入，画中画恢复或再次打开时读取。
@MainActor
enum PlaybackProgressStore {
    private static let storageKey = "biliglass.playback.progress"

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
        guard duration > 0, seconds > 0, seconds < duration - 3 else { return }
        cache[video.id] = PlaybackProgress(
            seconds: seconds,
            duration: duration,
            updatedAt: Date()
        )
        persist()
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
