import SwiftUI

/// 下载管理：真实下载任务、进度、暂停/继续、取消，已完成可离线播放。
struct DownloadsView: View {
    @State private var pendingDelete: DownloadTask?
    @State private var showClearConfirm = false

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
                    ForEach(DownloadManager.shared.groupedFinished) { group in
                        finishedGroup(group)
                    }
                    Button("清除已完成") {
                        showClearConfirm = true
                    }
                    .buttonStyle(.glass)
                }

                if DownloadManager.shared.tasks.isEmpty {
                    EmptyStateView(
                        symbol: "arrow.down.circle",
                        title: "暂无下载任务",
                        message: "在视频播放页点击「下载」即可离线缓存"
                    )
                }

                if !DownloadManager.shared.finishedTasks.isEmpty {
                    VStack(spacing: 4) {
                        Text("保存位置：App 文稿/Downloads（可在「文件」App 的“我的 iPhone → BiliPlus”中查看）")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(16)
            .padding(.bottom, 40)
        }
        .background(WallpaperBackground())
        .navigationTitle("下载管理")
        .navigationBarTitleDisplayMode(.inline)
        .alert("删除已下载视频？", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )) {
            Button("删除", role: .destructive) {
                if let task = pendingDelete { DownloadManager.shared.deleteFinished(task.id) }
                pendingDelete = nil
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("将同时删除本地文件「\(pendingDelete?.video.title ?? "")」，删除后需重新下载。")
        }
        .alert("清除全部已完成下载？", isPresented: $showClearConfirm) {
            Button("清除全部", role: .destructive) { DownloadManager.shared.clearFinished() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将删除 \(DownloadManager.shared.finishedTasks.count) 个已下载视频的本地文件。")
        }
        .edgeSwipeBack()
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
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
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
                        .buttonStyle(.glass)
                        Button(role: .destructive) {
                            DownloadManager.shared.cancel(task.id)
                        } label: {
                            Label("取消", systemImage: "xmark")
                                .font(.caption2)
                        }
                        .buttonStyle(.glass)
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
                        .buttonStyle(.glass)
                        Button(role: .destructive) {
                            DownloadManager.shared.cancel(task.id)
                        } label: {
                            Label("移除", systemImage: "xmark")
                                .font(.caption2)
                        }
                        .buttonStyle(.glass)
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
                        .buttonStyle(.glass)
                    }
                }
            }
            .padding(12)
        }
    }

    private func finishedGroup(_ group: FinishedDownloadGroup) -> some View {
        GlassCard(cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(group.title)
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Text("\(group.tasks.count) 个视频")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                ForEach(group.tasks) { task in
                    // 行内两枚相邻玻璃控件：可播放胶囊 + 删除玻璃圆形（各自玻璃底，不放进 GlassEffectContainer）
                    HStack(spacing: 8) {
                        NavigationLink(value: Route.video(task.video)) {
                            HStack(spacing: 6) {
                                Image(systemName: "play.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(SettingsStore.shared.accent.color)
                                Text(task.quality)
                                    .font(.caption2)
                                    .foregroundStyle(.primary)
                                Text("离线可播放 · \(fileSizeText(task))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 10)
                            .frame(minHeight: 44)
                            .liquidGlassButton(.capsule, insetY: 4)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(PressableButtonStyle())
                        Button(role: .destructive) {
                            pendingDelete = task
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.red)
                                .frame(width: 36, height: 36)
                                .liquidGlassButton(.circle)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel("删除下载 \(task.video.title)")
                    }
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

    private func fileSizeText(_ task: DownloadTask) -> String {
        let bytes = DownloadManager.shared.fileSize(for: task)
        guard bytes > 0 else { return "未知大小" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
