import SwiftUI

/// 下载管理：进行中任务进度/暂停/取消，已完成按视频分组（官网 1072）
struct DownloadsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if !DownloadManager.shared.activeTasks.isEmpty {
                    SectionHeader(title: "进行中（\(DownloadManager.shared.activeTasks.count)）")
                    ForEach(DownloadManager.shared.activeTasks) { task in
                        activeRow(task)
                    }
                }

                if !DownloadManager.shared.finishedTasks.isEmpty {
                    SectionHeader(title: "已完成（\(DownloadManager.shared.finishedTasks.count)）")
                    ForEach(DownloadManager.shared.groupedFinished.indices, id: \.self) { index in
                        finishedGroup(DownloadManager.shared.groupedFinished[index])
                    }
                    Button("清除已完成") {
                        DownloadManager.shared.clearFinished()
                    }
                    .buttonStyle(.glass)
                }

                if DownloadManager.shared.tasks.isEmpty {
                    EmptyStateView(
                        symbol: "arrow.down.circle",
                        title: "暂无下载任务",
                        message: "点击下方按钮添加演示任务，观察进度与队列推进"
                    )
                }

                Button("添加演示下载") {
                    let video = DemoData.videos[DownloadManager.shared.tasks.count % DemoData.videos.count]
                    DownloadManager.shared.enqueue(video)
                }
                .buttonStyle(.glass)
            }
            .padding(16)
            .padding(.bottom, 40)
        }
        .background(WallpaperBackground())
        .navigationTitle("下载管理")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await pumpDownloads()
        }
    }

    @MainActor
    private func pumpDownloads() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(500))
            DownloadManager.shared.tick()
        }
    }

    @ViewBuilder
    private func activeRow(_ task: DownloadTask) -> some View {
        GlassCard(cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    CoverImage(url: task.video.coverURL, cornerRadius: 8)
                        .frame(width: 74, height: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(task.video.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Text("\(task.quality) · \(stateLabel(task.state))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                ProgressView(value: task.progress)
                    .tint(SettingsStore.shared.accent.color)

                HStack {
                    Text("\(Int(task.progress * 100))%")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        DownloadManager.shared.pause(task.id)
                    } label: {
                        Label(task.state == .paused ? "继续" : "暂停",
                              systemImage: task.state == .paused ? "play.fill" : "pause.fill")
                            .font(.caption2)
                    }
                    .buttonStyle(.glass)
                    Button(role: .destructive) {
                        DownloadManager.shared.cancel(task.id)
                    } label: {
                        Label("取消", systemImage: "xmark")
                            .font(.caption2)
                    }
                    .buttonStyle(.glass)
                }
            }
            .padding(12)
        }
    }

    private func finishedGroup(_ group: (key: String, tasks: [DownloadTask])) -> some View {
        GlassCard(cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(group.key)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Spacer()
                    Text("\(group.tasks.count) 个分 P")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                ForEach(group.tasks) { task in
                    HStack(spacing: 6) {
                        Image(systemName: "film")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(task.quality)
                            .font(.caption2)
                        Spacer()
                        Image(systemName: "checkmark")
                            .font(.caption2)
                            .foregroundStyle(.green)
                    }
                    .padding(.leading, 12)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func stateLabel(_ state: DownloadTask.State) -> String {
        switch state {
        case .waiting: return "等待中"
        case .downloading: return "下载中"
        case .paused: return "已暂停"
        case .finished: return "已完成"
        case .failed: return "失败"
        }
    }
}
