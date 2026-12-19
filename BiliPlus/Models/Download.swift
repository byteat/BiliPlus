import Foundation

struct DownloadTask: Identifiable, Hashable {
    enum State: String, Hashable {
        case waiting, downloading, paused, finished, failed
    }

    let id: String
    let video: Video
    var progress: Double
    var state: State
    var quality: String
    let createdAt: Date

    init(video: Video, quality: String = "1080P") {
        id = video.id + "-" + UUID().uuidString.prefix(6)
        self.video = video
        progress = 0
        state = .waiting
        self.quality = quality
        createdAt = Date()
    }
}
