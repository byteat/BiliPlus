import SwiftUI

private struct RankRegion: Identifiable, Hashable {
    let id: Int
    let name: String
}

/// 首页「排行」分段：全站/分区排行榜（真实 ranking/v2）+ 每周必看（popular/series）+ 入站必刷（popular/precious）
struct RankingFeedView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case ranking = "排行榜"
        case weekly = "每周必看"
        case precious = "入站必刷"
        var id: String { rawValue }
    }

    @State private var mode: Mode = RankingFeedView.initialMode
    /// 从热门页入口进入时指定默认子页；未指定时沿用启动参数/默认排行榜
    init(initialMode: Mode? = nil) {
        _mode = State(initialValue: initialMode ?? RankingFeedView.initialMode)
    }
    private static var initialMode: Mode {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--screenshot-ranking-precious") { return .precious }
        if args.contains("--screenshot-ranking-weekly") || args.contains("--screenshot-ranking-weekly-one") { return .weekly }
        return .ranking
    }
    private var autoOpenWeeklyFirst: Bool {
        ProcessInfo.processInfo.arguments.contains("--screenshot-ranking-weekly-one")
    }
    @State private var region = RankRegion(id: 0, name: "全站")
    @State private var videos: [Video] = []
    @State private var isLoading = true
    @State private var failed = false

    @State private var weeklyIssues: [WeeklyIssue] = []
    @State private var weeklyFailed = false
    @State private var weeklyLoading = false
    @State private var selectedIssue: WeeklyIssue?
    @State private var weeklyVideos: [Video] = []
    @State private var weeklyVideosFailed = false
    @State private var weeklyVideosLoading = false

    private let regions: [RankRegion] = [
        RankRegion(id: 0, name: "全站"),
        RankRegion(id: 1005, name: "动画"),
        RankRegion(id: 1003, name: "音乐"),
        RankRegion(id: 1004, name: "舞蹈"),
        RankRegion(id: 1008, name: "游戏"),
        RankRegion(id: 1010, name: "知识"),
        RankRegion(id: 1012, name: "科技"),
        RankRegion(id: 1018, name: "运动"),
        RankRegion(id: 1013, name: "汽车"),
        RankRegion(id: 1020, name: "美食"),
        RankRegion(id: 1024, name: "动物"),
        RankRegion(id: 1007, name: "鬼畜"),
        RankRegion(id: 1014, name: "时尚"),
        RankRegion(id: 1002, name: "娱乐"),
        RankRegion(id: 1001, name: "影视"),
    ]

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double: return [GridItem(.adaptive(minimum: 165), spacing: 12)]
        case .single, .compactSingle: return [GridItem(.flexible())]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Mode.allCases) { item in
                        Button {
                            mode = item
                        } label: {
                            Text(item.rawValue)
                                .font(.subheadline.weight(mode == item ? .semibold : .regular))
                                .foregroundStyle(mode == item ? SettingsStore.shared.accent.color : Color.primary)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 36)
                                .background(
                                    mode == item
                                        ? AnyShapeStyle(SelectionToken.fill(SettingsStore.shared.accent.fillColor))
                                        : AnyShapeStyle(.ultraThinMaterial),
                                    in: Capsule()
                                )
                                .frame(minHeight: 44)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(mode == item ? .isSelected : [])
                    }
                }
            }
            .scrollClipDisabled()

            switch mode {
            case .ranking:
                rankingContent
            case .weekly:
                weeklyContent
            case .precious:
                preciousContent
            }
        }
        .task(id: mode) {
            switch mode {
            case .ranking: await loadRanking()
            case .weekly: await loadWeeklyIssues()
            case .precious: await loadPrecious()
            }
        }
        .task(id: region.id) {
            if mode == .ranking { await loadRanking() }
        }
    }

    // MARK: 排行榜

    @ViewBuilder
    private var rankingContent: some View {
        SegmentedPills(items: regions, label: { $0.name }, selection: $region)
        if isLoading && videos.isEmpty {
            ProgressView("正在加载排行榜…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 50)
        } else if failed && videos.isEmpty {
            errorState(title: "排行榜加载失败") { Task { await loadRanking() } }
        } else if videos.isEmpty {
            EmptyStateView(symbol: "chart.bar", title: "暂无排行数据", message: "换个分区或稍后重试")
        } else {
            videoGrid(videos, showRank: true)
        }
    }

    // MARK: 每周必看

    @ViewBuilder
    private var weeklyContent: some View {
        if let issue = selectedIssue {
            Button {
                selectedIssue = nil
                weeklyVideos = []
                weeklyVideosFailed = false
            } label: {
                Label("返回每周必看列表 · 第\(issue.number)期", systemImage: "chevron.left")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Text("\(issue.subject) · \(issue.name)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            if weeklyVideosLoading && weeklyVideos.isEmpty {
                ProgressView("正在加载每周必看…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 50)
            } else if weeklyVideosFailed && weeklyVideos.isEmpty {
                errorState(title: "每周必看加载失败（接口可能需要风控校验）") {
                    Task { await loadWeeklyVideos(issue) }
                }
            } else if weeklyVideos.isEmpty {
                EmptyStateView(symbol: "calendar", title: "这一期暂无视频", message: "换一期看看")
            } else {
                videoGrid(weeklyVideos, showRank: false)
            }
        } else if weeklyLoading && weeklyIssues.isEmpty {
            ProgressView("正在加载每周必看…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 50)
        } else if weeklyFailed && weeklyIssues.isEmpty {
            errorState(title: "每周必看列表加载失败") { Task { await loadWeeklyIssues() } }
        } else if weeklyIssues.isEmpty {
            EmptyStateView(symbol: "calendar", title: "暂无每周必看", message: "稍后再试")
        } else {
            VStack(spacing: 10) {
                ForEach(weeklyIssues) { issue in
                    Button {
                        Task { await loadWeeklyVideos(issue) }
                    } label: {
                        GlassCard(cornerRadius: 18) {
                            HStack(spacing: 12) {
                                Image(systemName: "calendar.badge.clock")
                                    .font(.title3)
                                    .foregroundStyle(SettingsStore.shared.accent.color)
                                    .frame(width: 40, height: 40)
                                    .background(SettingsStore.shared.accent.color.opacity(0.12), in: Circle())
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(issue.subject)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("第\(issue.number)期 · \(issue.name)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(12)
                        }
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
        }
    }

    // MARK: 入站必刷

    @ViewBuilder
    private var preciousContent: some View {
        if isLoading && videos.isEmpty {
            ProgressView("正在加载入站必刷…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 50)
        } else if failed && videos.isEmpty {
            errorState(title: "入站必刷加载失败") { Task { await loadPrecious() } }
        } else if videos.isEmpty {
            EmptyStateView(symbol: "star.circle", title: "暂无入站必刷", message: "稍后再试")
        } else {
            videoGrid(videos, showRank: false)
        }
    }

    // MARK: 零件

    @ViewBuilder
    private func videoGrid(_ list: [Video], showRank: Bool) -> some View {
        LazyVGrid(columns: gridColumns, spacing: 14) {
            ForEach(Array(list.enumerated()), id: \.element.id) { index, video in
                VideoCard(video: video)
                    .overlay(alignment: .topLeading) {
                        if showRank && index < 3 {
                            Text("\(index + 1)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .background(
                                    index == 0 ? Color.orange : (index == 1 ? Color.gray : Color.brown),
                                    in: Circle()
                                )
                                .padding(6)
                        }
                    }
            }
        }
    }

    private func errorState(title: String, retry: @escaping () -> Void) -> some View {
        VStack(spacing: 12) {
            EmptyStateView(symbol: "wifi.exclamationmark", title: title, message: "网络异常或接口风控，请稍后重试")
            Button(action: retry) {
                Label("重试", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(SettingsStore.shared.accent.fillColor)
        }
        .frame(maxWidth: .infinity)
    }

    @MainActor
    private func loadRanking() async {
        isLoading = true
        failed = false
        defer { isLoading = false }
        let rid = region.id
        let result = await BiliService.shared.rankingList(rid: rid)
        guard rid == region.id, mode == .ranking else { return }
        videos = result.videos
        failed = result.failed
    }

    @MainActor
    private func loadWeeklyIssues() async {
        weeklyLoading = true
        weeklyFailed = false
        defer { weeklyLoading = false }
        let list = await BiliService.shared.weeklyIssues()
        weeklyIssues = list
        weeklyFailed = list.isEmpty
        if autoOpenWeeklyFirst, let first = list.first {
            await loadWeeklyVideos(first)
        }
    }

    @MainActor
    private func loadWeeklyVideos(_ issue: WeeklyIssue) async {
        selectedIssue = issue
        weeklyVideosLoading = true
        weeklyVideosFailed = false
        weeklyVideos = []
        defer { weeklyVideosLoading = false }
        let result = await BiliService.shared.weeklyVideos(number: issue.number)
        guard selectedIssue?.number == issue.number else { return }
        weeklyVideos = result.videos
        weeklyVideosFailed = result.failed
    }

    @MainActor
    private func loadPrecious() async {
        isLoading = true
        failed = false
        defer { isLoading = false }
        let result = await BiliService.shared.preciousVideos()
        videos = result.videos
        failed = result.failed
    }
}
