import SwiftUI

/// 首页顶部信息流的四个分段。
enum HomeFeed: String, CaseIterable, Identifiable {
    case recommend = "推荐"
    case popular = "热门"
    case ranking = "排行"
    case live = "直播"
    case movie = "影视"

    var id: String { rawValue }
}

struct HomeView: View {
    @State private var feed: HomeFeed = .recommend
    @State private var videos: [Video] = DemoData.videos
    @State private var liveRooms: [LiveRoomItem] = []
    @State private var isLoading = false
    @State private var isLoadingLive = false

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double:
            return [GridItem(.flexible()), GridItem(.flexible())]
        case .single, .compactSingle:
            return [GridItem(.flexible())]
        }
    }

    /// 影视分段直接使用本地演示数据中「影视」分区的视频。
    private var movieVideos: [Video] {
        BiliService.shared.categories().first { $0.name == "影视" }?.videos ?? []
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    SegmentedPills(items: HomeFeed.allCases, label: { $0.rawValue }, selection: $feed)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    NavigationLink(value: Route.settings) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .frame(width: 38, height: 38)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .appGlass(.circle)
                    .accessibilityLabel("设置")
                }

                feedContent
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .background(WallpaperBackground())
        .task(id: feed) {
            await load()
        }
        .refreshable {
            await load()
        }
    }

    // MARK: - 分段内容

    @ViewBuilder
    private var feedContent: some View {
        switch feed {
        case .recommend, .popular:
            if isLoading && videos.isEmpty {
                ProgressView("正在加载视频…")
                    .frame(maxWidth: .infinity)
                    .padding(60)
            } else {
                videoGrid(videos)
            }
        case .ranking:
            RankingFeedView()
        case .live:
            liveList
        case .movie:
            if movieVideos.isEmpty {
                EmptyStateView(symbol: "film", title: "暂无影视内容", message: "演示数据里暂时没有影视分区视频")
            } else {
                videoGrid(movieVideos)
            }
        }
    }

    private func videoGrid(_ items: [Video]) -> some View {
        LazyVGrid(columns: gridColumns, spacing: 14) {
            ForEach(items) { video in
                VideoCard(video: video)
            }
        }
    }

    @ViewBuilder
    private var liveList: some View {
        if isLoadingLive && liveRooms.isEmpty {
            ProgressView("正在加载直播…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
        } else if liveRooms.isEmpty {
            EmptyStateView(
                symbol: "dot.radiowaves.left.and.right",
                title: "暂无直播",
                message: "下拉刷新或稍后再试"
            )
        } else {
            LazyVStack(spacing: 12) {
                ForEach(liveRooms) { room in
                    NavigationLink(value: Route.live(room)) {
                        GlassCard(cornerRadius: 18) {
                            HStack(spacing: 14) {
                                ZStack(alignment: .bottomLeading) {
                                    CoverImage(url: room.coverURL, cornerRadius: 12)
                                        .frame(width: 118, height: 76)
                                    PillLabel("直播中", symbol: "dot.radiowaves.left.and.right")
                                        .padding(6)
                                }
                                .frame(width: 118, height: 76)

                                VStack(alignment: .leading, spacing: 6) {
                                    Text(room.title)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(2)
                                    Text("\(room.areaName) · \(room.uname)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    if !room.watchedText.isEmpty {
                                        Label(room.watchedText, systemImage: "eye")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(10)
                        }
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
        }
    }

    // MARK: - 数据

    @MainActor
    private func load() async {
        isLoading = true
        defer { isLoading = false }
        switch feed {
        case .recommend:
            videos = await BiliService.shared.recommended()
        case .popular:
            videos = await BiliService.shared.popular()
        case .live:
            isLoadingLive = true
            liveRooms = await BiliService.shared.liveRecommendations()
            isLoadingLive = false
        case .ranking, .movie:
            break
        }
    }
}
