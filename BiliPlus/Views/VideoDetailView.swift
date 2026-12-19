import SwiftUI
import UIKit

/// 视频详情：播放器 + 弹幕 + 详情/评论分段 + 互动操作 + 分 P 列表
struct VideoDetailView: View {
    let video: Video

    private enum DetailTab: String, CaseIterable, Identifiable {
        case detail = "详情"
        case comments = "评论"
        var id: String { rawValue }
    }

    @State private var tab: DetailTab = .detail
    @State private var fetched: Video?
    @State private var selectedPageID: Int?
    @State private var liked = false
    @State private var disliked = false
    @State private var coined = false
    @State private var favorited = false
    @State private var descriptionExpanded = false
    @State private var toast: String?
    @State private var actionInFlight = false
    @State private var related: [Video] = []
    @State private var showCommentSheet = false
    @State private var aiConclusion: AIConclusion?

    private var displayed: Video { fetched ?? video }

    private var tags: [String] {
        ["液态玻璃", "独立实现", displayed.uploader.name]
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                playerSection
                SegmentedPills(items: DetailTab.allCases, label: { $0.rawValue }, selection: detailTabBinding)
                if tab == .detail {
                    detailSection
                } else {
                    CommentsView(aid: displayed.aid)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 40)
        }
        .background(WallpaperBackground())
        .navigationTitle("视频详情")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .appGlass(.capsule)
                    .padding(.bottom, 26)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showCommentSheet) {
            NavigationStack {
                ScrollView {
                    CommentsView(aid: displayed.aid)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                }
                .background(WallpaperBackground())
                .navigationTitle("评论")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") { showCommentSheet = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .task {
            PlayerStore.shared.play(video)
            if !SettingsStore.shared.autoPlayOnEnter {
                PlayerStore.shared.isPlaying = false
            }
            if PlayerStore.shared.position > 1 {
                toast = "已从上次的 \(timeText(Int(PlayerStore.shared.position))) 继续播放"
            }
            if let fresh = await BiliService.shared.video(bvid: video.bvid) {
                fetched = fresh
            }
            let aid = displayed.aid > 0 ? displayed.aid : video.aid
            if aid > 0 {
                let list = await BiliService.shared.relatedVideos(aid: aid)
                related = list.filter { $0.bvid != displayed.bvid && $0.id != displayed.id }.prefix(8).map { $0 }
            }
            if SettingsStore.shared.enableAI {
                let cid = displayed.cid > 0 ? displayed.cid : (displayed.pages.first?.cid ?? 0)
                aiConclusion = await BiliService.shared.aiConclusion(
                    bvid: displayed.bvid,
                    cid: cid,
                    upMid: displayed.uploader.id
                )
            }
        }
    }

    private var detailTabBinding: Binding<DetailTab> {
        Binding(
            get: { tab },
            set: { newValue in
                if newValue == .comments && SettingsStore.shared.commentSheet {
                    showCommentSheet = true
                } else {
                    tab = newValue
                }
            }
        )
    }

    // MARK: 播放器

    private var playerSection: some View {
        PlayerView(video: displayed)
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: 详情

    private var detailSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(displayed.title)
                    .font(.title3.bold())
                    .foregroundStyle(.primary)

                HStack(spacing: 14) {
                    Label(displayed.viewLabel, systemImage: "play.fill")
                    Label(displayed.danmakuLabel, systemImage: "bubble.left.and.bubble.right")
                    Label(displayed.relativeDate.isEmpty ? "刚刚" : displayed.relativeDate, systemImage: "clock")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            NavigationLink(value: Route.user(displayed.uploader)) {
                HStack(spacing: 10) {
                    AsyncAvatar(url: displayed.uploader.face, size: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(displayed.uploader.name)
                            .font(.subheadline.weight(.semibold))
                        Text("UP 主 · 点击进入空间")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.primary.opacity(0.05), lineWidth: 0.5)
            )

            actionButtons
            descriptionCard

            if SettingsStore.shared.enableAI, let aiConclusion {
                aiSection(aiConclusion)
            }

            if displayed.pages.count > 1 {
                pagesSection
            }

            if !related.isEmpty {
                relatedSection
            }
        }
    }

    private func aiSection(_ ai: AIConclusion) -> some View {
        GlassCard(cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(SettingsStore.shared.accent.color)
                    Text("AI 总结")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                }
                if !ai.summary.isEmpty {
                    Text(ai.summary)
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.88))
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
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var relatedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "相关推荐")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 16) {
                ForEach(related) { video in
                    VideoCard(video: video)
                }
            }
        }
    }

    private var downloadTask: DownloadTask? {
        DownloadManager.shared.task(for: displayed)
    }

    private var downloadTitle: String {
        guard let task = downloadTask else { return "下载" }
        switch task.state {
        case .finished: return "已下载"
        case .downloading: return "\(Int(task.progress * 100))%"
        case .paused: return "已暂停"
        case .failed: return "重试"
        case .waiting: return "等待"
        }
    }

    private var downloadSymbol: String {
        guard let task = downloadTask else { return "arrow.down.circle" }
        switch task.state {
        case .finished: return "checkmark.circle.fill"
        case .downloading: return "arrow.down.circle.fill"
        case .failed: return "arrow.clockwise.circle"
        case .waiting, .paused: return "pause.circle"
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 6) {
            actionButton("点赞", systemImage: liked ? "hand.thumbsup.fill" : "hand.thumbsup",
                         active: liked) {
                guard !actionInFlight else { return }
                actionInFlight = true
                let target = !liked
                Task {
                    let result = await BiliService.shared.likeVideo(aid: displayed.aid, liked: target)
                    if result.ok {
                        liked = target
                        if liked { disliked = false }
                    }
                    toast = result.message
                    actionInFlight = false
                }
            }
            actionButton("点踩", systemImage: disliked ? "hand.thumbsdown.fill" : "hand.thumbsdown",
                         active: disliked) {
                disliked.toggle()
                if disliked { liked = false }
                toast = disliked ? "已点踩" : "已取消点踩"
            }
            actionButton("投币", systemImage: coined ? "bitcoinsign.circle.fill" : "bitcoinsign.circle", active: coined) {
                guard !actionInFlight else { return }
                if coined {
                    toast = "已经投过币了"
                    return
                }
                actionInFlight = true
                Task {
                    let result = await BiliService.shared.coinVideo(aid: displayed.aid)
                    if result.ok { coined = true }
                    toast = result.message
                    actionInFlight = false
                }
            }
            actionButton("收藏", systemImage: favorited ? "star.fill" : "star", active: favorited) {
                guard !actionInFlight else { return }
                actionInFlight = true
                let target = !favorited
                Task {
                    let result = await BiliService.shared.favoriteVideo(aid: displayed.aid, favorite: target)
                    if result.ok { favorited = target }
                    toast = result.message
                    actionInFlight = false
                }
            }
            actionButton(downloadTitle, systemImage: downloadSymbol, active: downloadTask != nil) {
                if let task = downloadTask {
                    if task.state == .failed || task.state == .paused {
                        DownloadManager.shared.pause(task.id)
                        toast = "重新开始下载"
                    } else if task.state == .finished {
                        toast = "已下载，可离线播放"
                    } else if task.state == .downloading {
                        DownloadManager.shared.pause(task.id)
                        toast = "已暂停下载"
                    } else {
                        toast = "已在下载队列中"
                    }
                } else {
                    let quality = SettingsStore.shared.downloadQuality
                    DownloadManager.shared.enqueue(displayed, quality: quality)
                    toast = "已开始下载 \(quality)"
                }
            }
            actionButton("分享", systemImage: "square.and.arrow.up", active: false) {
                let link = "https://www.bilibili.com/video/\(displayed.bvid)"
                UIPasteboard.general.string = link
                toast = "视频链接已复制"
            }
        }
    }

    private func actionButton(_ title: String, systemImage: String, active: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 19, weight: .medium))
                    .symbolEffect(.bounce, value: active)
                Text(title)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(active ? SettingsStore.shared.accent.color : .primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .appGlass(.capsule)
    }

    private var descriptionCard: some View {
        GlassCard(cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text(displayed.description)
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.85))
                    .lineLimit(descriptionExpanded ? nil : 3)

                if displayed.description.count > 60 {
                    Button {
                        withAnimation { descriptionExpanded.toggle() }
                    } label: {
                        Text(descriptionExpanded ? "收起" : "展开更多")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(SettingsStore.shared.accent.color)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    ForEach(tags, id: \.self) { tag in
                        PillLabel(tag, symbol: "number")
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var pagesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "分 P 列表（\(displayed.pages.count)）")
            ForEach(displayed.pages) { page in
                Button {
                    selectedPageID = page.cid
                    PlayerStore.shared.play(displayed, pageID: page.cid)
                    toast = "正在播放 \(page.part)"
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isCurrentPage(page)
                              ? "play.circle.fill" : "play.circle")
                        Text("P\(page.page) \(page.part)")
                            .font(.subheadline)
                            .lineLimit(1)
                        Spacer()
                        Text(timeText(page.duration))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.primary.opacity(0.05), lineWidth: 0.5)
                )
            }
        }
    }

    private func isCurrentPage(_ page: VideoPage) -> Bool {
        if let selectedPageID { return selectedPageID == page.cid }
        return page.cid == displayed.pages.first?.cid
    }
}
