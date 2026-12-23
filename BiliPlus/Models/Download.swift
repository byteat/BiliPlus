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
    var localURL: URL?
    var totalBytes: Int64
    var errorMessage: String?
    /// 该任务对应的分 P cid 与标题
    var pageCID: Int?
    var pageTitle: String?
    /// 下载面板选定的清晰度 qn（精确档位，优先于 quality 文本映射）
    var preferredQN: Int?
    /// 一并下载的离线弹幕文件
    var danmakuURL: URL?
    var downloadDanmaku: Bool = true

    init(
        video: Video,
        quality: String = "720P",
        id: String? = nil,
        state: State = .waiting,
        progress: Double = 0,
        localURL: URL? = nil,
        createdAt: Date = Date(),
        totalBytes: Int64 = 0,
        pageCID: Int? = nil,
        pageTitle: String? = nil,
        errorMessage: String? = nil,
        preferredQN: Int? = nil,
        danmakuURL: URL? = nil,
        downloadDanmaku: Bool = true
    ) {
        self.id = id ?? video.id
        self.video = video
        self.progress = progress
        self.state = state
        self.quality = quality
        self.createdAt = createdAt
        self.localURL = localURL
        self.totalBytes = totalBytes
        self.pageCID = pageCID
        self.pageTitle = pageTitle
        self.errorMessage = errorMessage
        self.preferredQN = preferredQN
        self.danmakuURL = danmakuURL
        self.downloadDanmaku = downloadDanmaku
    }
}
