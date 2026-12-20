import SwiftUI

/// 我的追番 / 追剧
struct FollowPGCView: View {
    @State private var type = 1
    @State private var items: [BangumiItem] = []
    @State private var page = 1
    @State private var hasMore = false
    @State private var isLoading = true
    @State private var isLoadingMore = false

    private var title: String {
        type == 1 ? L10n.t("我的追番", "Following Anime") : L10n.t("我的追剧", "Following Series")
    }

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Picker("类型", selection: $type) {
                    Text(L10n.t("番剧", "Anime")).tag(1)
                    Text(L10n.t("影视", "Series")).tag(2)
                }
                .pickerStyle(.segmented)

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
                            NavigationLink(value: Route.bangumi(item)) {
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
                            .buttonStyle(PressableButtonStyle())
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
                        }
                        .buttonStyle(.plain)
                        .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                        .disabled(isLoadingMore)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: type) { await load(reset: true) }
        .refreshable { await load(reset: true) }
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
