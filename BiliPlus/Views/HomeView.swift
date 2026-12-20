import SwiftUI
import UIKit

/// 首页顶部信息流分段（与 PiliPlus 一致：推荐 / 热门 / 排行 / 直播 / 影视）
enum HomeFeed: String, CaseIterable, Identifiable {
    case recommend = "推荐"
    case popular = "热门"
    case ranking = "排行"
    case live = "直播"
    case movie = "影视"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recommend: return L10n.t("推荐", "For You", traditional: "推薦")
        case .popular: return L10n.t("热门", "Popular", traditional: "熱門")
        case .ranking: return L10n.t("排行", "Ranking", traditional: "排行")
        case .live: return L10n.t("直播", "Live", traditional: "直播")
        case .movie: return L10n.t("影视", "Anime & Movies", traditional: "影視")
        }
    }
}

struct HomeView: View {
    @State private var feed: HomeFeed = HomeFeed(rawValue: SettingsStore.shared.homeDefaultTab) ?? .recommend
    @State private var videos: [Video] = []
    @State private var liveRooms: [LiveRoomItem] = []
    @State private var isLoading = false
    @State private var isLoadingLive = false
    @State private var loadedFeeds: Set<HomeFeed> = []
    @Namespace private var tabNamespace

    private var visibleFeeds: [HomeFeed] {
        let order = SettingsStore.shared.homeFeedOrder
            .split(separator: ",")
            .compactMap { HomeFeed(rawValue: String($0).trimmingCharacters(in: .whitespaces)) }
        let disabled = Set(
            SettingsStore.shared.homeFeedDisabled
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespaces) }
        )
        let base = order.isEmpty ? HomeFeed.allCases : order
        let isVisible: (HomeFeed) -> Bool = { feed in
            if disabled.contains(feed.rawValue) { return false }
            if feed == .live && !SettingsStore.shared.showLiveOnHome { return false }
            return true
        }
        let ordered = base.filter(isVisible)
        let missing = HomeFeed.allCases.filter { !base.contains($0) && isVisible($0) }
        return ordered + missing
    }

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double:
            return [GridItem(.adaptive(minimum: 165), spacing: 12)]
        case .single, .compactSingle:
            return [GridItem(.flexible())]
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12, pinnedViews: []) {
                header
                feedContent
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(WallpaperBackground())
        .task(id: feed) {
            if loadedFeeds.contains(feed) && !SettingsStore.shared.refreshOnLaunch {
                return
            }
            await load()
            loadedFeeds.insert(feed)
        }
        .refreshable {
            await load()
        }
    }

    // MARK: - 顶栏（PiliPlus 布局：搜索框 + 头像 + 下划线标签）

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                NavigationLink(value: Route.search) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text(SettingsStore.shared.enableSearchWord ? L10n.t("搜索视频、UP 主", "Search videos & creators", traditional: "搜尋影片、UP 主") : L10n.t("搜索", "Search", traditional: "搜尋"))
                            .font(.system(size: 16))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 42)
                    .background(
                        Color(uiColor: .secondarySystemGroupedBackground),
                        in: Capsule()
                    )
                    .overlay(
                        Capsule().stroke(Color.primary.opacity(0.05), lineWidth: 0.5)
                    )
                }
                .buttonStyle(PressableButtonStyle())

                NavigationLink(value: Route.settings) {
                    if AccountStore.shared.isSignedIn {
                        AsyncAvatar(url: AccountStore.shared.profile.avatar, size: 38)
                    } else {
                        ZStack {
                            Circle().fill(Color(uiColor: .secondarySystemGroupedBackground))
                            Image(systemName: "person.crop.circle.fill")
                                .font(.system(size: 26))
                                .foregroundStyle(SettingsStore.shared.accent.color.opacity(0.85))
                        }
                        .frame(width: 38, height: 38)
                    }
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("设置")
            }

            tabs
        }
    }

    private var tabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                if SettingsStore.shared.centerTabs { Spacer(minLength: 0) }
                ForEach(visibleFeeds) { item in
                    Button {
                        if SettingsStore.shared.vibrationFeedback {
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                            feed = item
                        }
                    } label: {
                        VStack(spacing: 6) {
                            Text(item.title)
                                .font(.system(size: 16, weight: feed == item ? .semibold : .regular))
                                .foregroundStyle(feed == item ? Color.primary : Color.secondary)
                            ZStack {
                                Capsule().fill(Color.clear).frame(width: 22, height: 3)
                                if feed == item {
                                    Capsule()
                                        .fill(SettingsStore.shared.accent.color)
                                        .frame(width: 22, height: 3)
                                        .matchedGeometryEffect(id: "homeTab", in: tabNamespace)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if SettingsStore.shared.centerTabs { Spacer(minLength: 0) }
            }
            .frame(minWidth: SettingsStore.shared.centerTabs ? UIScreen.main.bounds.width - 24 : nil)
            .padding(.horizontal, 2)
        }
        .scrollClipDisabled()
    }

    // MARK: - 分段内容

    @ViewBuilder
    private var feedContent: some View {
        switch feed {
        case .recommend, .popular:
            if isLoading && videos.isEmpty {
                loadingView
            } else if videos.isEmpty {
                EmptyStateView(
                    symbol: "play.rectangle",
                    title: "暂无视频",
                    message: "下拉刷新或稍后再试"
                )
            } else {
                videoGrid(videos)
            }
        case .ranking:
            RankingFeedView()
        case .live:
            liveList
        case .movie:
            MovieFeedView()
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(SettingsStore.shared.accent.color)
            Text("正在加载…")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }

    private func videoGrid(_ items: [Video]) -> some View {
        LazyVGrid(columns: gridColumns, spacing: 16) {
            ForEach(items) { video in
                VideoCard(video: video)
            }
        }
    }

    @ViewBuilder
    private var liveList: some View {
        if isLoadingLive && liveRooms.isEmpty {
            loadingView
        } else if liveRooms.isEmpty {
            EmptyStateView(
                symbol: "dot.radiowaves.left.and.right",
                title: "暂无直播",
                message: "下拉刷新或稍后再试"
            )
        } else {
            LazyVStack(spacing: 10) {
                ForEach(liveRooms) { room in
                    NavigationLink(value: Route.live(room)) {
                        liveRow(room)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
        }
    }

    private func liveRow(_ room: LiveRoomItem) -> some View {
        HStack(spacing: 12) {
            CoverImage(url: room.coverURL, cornerRadius: 10)
                .frame(width: 118, height: 76)
                .overlay(alignment: .bottomLeading) {
                    HStack(spacing: 3) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 8, weight: .bold))
                        Text("直播中").font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(SettingsStore.shared.accent.color.opacity(0.9), in: Capsule())
                    .padding(5)
                }

            VStack(alignment: .leading, spacing: 5) {
                Text(room.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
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
        }
        .padding(10)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.05), lineWidth: 0.5)
        )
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
