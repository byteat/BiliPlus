import SwiftUI
import Foundation

private extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: 1
        )
    }
}

struct CategoryView: View {
    @State private var remoteCategories: [Category]?
    @State private var treeUnavailable = false

    private var categories: [Category] {
        remoteCategories ?? BiliService.shared.categories()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if treeUnavailable {
                    Label("分区树接口暂不可用，当前显示本地分区映射", systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                        .accessibilityLabel("分区树接口暂不可用，当前显示本地分区映射")
                }
                LazyVGrid(
                    columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                    spacing: 14
                ) {
                    ForEach(categories) { category in
                        NavigationLink(value: Route.category(category)) {
                            VStack(spacing: 8) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(Color(hex: category.tint).opacity(0.18))
                                    Image(systemName: category.symbol)
                                        .font(.system(size: 26, weight: .semibold))
                                        .foregroundStyle(Color(hex: category.tint))
                                }
                                .frame(height: 74)

                                Text(category.name)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 104)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            let tree = await BiliService.shared.regionTree()
            if let tree {
                remoteCategories = tree
                treeUnavailable = false
            } else {
                treeUnavailable = true
            }
        }
    }
}

/// 分区详情：真实 newlist 接口（最新/最多播放/最多收藏排序 + 分页），失败回退该分区排行榜并显示错误态。
struct CategoryDetailView: View {
    let category: Category

    private struct SortOption: Identifiable, Hashable {
        let id: String
        let name: String
    }

    private let sortOptions: [SortOption] = [
        SortOption(id: "pubdate", name: "最新"),
        SortOption(id: "click", name: "最多播放"),
        SortOption(id: "stow", name: "最多收藏"),
    ]

    @State private var order: String = {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "--screenshot-category-order"), args.indices.contains(index + 1) {
            let value = args[index + 1]
            if ["pubdate", "click", "stow"].contains(value) { return value }
        }
        return "pubdate"
    }()
    @State private var videos: [Video] = []
    @State private var page = 1
    @State private var hasMore = false
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var failed = false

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
            VStack(alignment: .leading, spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(sortOptions) { option in
                            Button {
                                guard order != option.id else { return }
                                order = option.id
                            } label: {
                                Text(option.name)
                                    .font(.subheadline.weight(order == option.id ? .semibold : .regular))
                                    .foregroundStyle(order == option.id ? SettingsStore.shared.accent.color : Color.primary)
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 36)
                                    .background(
                                        order == option.id
                                            ? AnyShapeStyle(SelectionToken.fill(SettingsStore.shared.accent.fillColor))
                                            : AnyShapeStyle(.ultraThinMaterial),
                                        in: Capsule()
                                    )
                                    .frame(minHeight: 44)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(order == option.id ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .scrollClipDisabled()

                if isLoading && videos.isEmpty {
                    ProgressView("正在加载\(category.name)分区…")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                } else if failed && videos.isEmpty {
                    VStack(spacing: 12) {
                        EmptyStateView(symbol: "wifi.exclamationmark", title: "分区加载失败", message: "网络异常或接口风控，请稍后重试")
                        Button {
                            Task { await load(reset: true) }
                        } label: {
                            Label("重试", systemImage: "arrow.clockwise")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(SettingsStore.shared.accent.fillColor)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                } else if videos.isEmpty {
                    EmptyStateView(symbol: "square.grid.2x2", title: "该分区暂无视频", message: "换个排序或稍后再试")
                        .padding(.top, 50)
                } else {
                    LazyVGrid(columns: gridColumns, spacing: 14) {
                        ForEach(videos) { video in
                            VideoCard(video: video)
                        }
                    }
                    .padding(.horizontal, 14)

                    if hasMore {
                        Button {
                            Task { await load(reset: false) }
                        } label: {
                            HStack(spacing: 6) {
                                if isLoadingMore { ProgressView().controlSize(.small) }
                                Text(isLoadingMore ? "加载中…" : "加载更多")
                                    .font(.caption.weight(.medium))
                            }
                            .padding(.horizontal, 20)
                            .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                        .disabled(isLoadingMore)
                    }
                }
            }
            .padding(.vertical, 10)
        }
        .background(WallpaperBackground())
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(category.id)-\(order)") {
            await load(reset: true)
        }
        .refreshable {
            await load(reset: true)
        }
    }

    @MainActor
    private func load(reset: Bool) async {
        if reset {
            isLoading = true
            page = 1
            hasMore = false
            videos = []
        } else {
            guard hasMore, !isLoadingMore else { return }
            isLoadingMore = true
        }
        defer {
            isLoading = false
            isLoadingMore = false
        }
        let target = reset ? 1 : page + 1
        let result = await BiliService.shared.regionVideoPage(rid: category.id, order: order, page: target)
        failed = result.failed
        page = result.page
        hasMore = result.hasMore
        if reset {
            videos = result.videos
        } else {
            let existing = Set(videos.map(\.id))
            videos.append(contentsOf: result.videos.filter { !existing.contains($0.id) })
        }
    }
}
