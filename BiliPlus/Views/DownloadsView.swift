import SwiftUI

/// 下载管理：真实下载任务、进度、暂停/继续、取消，已完成可离线播放。
struct DownloadsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if !DownloadManager.shared.activeDownloads.isEmpty {
                    SectionHeader(title: "进行中（\(DownloadManager.shared.activeDownloads.count)）")
                    ForEach(DownloadManager.shared.activeDownloads) { task in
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
                    .buttonStyle(.bordered)
                }

                if DownloadManager.shared.tasks.isEmpty {
                    EmptyStateView(
                        symbol: "arrow.down.circle",
                        title: "暂无下载任务",
                        message: "在视频播放页点击「下载」即可离线缓存"
                    )
                }
            }
            .padding(16)
            .padding(.bottom, 40)
        }
        .background(WallpaperBackground())
        .navigationTitle("下载管理")
        .navigationBarTitleDisplayMode(.inline)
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
                        if let error = task.errorMessage {
                            Text(error)
                                .font(.caption2)
                                .foregroundStyle(.red)
                                .lineLimit(2)
                        }
                    }
                    Spacer()
                }

                if task.state == .downloading || task.state == .paused {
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
                        .buttonStyle(.bordered)
                        Button(role: .destructive) {
                            DownloadManager.shared.cancel(task.id)
                        } label: {
                            Label("取消", systemImage: "xmark")
                                .font(.caption2)
                        }
                        .buttonStyle(.bordered)
                    }
                } else if task.state == .failed {
                    HStack {
                        Spacer()
                        Button {
                            DownloadManager.shared.pause(task.id)
                        } label: {
                            Label("重试", systemImage: "arrow.clockwise")
                                .font(.caption2)
                        }
                        .buttonStyle(.bordered)
                        Button(role: .destructive) {
                            DownloadManager.shared.cancel(task.id)
                        } label: {
                            Label("移除", systemImage: "xmark")
                                .font(.caption2)
                        }
                        .buttonStyle(.bordered)
                    }
                } else {
                    HStack {
                        ProgressView().controlSize(.small)
                        Text("等待中…")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(role: .destructive) {
                            DownloadManager.shared.cancel(task.id)
                        } label: {
                            Text("取消").font(.caption2)
                        }
                        .buttonStyle(.bordered)
                    }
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
                    Text("\(group.tasks.count) 个视频")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                ForEach(group.tasks) { task in
                    NavigationLink(value: Route.video(task.video)) {
                        HStack(spacing: 6) {
                            Image(systemName: "play.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(SettingsStore.shared.accent.color)
                            Text(task.quality)
                                .font(.caption2)
                            Text("离线可播放")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.leading, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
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
