import SwiftUI

/// 我的追番 / 追剧
struct FollowPGCView: View {
    @State private var type = 1
    @State private var items: [BangumiItem] = []
    @State private var page = 1
    @State private var hasMore = false
    @State private var isLoading = true
    @State private var isLoadingMore = false
    /// 统一下拉刷新状态（与首页同一套共享实现）
    @State private var pullState = PullRefreshState()

    private var title: String {
        type == 1 ? L10n.t("我的追番", "Following Anime") : L10n.t("我的追剧", "Following Series")
    }

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]

    private struct PGCSegment: Identifiable, Hashable {
        let id: Int
        let name: String
    }

    /// 番剧 / 影视分段选项（用统一液态玻璃分段胶囊呈现，替代系统不透明分段控件）
    private var segments: [PGCSegment] {
        [
            PGCSegment(id: 1, name: L10n.t("番剧", "Anime")),
            PGCSegment(id: 2, name: L10n.t("影视", "Series")),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // 番剧 / 影视：液态玻璃分段胶囊（选中项强调色 + 柔和玻璃底 + 切换滑动，点按鼓出透镜）
                SegmentedPills(
                    items: segments,
                    label: { $0.name },
                    selection: Binding(
                        get: { segments.first { $0.id == type } ?? segments[0] },
                        set: { type = $0.id }
                    )
                )
                .accessibilityLabel("类型")

                if isLoading && items.isEmpty {
                    ProgressView("正在加载…")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                } else if items.isEmpty {
                    EmptyStateView(
                        symbol: "bookmark",
                        title: L10n.t("暂无追番", "Nothing here yet"),
                        message: L10n.t("在番剧详情页点击追番后会显示在这里", "Follow a season to see it here")
                    )
                    .padding(.top, 30)
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(items) { item in
                            GatedRouteLink(route: Route.bangumi(item)) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Color.clear
                                        .aspectRatio(3 / 4, contentMode: .fit)
                                        .overlay(
                                            CoverImage(url: item.coverURL, cornerRadius: 10, expand: false)
                                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    Text(item.title)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                        }
                    }

                    if hasMore {
                        Button {
                            Task { await loadMore() }
                        } label: {
                            HStack(spacing: 6) {
                                if isLoadingMore { ProgressView().controlSize(.small) }
                                Text(isLoadingMore ? "加载中…" : "加载更多")
                                    .font(.caption.weight(.medium))
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .contentShape(Capsule())
                        }
                        // 加载更多：原生玻璃胶囊按钮（常态通透、按下/长按由系统交互式玻璃回应）
                        .buttonStyle(.glass)
                        .tint(.primary)
                        .frame(maxWidth: .infinity)
                        .disabled(isLoadingMore)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8 + pullState.safeAreaExtraInset)
            .padding(.bottom, 30)
        }
        .pullToRefresh(state: pullState) {
            await load(reset: true)
        }
        .background(WallpaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: type) { await load(reset: true) }
        .edgeSwipeBack()
    }

    @MainActor
    private func load(reset: Bool) async {
        if reset {
            page = 1
            items = []
            isLoading = true
        } else {
            isLoadingMore = true
        }
        defer {
            isLoading = false
            isLoadingMore = false
        }
        let result = await BiliService.shared.followingPGC(type: type, page: page)
        if reset {
            items = result.0
        } else {
            let existing = Set(items.map(\.id))
            items.append(contentsOf: result.0.filter { !existing.contains($0.id) })
        }
        hasMore = result.1
    }

    @MainActor
    private func loadMore() async {
        guard !isLoadingMore, hasMore else { return }
        page += 1
        await load(reset: false)
    }
}
