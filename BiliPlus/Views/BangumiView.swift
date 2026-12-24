import SwiftUI
import Combine

private struct BangumiCategory: Identifiable, Hashable {
    let id: Int
    let name: String
}

/// 首页「影视」分段：番剧 / 国创 / 综艺 / 电影 / 电视剧 / 纪录片 真实索引
struct MovieFeedView: View {
    var fixedCategoryID: Int? = nil
    @State private var category: BangumiCategory
    @State private var items: [BangumiItem] = []
    @State private var page = 1
    @State private var hasNext = false
    @State private var isLoading = true
    @State private var followed = false
    @State private var followBusy = false
    @State private var notice = ""
    @State private var showNotice = false
    @State private var isLoadingMore = false
    @State private var loadError = ""

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    init(fixedCategoryID: Int? = nil) {
        self.fixedCategoryID = fixedCategoryID
        // 「番剧」分段固定 season_type=1；「影视」分段用官方影视索引 index_type，默认落在电影（2）
        let initialID = fixedCategoryID ?? 2
        let name = Self.categories.first { $0.id == initialID }?.name ?? "电影"
        _category = State(initialValue: BangumiCategory(id: initialID, name: name))
    }

    /// 影视索引 index_type：102 全部 / 2 电影 / 5 电视剧 / 3 纪录片 / 7 综艺（与 PiliPlus 影视索引一致）
    private static let categories: [BangumiCategory] = [
        BangumiCategory(id: 102, name: "全部"),
        BangumiCategory(id: 2, name: "电影"),
        BangumiCategory(id: 5, name: "电视剧"),
        BangumiCategory(id: 3, name: "纪录片"),
        BangumiCategory(id: 7, name: "综艺"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if fixedCategoryID == nil {
                SegmentedPills(items: Self.categories, label: { $0.name }, selection: $category)
            }

            if isLoading && items.isEmpty {
                ProgressView("正在加载\(category.name)…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
            } else if items.isEmpty, !loadError.isEmpty {
                VStack(spacing: 12) {
                    EmptyStateView(
                        symbol: "wifi.exclamationmark",
                        title: "加载失败",
                        message: loadError
                    )
                    Button("重试") {
                        Task { await load(reset: true) }
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)
                }
            } else if items.isEmpty {
                EmptyStateView(
                    symbol: "film",
                    title: "暂无内容",
                    message: "换个分类看看"
                )
            } else {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(items) { item in
                        NavigationLink(value: Route.bangumi(item)) {
                            posterCard(item)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }

                if !loadError.isEmpty {
                    Text(loadError)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }

                if hasNext || !loadError.isEmpty {
                    Button {
                        Task { await loadMore() }
                    } label: {
                        HStack(spacing: 6) {
                            if isLoadingMore { ProgressView().controlSize(.small) }
                            Text(isLoadingMore ? "加载中…" : "加载更多")
                                .font(.caption.weight(.medium))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .contentShape(Capsule())
                    }
                    // 加载更多：原生玻璃胶囊（按下/长按由系统交互式玻璃回应）
                    .buttonStyle(.glass)
                    .tint(.primary)
                    .disabled(isLoadingMore)
                }
            }
        }
        .task(id: category.id) { await load(reset: true) }
    }

    private func posterCard(_ item: BangumiItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // 与首页/动态网格相同的稳定写法：先定 3:4 格子尺寸再 overlay 图片，避免 fill 按原图尺寸撑开
            Color.clear
                .aspectRatio(3 / 4, contentMode: .fit)
                .overlay(
                    CoverImage(url: item.coverURL, cornerRadius: 12, expand: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if !item.badge.isEmpty {
                        Text(item.badge)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 3)
                            .background(.black.opacity(0.55), in: Capsule())
                            .padding(6)
                    }
                }
            Text(item.title)
                .font(.caption.weight(.semibold))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if !item.indexShow.isEmpty {
                Text(item.indexShow)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @MainActor
    private func load(reset: Bool) async {
        if reset {
            isLoading = true
            loadError = ""
            page = 1
            items = []
            hasNext = false
        } else {
            isLoadingMore = true
            loadError = ""
        }
        defer {
            isLoading = false
            isLoadingMore = false
        }
        let result: BangumiIndexPage
        if fixedCategoryID != nil {
            result = await BiliService.shared.pgcIndex(seasonType: fixedCategoryID ?? 1, page: page)
        } else {
            result = await BiliService.shared.pgcIndex(indexType: category.id, page: page)
        }
        if result.failed {
            if reset {
                items = []
                loadError = "网络异常或接口风控，请稍后重试"
            } else {
                loadError = "加载更多失败，请稍后重试"
            }
            hasNext = !reset && hasNext
            if !reset { page = max(1, page - 1) }
            return
        }
        if reset {
            items = result.items
        } else {
            let existing = Set(items.map(\.id))
            items.append(contentsOf: result.items.filter { !existing.contains($0.id) })
        }
        hasNext = result.hasNext
    }

    @MainActor
    private func loadMore() async {
        guard !isLoadingMore else { return }
        guard hasNext || !loadError.isEmpty else { return }
        if hasNext { page += 1 }
        await load(reset: false)
    }
}

// MARK: - 番剧详情与选集播放

struct BangumiDetailView: View {
    let item: BangumiItem

    @State private var season: BangumiSeason?
    @State private var selectedEpisodeID: Int?
    @State private var isLoading = true
    @State private var followed = false
    @State private var followBusy = false
    @State private var notice = ""
    @State private var showNotice = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isLoading && season == nil {
                    ProgressView("正在加载番剧信息…")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 80)
                } else if let season {
                    playerSection(season)
                    infoSection(season)
                    episodesSection(season)
                    if let episode = currentEpisode(season), episode.aid > 0 {
                        // 影视 / 番剧评论区：使用当前剧集 aid 拉取真实评论
                        CommentsView(aid: episode.aid, showsHeader: true)
                            .id("bangumi-comments-\(season.id)-\(episode.id)-\(episode.aid)")
                    }
                } else {
                    EmptyStateView(
                        symbol: "film",
                        title: "无法加载番剧",
                        message: "请检查网络后重试"
                    )
                    Button("重新加载") {
                        Task { await load() }
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 40)
        }
        .background(WallpaperBackground())
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
        .task {
            await load()
        }
        .onReceive(NotificationCenter.default.publisher(for: .biliPlusNextEpisode)) { notification in
            guard let season, let endedID = notification.object as? Int else { return }
            guard let index = season.episodes.firstIndex(where: { $0.id == endedID }),
                  index + 1 < season.episodes.count else { return }
            select(season.episodes[index + 1], season: season)
        }
        .onDisappear {
            // 离开影视/番剧详情页立即停止播放并释放，避免从动态「追番」进入后返回仍继续发声
            PlayerStore.shared.close()
        }
    }

    @ViewBuilder
    private func playerSection(_ season: BangumiSeason) -> some View {
        if let episode = currentEpisode(season) {
            PlayerView(
                video: episodeVideo(episode, season: season),
                pgcEpisode: episode,
                seasonID: season.id
            )
            .id("\(season.id)-\(episode.id)")
            // 影视 / 番剧播放器与普通视频一致：左右贴屏幕边缘，宽高比跟随实际视频流
            .aspectRatio(PlayerStore.shared.streamAspectRatio ?? (16 / 9), contentMode: .fit)
            .padding(.horizontal, -14)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("pgc-player-edge-to-edge")
        } else {
            EmptyStateView(
                symbol: "play.slash",
                title: "暂无可播放剧集",
                message: "该番剧还没有公开剧集"
            )
        }
    }

    private func infoSection(_ season: BangumiSeason) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(season.title)
                .font(.title3.bold())
            HStack(spacing: 8) {
                if season.score > 0 {
                    PillLabel(String(format: "%.1f 分", season.score), symbol: "star.fill")
                }
                ForEach(Array(season.areas.prefix(2)), id: \.self) { area in
                    PillLabel(area)
                }
                PillLabel("全 \(season.episodes.count) 话", symbol: "rectangle.stack")
                Spacer()
                // 追番开关：未追番为通透玻璃次级按钮；已追番为强调色玻璃主按钮（native prominent glass）
                if followed {
                    Button {
                        toggleFollow(season)
                    } label: {
                        Label("已追番", systemImage: "checkmark")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.glassProminent)
                    // 跟随深浅色取更亮的强调色，深色下不再使用偏暗的浅色填充色
                    .tint(SettingsStore.shared.accent.color)
                    .disabled(followBusy)
                } else {
                    Button {
                        toggleFollow(season)
                    } label: {
                        Label("追番", systemImage: "plus")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)
                    .disabled(followBusy)
                }
            }
            if !season.evaluate.isEmpty {
                GlassCard(cornerRadius: 16) {
                    Text(season.evaluate)
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.85))
                        .lineLimit(5)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func episodesSection(_ season: BangumiSeason) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "选集（\(season.episodes.count)）")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                ForEach(season.episodes) { episode in
                    let selected = currentEpisode(season)?.id == episode.id
                    Button {
                        select(episode, season: season)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(episode.title)
                                .font(.caption.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                            if !episode.longTitle.isEmpty {
                                Text(episode.longTitle)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(nil)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .foregroundStyle(selected ? SettingsStore.shared.accent.color : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    // 选集格：常态通透玻璃，当前集用强调色轻染 + 强调色文字；点按/长按由系统原生玻璃反馈
                    .buttonStyle(.glass)
                    .buttonBorderShape(.roundedRectangle(radius: 14))
                    // 未选中用 primary 保持中性玻璃与主色文字；当前集强调色轻染 + 强调色文字
                    .tint(selected ? SettingsStore.shared.accent.color.opacity(0.35) : .primary)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private func toggleFollow(_ season: BangumiSeason) {
        guard !followBusy else { return }
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后追番"
            showNotice = true
            return
        }
        followBusy = true
        let target = !followed
        Task {
            let result = await BiliService.shared.followPGC(seasonID: season.id, follow: target)
            if result.ok { followed = target }
            notice = result.message
            showNotice = true
            followBusy = false
        }
    }

    private func currentEpisode(_ season: BangumiSeason) -> BangumiEpisode? {
        if let selectedEpisodeID,
           let episode = season.episodes.first(where: { $0.id == selectedEpisodeID }) {
            return episode
        }
        return season.episodes.first
    }

    private func select(_ episode: BangumiEpisode, season: BangumiSeason) {
        selectedEpisodeID = episode.id
        let video = episodeVideo(episode, season: season)
        PlayerStore.shared.play(video, pageID: episode.cid > 0 ? episode.cid : nil)
    }

    private func episodeVideo(_ episode: BangumiEpisode, season: BangumiSeason) -> Video {
        Video(
            bvid: episode.bvid.isEmpty ? "ep-\(episode.id)" : episode.bvid,
            aid: episode.aid,
            cid: episode.cid,
            title: episode.displayTitle.isEmpty ? season.title : episode.displayTitle,
            coverURL: episode.coverURL.isEmpty ? season.coverURL : episode.coverURL,
            description: season.evaluate,
            duration: episode.duration,
            uploader: Uploader(name: season.title),
            stats: VideoStats()
        )
    }

    @MainActor
    private func load() async {
        isLoading = true
        defer { isLoading = false }
        season = await BiliService.shared.pgcSeason(seasonID: item.id)
        // 追番状态直接取详情接口的 user_status.follow（旧实现只在「我的追番」第一页里查找，追番超过 20 条会误判未追番）
        if let season {
            followed = season.followed
        }
        if let season, let first = season.episodes.first {
            selectedEpisodeID = first.id
            PlayerStore.shared.play(episodeVideo(first, season: season),
                                    pageID: first.cid > 0 ? first.cid : nil)
        }
    }
}
