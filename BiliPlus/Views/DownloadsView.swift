import SwiftUI

/// 下载管理：真实下载任务、进度、暂停/继续、取消，已完成可离线播放。
struct DownloadsView: View {
    @State private var pendingDelete: DownloadTask?
    @State private var showClearConfirm = false
    @State private var refreshingDanmakuID: String?
    @State private var danmakuNotice: String?

    var body: some View {
        Group {
            if DownloadManager.shared.tasks.isEmpty {
                // 无任务时提示以整屏（含导航栏下方与底部安全区）为基准水平、垂直居中，不出现滚动条。
                // GeometryReader 默认把子视图放在左上角，必须再包一层与 geo 等大的居中 frame，
                // 否则宽度收窄 48pt 后整体会向左偏 24pt。
                GeometryReader { geo in
                    EmptyStateView(
                        symbol: "arrow.down.circle",
                        title: "暂无下载任务",
                        message: "在视频播放页点击「下载」即可离线缓存"
                    )
                    .frame(width: max(geo.size.width - 48, 0))
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
                }
                .ignoresSafeArea()
                .accessibilityIdentifier("downloads-empty-state")
            } else {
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
            }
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
        .alert("提示", isPresented: Binding(
            get: { danmakuNotice != nil },
            set: { if !$0 { danmakuNotice = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(danmakuNotice ?? "")
        }
        .edgeSwipeBack()
    }

    private func finishedRow(_ task: DownloadTask) -> some View {
        HStack(spacing: 10) {
            NavigationLink(value: Route.video(task.video)) {
                HStack(spacing: 10) {
                    CoverImage(url: task.video.coverURL, cornerRadius: 8)
                        .frame(width: 74, height: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(task.video.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                        HStack(spacing: 6) {
                            Text(task.video.uploader.name.isEmpty ? "UP 主" : task.video.uploader.name)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Text(task.video.durationLabel)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(task.quality)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(SettingsStore.shared.accent.color)
                        }
                        Text(fileSizeText(task))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())

            Button {
                Task {
                    guard refreshingDanmakuID != task.id else { return }
                    refreshingDanmakuID = task.id
                    let count = await DownloadManager.shared.refreshDanmaku(task.id)
                    refreshingDanmakuID = nil
                    danmakuNotice = "弹幕已更新，共 \(count) 条"
                }
            } label: {
                if refreshingDanmakuID == task.id {
                    ProgressView().controlSize(.small).frame(width: 36, height: 36)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                }
            }
            .buttonStyle(PressableButtonStyle())
            .liquidGlassButton(.circle)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .disabled(refreshingDanmakuID != nil)
            .accessibilityLabel("更新弹幕 \(task.video.title)")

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
        .padding(.vertical, 4)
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
                    finishedRow(task)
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

struct DownloadRequest: Identifiable {
    let id = UUID()
    let video: Video
    let cid: Int?
}

/// 下载清晰度选择面板：真实 playStream.qualities + 会员档「大」图标 + 同时下载弹幕开关
struct DownloadQualitySheet: View {
    let request: DownloadRequest
    @Environment(\.dismiss) private var dismiss
    @State private var qualities: [PlayQuality] = []
    @State private var selectedQN: Int = 64
    @State private var withDanmaku = true
    @State private var loading = true

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if loading {
                    ProgressView("正在获取可用清晰度…")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 30)
                } else {
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(qualities) { quality in
                                let selected = selectedQN == quality.qn
                                Button {
                                    selectedQN = quality.qn
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                            .font(.subheadline)
                                            .foregroundStyle(selected ? SettingsStore.shared.accent.color : .secondary)
                                        Text(quality.label)
                                            .font(.body)
                                            .foregroundStyle(.primary)
                                        Spacer(minLength: 8)
                                        if quality.requiresVip {
                                            VipBigBadge(size: 18)
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 46)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if quality != qualities.last {
                                    Divider().padding(.leading, 44)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Divider()
                Toggle("同时下载弹幕", isOn: $withDanmaku)
                    .font(.body)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .background(WallpaperBackground())
            .navigationTitle("下载设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("开始下载") {
                        let label = qualities.first { $0.qn == selectedQN }?.label
                        DownloadManager.shared.enqueue(
                            request.video,
                            cid: request.cid,
                            quality: label ?? SettingsStore.shared.downloadQuality,
                            preferredQN: selectedQN,
                            downloadDanmaku: withDanmaku
                        )
                        dismiss()
                    }
                    .disabled(loading)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .task {
            let stream = await BiliService.shared.playStream(for: request.video, cid: request.cid)
            let list = stream?.qualities ?? [
                PlayQuality(qn: 80, label: "1080P"),
                PlayQuality(qn: 64, label: "720P"),
                PlayQuality(qn: 32, label: "480P"),
                PlayQuality(qn: 16, label: "360P"),
            ]
            qualities = list
            selectedQN = list.first { $0.label == SettingsStore.shared.downloadQuality }?.qn
                ?? list.first { $0.qn == 64 }?.qn ?? list.first?.qn ?? 64
            loading = false
        }
    }
}
