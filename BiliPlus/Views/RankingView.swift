import SwiftUI

private struct RankRegion: Identifiable, Hashable {
    let id: Int
    let name: String
}

/// 首页「排行」分段：全站 / 各分区排行榜（真实 ranking/v2 接口）
struct RankingFeedView: View {
    @State private var region = RankRegion(id: 0, name: "全站")
    @State private var videos: [Video] = []
    @State private var isLoading = true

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
            SegmentedPills(items: regions, label: { $0.name }, selection: $region)

            if isLoading && videos.isEmpty {
                ProgressView("正在加载排行榜…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 50)
            } else if videos.isEmpty {
                EmptyStateView(
                    symbol: "chart.bar",
                    title: "暂无排行数据",
                    message: "换个分区或稍后重试"
                )
            } else {
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(Array(videos.enumerated()), id: \.element.id) { index, video in
                        VideoCard(video: video)
                            .overlay(alignment: .topLeading) {
                                if index < 3 {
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
        }
        .task(id: region.id) {
            await load()
        }
    }

    @MainActor
    private func load() async {
        isLoading = true
        defer { isLoading = false }
        videos = await BiliService.shared.rankingVideos(rid: region.id)
    }
}
