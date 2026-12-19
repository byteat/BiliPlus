import SwiftUI

@MainActor
@Observable
final class DownloadManager {
    static let shared = DownloadManager()

    var tasks: [DownloadTask] = []

    var activeTasks: [DownloadTask] { tasks.filter { $0.state != .finished } }
    var finishedTasks: [DownloadTask] { tasks.filter { $0.state == .finished } }

    /// 官网 1072：已完成按视频分组，同一视频的多个分 P 折成一行
    var groupedFinished: [(key: String, tasks: [DownloadTask])] {
        let grouped = Dictionary(grouping: finishedTasks) { $0.video.id }
        return grouped.map { key, value in
            (key: value.first?.video.title ?? key, tasks: value)
        }.sorted { $0.key < $1.key }
    }

    func enqueue(_ video: Video, quality: String = "1080P") {
        guard !tasks.contains(where: { $0.video.id == video.id && $0.state != .finished }) else { return }
        tasks.append(DownloadTask(video: video, quality: quality))
        if tasks.count == 1 { startNext() }
    }

    func startNext() {
        guard let index = tasks.firstIndex(where: { $0.state == .waiting }) else { return }
        tasks[index].state = .downloading
    }

    func pause(_ id: String) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        if tasks[index].state == .downloading {
            tasks[index].state = .paused
            startNext()
        } else if tasks[index].state == .paused {
            tasks[index].state = .waiting
            startNext()
        }
    }

    func cancel(_ id: String) {
        tasks.removeAll { $0.id == id }
        startNext()
    }

    func clearFinished() { tasks.removeAll { $0.state == .finished } }

    /// 视频是否已下载完成（只有已下载视频才自动保存/恢复播放进度）
    func isDownloaded(_ video: Video) -> Bool {
        tasks.contains { $0.video.id == video.id && $0.state == .finished }
    }

    /// 演示用：让队列在界面上真实推进，方便观察下载/恢复逻辑
    func tick() {
        for index in tasks.indices where tasks[index].state == .downloading {
            tasks[index].progress += 0.035
            if tasks[index].progress >= 1 {
                tasks[index].progress = 1
                tasks[index].state = .finished
            }
        }
        if tasks.contains(where: { $0.state == .finished }) { startNext() }
    }
}
