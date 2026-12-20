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
    @State private var favoriteFolders: [FavoriteFolder] = []
    @State private var showFavoritePicker = false
    @State private var showShareSheet = false
    @State private var loadingFolders = false
    @State private var tags: [String] = []
    @State private var showCoinSheet = false
    @State private var coinAmount = 1
    @State private var coinAlsoLike = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }
    private var displayed: Video { fetched ?? video }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                playerSection
                SegmentedPills(items: DetailTab.allCases, label: { $0.rawValue }, selection: detailTabBinding)
                if tab == .detail {
                    detailSection
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                } else {
                    CommentsView(aid: displayed.aid)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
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
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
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
        .sheet(isPresented: $showShareSheet) {
            NativeShareSheet(
                items: [
                    "\(displayed.title) — https://www.bilibili.com/video/\(displayed.bvid)"
                ]
            )
        }
        .animation(reduceMotion ? nil : MotionToken.ui, value: toast)
        .sheet(isPresented: $showCoinSheet) {
            coinSheet
        }
        .sheet(isPresented: $showFavoritePicker) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(favoriteFolders.enumerated()), id: \.element.id) { index, folder in
                            Button {
                                showFavoritePicker = false
                                actionInFlight = true
                                Task {
                                    let result = await BiliService.shared.favoriteVideo(
                                        aid: displayed.aid,
                                        favorite: true,
                                        folderID: folder.id
                                    )
                                    if result.ok {
                                        favorited = true
                                        await refreshVideo()
                                    }
                                    toast = result.message
                                    actionInFlight = false
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    CoverImage(url: folder.coverURL, cornerRadius: 8)
                                        .frame(width: 64, height: 42)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(folder.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Text("\(folder.mediaCount) 个视频")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableButtonStyle())
                            if index < favoriteFolders.count - 1 {
                                Divider().padding(.leading, 90)
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
                .background(WallpaperBackground())
                .navigationTitle("选择收藏夹")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("取消") { showFavoritePicker = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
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
            tags = await BiliService.shared.videoTags(bvid: video.bvid)
            let aid = displayed.aid > 0 ? displayed.aid : video.aid
            if aid > 0, AccountStore.shared.isSignedIn,
               let relation = await BiliService.shared.videoRelation(aid: aid) {
                liked = relation.liked
                disliked = relation.disliked
                coined = relation.coin > 0
                favorited = relation.favorited
            }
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
        .task(id: toast) {
            // toast 自动消失：2.2 秒后清空，transition 由 .animation(value:) 驱动
            guard let message = toast else { return }
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled, toast == message else { return }
            withAnimation(reduceMotion ? nil : MotionToken.ui) { toast = nil }
        }
        .onDisappear {
            // 返回时若仍是当前视频：收起为 Mini 播放器，AVPlayer 由 PlayerStore 持有，音频继续
            if PlayerStore.shared.current?.id == video.id {
                PlayerStore.shared.mini()
            }
        }
        .sensoryFeedback(.success, trigger: liked) { _, newValue in
            newValue && SettingsStore.shared.vibrationFeedback
        }
        .sensoryFeedback(.success, trigger: coined) { _, newValue in
            newValue && SettingsStore.shared.vibrationFeedback
        }
        .sensoryFeedback(.success, trigger: favorited) { _, newValue in
            newValue && SettingsStore.shared.vibrationFeedback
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
            .appSurfaceBorder(cornerRadius: 14)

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
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 12)], spacing: 16) {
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

    private func refreshVideo() async {
        if let fresh = await BiliService.shared.video(bvid: displayed.bvid) {
            fetched = fresh
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 6) {
            actionButton("点赞", count: displayed.stats.like, systemImage: liked ? "hand.thumbsup.fill" : "hand.thumbsup",
                         active: liked) {
                guard !actionInFlight else { return }
                guard AccountStore.shared.isSignedIn else {
                    toast = "请先登录后点赞"
                    return
                }
                actionInFlight = true
                let target = !liked
                Task {
                    let result = await BiliService.shared.likeVideo(aid: displayed.aid, liked: target)
                    if result.ok {
                        liked = target
                        if liked { disliked = false }
                        await refreshVideo()
                    }
                    toast = result.message
                    actionInFlight = false
                }
            }
            actionButton("点踩", systemImage: disliked ? "hand.thumbsdown.fill" : "hand.thumbsdown",
                         active: disliked) {
                guard !actionInFlight else { return }
                guard AccountStore.shared.isSignedIn else {
                    toast = "请先登录后点踩"
                    return
                }
                let target = !disliked
                actionInFlight = true
                Task {
                    let result = await BiliService.shared.dislikeVideo(aid: displayed.aid, disliked: target)
                    if result.ok {
                        disliked = target
                        if target { liked = false }
                        await refreshVideo()
                    }
                    toast = result.message
                    actionInFlight = false
                }
            }
            actionButton("投币", count: displayed.stats.coin, systemImage: coined ? "bitcoinsign.circle.fill" : "bitcoinsign.circle", active: coined) {
                guard !actionInFlight else { return }
                if coined {
                    toast = "已经投过币了"
                    return
                }
                guard AccountStore.shared.isSignedIn else {
                    toast = "请先登录后投币"
                    return
                }
                coinAmount = 1
                coinAlsoLike = false
                showCoinSheet = true
            }
            actionButton("收藏", count: displayed.stats.favorite, systemImage: favorited ? "star.fill" : "star", active: favorited) {
                guard !actionInFlight else { return }
                guard AccountStore.shared.isSignedIn else {
                    toast = "请先登录后收藏"
                    return
                }
                if favorited {
                    actionInFlight = true
                    Task {
                        let result = await BiliService.shared.favoriteVideo(aid: displayed.aid, favorite: false)
                        if result.ok {
                            favorited = false
                            await refreshVideo()
                        }
                        toast = result.message
                        actionInFlight = false
                    }
                    return
                }
                if SettingsStore.shared.enableQuickFav {
                    actionInFlight = true
                    Task {
                        let result = await BiliService.shared.favoriteVideo(aid: displayed.aid, favorite: true)
                        if result.ok {
                            favorited = true
                            await refreshVideo()
                        }
                        toast = result.message
                        actionInFlight = false
                    }
                } else {
                    loadingFolders = true
                    Task {
                        if AccountStore.shared.profile.mid == 0 {
                            await AccountStore.shared.refreshProfile()
                        }
                        favoriteFolders = await BiliService.shared.favoriteFolders(mid: AccountStore.shared.profile.mid)
                        loadingFolders = false
                        if favoriteFolders.isEmpty {
                            toast = "没有可用的收藏夹"
                        } else if favoriteFolders.count == 1 {
                            let folder = favoriteFolders[0]
                            let result = await BiliService.shared.favoriteVideo(aid: displayed.aid, favorite: true, folderID: folder.id)
                            if result.ok {
                                favorited = true
                                await refreshVideo()
                            }
                            toast = result.message
                        } else {
                            showFavoritePicker = true
                        }
                    }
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
                    let cid = PlayerStore.shared.selectedPageID ?? (displayed.pages.first?.cid ?? displayed.cid)
                    DownloadManager.shared.enqueue(displayed, cid: cid > 0 ? cid : nil, quality: quality)
                    toast = "已开始下载 \(quality)"
                }
            }
            actionButton("分享", systemImage: "square.and.arrow.up", active: false) {
                showShareSheet = true
            }
        }
    }

    private func actionButton(_ title: String, count: Int? = nil, systemImage: String, active: Bool,
                              action: @escaping () -> Void) -> some View {
        return Button(action: action) {
            VStack(spacing: 4) {
                Group {
                    if reduceMotion {
                        Image(systemName: systemImage)
                    } else {
                        Image(systemName: systemImage)
                            .symbolEffect(.bounce, value: active)
                    }
                }
                .font(.system(size: 19, weight: .medium))
                if !isAX {
                    VStack(spacing: 1) {
                        Text(title)
                            .font(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.9)
                        if let count, count > 0 {
                            Text(compactNumber(count))
                                .font(.caption2.monospacedDigit())
                                .lineLimit(1)
                                .minimumScaleFactor(0.9)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(active ? SettingsStore.shared.accent.color : .primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityValue(count.map { compactNumber($0) } ?? "")
        .accessibilityAddTraits(active ? .isSelected : [])
        .buttonStyle(PressableButtonStyle())
        .background(
            Color(uiColor: .tertiarySystemFill),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
    }

    private var coinSheet: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text("《\(displayed.title)》")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                HStack(spacing: 12) {
                    ForEach([1, 2], id: \.self) { amount in
                        Button {
                            coinAmount = amount
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: amount == 1 ? "bitcoinsign.circle" : "bitcoinsign.circle.fill")
                                    .font(.title2)
                                Text("\(amount) 枚硬币")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                Color(uiColor: coinAmount == amount ? .tertiarySystemFill : .secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(
                                        coinAmount == amount ? SettingsStore.shared.accent.color : Color(uiColor: .separator),
                                        lineWidth: coinAmount == amount ? 1.5 : 0.5
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(coinAmount == amount ? .isSelected : [])
                    }
                }
                Toggle("同时点赞", isOn: $coinAlsoLike)
                    .tint(SettingsStore.shared.accent.color)
                    .padding(.horizontal, 4)
                Button {
                    Task { await submitCoin() }
                } label: {
                    HStack(spacing: 6) {
                        if actionInFlight { ProgressView().controlSize(.small) }
                        Text("确认投币")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(SettingsStore.shared.accent.fillColor)
                .disabled(actionInFlight)
                Spacer()
            }
            .padding(18)
            .background(WallpaperBackground())
            .navigationTitle("投币")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { showCoinSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func submitCoin() async {
        guard !actionInFlight else { return }
        actionInFlight = true
        let result = await BiliService.shared.coinVideo(
            aid: displayed.aid,
            multiply: coinAmount,
            alsoLike: coinAlsoLike
        )
        if result.ok {
            coined = true
            if coinAlsoLike { liked = true }
            await refreshVideo()
            await AccountStore.shared.refreshProfile()
        }
        actionInFlight = false
        showCoinSheet = false
        toast = result.message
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
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { descriptionExpanded.toggle() }
                    } label: {
                        Text(descriptionExpanded ? "收起" : "展开更多")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(SettingsStore.shared.accent.color)
                    }
                    .buttonStyle(.plain)
                }

                if !tags.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(tags, id: \.self) { tag in
                                PillLabel(tag, symbol: "number")
                            }
                        }
                    }
                    .scrollClipDisabled()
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
                .appSurfaceBorder(cornerRadius: 12)
            }
        }
    }

    private func isCurrentPage(_ page: VideoPage) -> Bool {
        if let selectedPageID { return selectedPageID == page.cid }
        return page.cid == displayed.pages.first?.cid
    }
}
