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
    private var categories: [Category] {
        BiliService.shared.categories()
    }

    var body: some View {
        ScrollView {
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
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(WallpaperBackground())
        .navigationTitle("分区")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 分区详情：从排行榜接口拉取该分区视频，失败时回退到演示数据。
struct CategoryDetailView: View {
    let category: Category

    @State private var videos: [Video] = []
    @State private var isLoading = true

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
            if isLoading && videos.isEmpty {
                ProgressView("正在加载\(category.name)分区…")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
            } else if videos.isEmpty {
                EmptyStateView(
                    symbol: "square.grid.2x2",
                    title: "该分区暂无视频",
                    message: "下拉刷新或换个分区看看吧"
                )
                .padding(.top, 60)
            } else {
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(videos) { video in
                        VideoCard(video: video)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .background(WallpaperBackground())
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: category.id) {
            await load()
        }
        .refreshable {
            await load()
        }
    }

    @MainActor
    private func load() async {
        isLoading = true
        defer { isLoading = false }
        videos = await BiliService.shared.rankingVideos(rid: category.id)
    }
}
