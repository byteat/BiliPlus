import SwiftUI

/// 沉浸式视频卡片：封面铺满整卡，标题与信息叠在底部渐变上（参考用户提供的 PiliPlus 沉浸式布局）。
struct VideoCard: View {
    let video: Video
    /// 稍后再看列表传入：长按菜单把「添加到稍后再看」替换为「删除当前视频」
    var onRemoveFromWatchLater: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var notice: String?
    @State private var noticeTask: Task<Void, Never>?
    @State private var showBlockConfirm = false
    @State private var showShareSheet = false
    @State private var showAISummary = false
    @State private var aiLoading = false
    @State private var aiResult: AIConclusion?

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }
    /// 已观看进度（历史记录或本地播放进度），用于封面底部进度条
    private var watchProgress: Double? { VideoWatchProgress.fraction(for: video) }

    var body: some View {
        NavigationLink(value: Route.video(video)) {
            cardContent
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        // 长按视频卡片：屏蔽 UP 主 / 添加到稍后再看 / 分享 / B 站官方 AI 总结 / 复制 BV 号
        .contextMenu {
            Button(role: .destructive) {
                showBlockConfirm = true
            } label: {
                Label("屏蔽 UP 主", systemImage: "hand.raised.fill")
            }
            if let onRemoveFromWatchLater {
                Button(role: .destructive) {
                    onRemoveFromWatchLater()
                } label: {
                    Label("删除当前视频", systemImage: "trash")
                }
            } else {
                Button {
                    addToWatchLater()
                } label: {
                    Label("添加到稍后再看", systemImage: "clock")
                }
            }
            Button {
                showShareSheet = true
            } label: {
                Label("分享", systemImage: "square.and.arrow.up")
            }
            Button {
                openAISummary()
            } label: {
                Label("AI 总结", systemImage: "sparkles")
            }
            Button {
                copyBVID()
            } label: {
                Label("复制 BV 号", systemImage: "doc.on.doc")
            }
        }
        .confirmationDialog("屏蔽这个 UP 主？", isPresented: $showBlockConfirm, titleVisibility: .visible) {
            Button("屏蔽 \(video.uploader.name)", role: .destructive) { blockUploader() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将把 \(video.uploader.name) 加入黑名单，推荐与评论中不再显示其内容。")
        }
        .sheet(isPresented: $showShareSheet) {
            NativeShareSheet(items: ["\(video.title) — https://www.bilibili.com/video/\(video.bvid)"])
        }
        .sheet(isPresented: $showAISummary) {
            aiSummarySheet
        }
        .overlay(alignment: .bottom) {
            if let notice {
                Text(notice)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.80), in: Capsule())
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                    .transition(.opacity)
                    .allowsHitTesting(false)
                    .accessibilityIdentifier("video-card-notice")
            }
        }
        .onDisappear { noticeTask?.cancel() }
    }

    // MARK: - 长按菜单动作

    @MainActor
    private func showNotice(_ text: String) {
        withAnimation(.easeOut(duration: 0.15)) { notice = text }
        noticeTask?.cancel()
        noticeTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) { notice = nil }
        }
    }

    private func blockUploader() {
        guard AccountStore.shared.isSignedIn else {
            showNotice("请先登录后屏蔽 UP 主")
            return
        }
        let mid = video.uploader.id
        guard mid > 0 else {
            showNotice("该视频缺少 UP 主信息")
            return
        }
        Task { @MainActor in
            let result = await BiliService.shared.blockUser(mid: mid, block: true)
            NSLog("%@", "[VideoCard] block mid=\(mid) ok=\(result.ok) message=\(result.message)")
            showNotice(result.message)
        }
    }

    private func addToWatchLater() {
        guard AccountStore.shared.isSignedIn else {
            showNotice("请先登录后加入稍后再看")
            return
        }
        Task { @MainActor in
            let result = await BiliService.shared.addToWatchLater(aid: video.aid, bvid: video.bvid)
            NSLog("%@", "[VideoCard] watchlater aid=\(video.aid) bvid=\(video.bvid) ok=\(result.ok) message=\(result.message)")
            showNotice(result.message)
        }
    }

    private func copyBVID() {
        UIPasteboard.general.string = video.bvid
        NSLog("%@", "[VideoCard] copy-bvid=\(video.bvid)")
        showNotice("已复制 BV 号：\(video.bvid)")
    }

    private func openAISummary() {
        guard AccountStore.shared.isSignedIn else {
            showNotice("请先登录后查看 AI 总结")
            return
        }
        aiResult = nil
        aiLoading = true
        showAISummary = true
        Task { @MainActor in
            var cid = video.cid
            var upMid = video.uploader.id
            if cid <= 0 {
                if let fresh = await BiliService.shared.video(bvid: video.bvid) {
                    cid = fresh.cid
                    if upMid <= 0 { upMid = fresh.uploader.id }
                }
            }
            let conclusion = await BiliService.shared.aiConclusion(bvid: video.bvid, cid: cid, upMid: upMid, force: true)
            aiLoading = false
            aiResult = conclusion
            NSLog("%@", "[VideoCard] ai-summary bvid=\(video.bvid) cid=\(cid) ok=\(conclusion != nil) summaryLen=\(conclusion?.summary.count ?? 0) outline=\(conclusion?.outline.count ?? 0)")
        }
    }

    private var aiSummarySheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if aiLoading {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("正在获取 B 站 AI 总结…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                    } else if let ai = aiResult {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .foregroundStyle(SettingsStore.shared.accent.color)
                            Text("B 站 AI 总结")
                                .font(.subheadline.weight(.semibold))
                        }
                        if !ai.summary.isEmpty {
                            Text(ai.summary)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !ai.outline.isEmpty {
                            Divider()
                            ForEach(ai.outline) { part in
                                HStack(alignment: .top, spacing: 8) {
                                    Text(timeText(part.timestamp))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(SettingsStore.shared.accent.color)
                                        .frame(width: 42, alignment: .leading)
                                    Text(part.content)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    } else {
                        ContentUnavailableView(
                            "暂无 AI 总结",
                            systemImage: "sparkles",
                            description: Text("B 站没有为这个视频生成 AI 总结，或接口暂时不可用")
                        )
                        .padding(.top, 20)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("AI 总结")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { showAISummary = false }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .accessibilityIdentifier("ai-summary-sheet")
    }

    @ViewBuilder
    private var cardContent: some View {
        switch SettingsStore.shared.cardStyle {
        case .double:
            immersiveCard
        case .single:
            singleLayout
        case .compactSingle:
            compactLayout
        }
    }

    // MARK: - 沉浸式双列卡片

    private var immersiveCard: some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear
                .aspectRatio(1.26, contentMode: .fit)
                .overlay(
                    CoverImage(url: video.coverURL, cornerRadius: 14, expand: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                )
                .clipped()

            LinearGradient(
                colors: [
                    Color.black.opacity(0.0),
                    Color.black.opacity(0.35),
                    Color.black.opacity(0.88),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            // 已观看进度条放在底部渐变之上，避免被压暗遮住；紧贴封面底部
            if let watchProgress, watchProgress > 0.001 {
                WatchProgressBar(fraction: watchProgress)
                    .frame(maxWidth: .infinity)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(isAX ? 3 : 2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)

                // 参考图元数据行：UP 名 + ▶播放量 + · 时长；辅助功能大字号下隐藏次要统计
                if !isAX {
                    HStack(spacing: 5) {
                        if SettingsStore.shared.showUploaderName {
                            Text(video.uploader.name)
                                .multilineTextAlignment(.leading)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if SettingsStore.shared.showViewCount {
                            HStack(spacing: 2) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 8, weight: .bold))
                                Text(video.viewLabel)
                            }
                            .fixedSize()
                        }
                        if video.duration > 0 {
                            Text("· \(video.durationLabel)")
                                .fixedSize()
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.94))
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 单列

    private var singleLayout: some View {
        HStack(alignment: .top, spacing: 12) {
            CoverImage(url: video.coverURL, cornerRadius: 10, progress: watchProgress)
                .frame(width: 148, height: 92)
                .clipped()
                .overlay(alignment: .bottomTrailing) {
                    badge(video.durationLabel).padding(5)
                }
            VStack(alignment: .leading, spacing: 7) {
                Text(video.title)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if SettingsStore.shared.showUploaderName {
                    uploaderRow(size: 20)
                }
                if SettingsStore.shared.showVideoStat && !isAX {
                    statsLine
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }

    /// 紧凑单列：所有统计收在同一行，不折行。
    private var compactLayout: some View {
        HStack(spacing: 10) {
            CoverImage(url: video.coverURL, cornerRadius: 8, progress: watchProgress)
                .frame(width: 120, height: 74)
                .clipped()
                .overlay(alignment: .bottomTrailing) {
                    badge(video.durationLabel).padding(5)
                }
            VStack(alignment: .leading, spacing: 5) {
                Text(video.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 8) {
                    if SettingsStore.shared.showUploaderName {
                        Text(video.uploader.name)
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 2)
                    if !isAX {
                        if SettingsStore.shared.showViewCount {
                            Label(video.viewLabel, systemImage: "play.fill").lineLimit(1)
                        }
                        if SettingsStore.shared.showDanmakuCount {
                            Label(video.danmakuLabel, systemImage: "text.bubble").lineLimit(1)
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }

    // MARK: - 零件

    private func badge(_ text: String, symbol: String? = nil) -> some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).font(.caption2.weight(.semibold)) }
            Text(text).font(.caption2.weight(.semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(.black.opacity(0.58), in: Capsule())
    }

    private func uploaderRow(size: CGFloat) -> some View {
        HStack(spacing: 5) {
            AsyncAvatar(url: video.uploader.face, size: size)
            Text(video.uploader.name)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var statsLine: some View {
        HStack(spacing: 10) {
            if SettingsStore.shared.showViewCount {
                Label(video.viewLabel, systemImage: "play.fill")
            }
            if SettingsStore.shared.showDanmakuCount {
                Label(video.danmakuLabel, systemImage: "text.bubble")
            }
            if !video.relativeDate.isEmpty {
                Text(video.relativeDate)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}
