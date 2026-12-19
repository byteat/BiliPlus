import SwiftUI

/// 搜索结果的排序方式（右上角筛选按钮）。
private enum SearchSort: String, CaseIterable, Identifiable {
    case relevance = "综合"
    case views = "播放量"
    case danmaku = "弹幕数"

    var id: String { rawValue }
}

struct SearchView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var keyword = ""
    @State private var kind: SearchKind = .video
    @State private var results: [Video] = []
    @State private var hasSearched = false
    @State private var editingHistory = false
    @State private var sort: SearchSort = .relevance

    private var history: [String] {
        SettingsStore.shared.searchHistory
    }

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double:
            return [GridItem(.flexible()), GridItem(.flexible())]
        case .single, .compactSingle:
            return [GridItem(.flexible())]
        }
    }

    private var sortedResults: [Video] {
        switch sort {
        case .relevance:
            return results
        case .views:
            return results.sorted { $0.stats.view > $1.stats.view }
        case .danmaku:
            return results.sorted { $0.stats.danmaku > $1.stats.danmaku }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    searchBar

                    // 官网 1072 bugfix：即使没有结果，顶部分类胶囊也必须保留。
                    SegmentedPills(
                        items: SearchKind.allCases,
                        label: { $0.rawValue },
                        selection: $kind
                    )

                    if hasSearched {
                        resultsSection
                    } else {
                        historySection
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .background(WallpaperBackground())
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    filterMenu
                }
            }
        }
    }

    // MARK: - 顶部控件

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("搜索视频、UP 主", text: $keyword)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit { performSearch() }
            if !keyword.isEmpty {
                Button {
                    keyword = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            Button {
                performSearch()
            } label: {
                Text("搜索")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            .appGlass(.capsule)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var filterMenu: some View {
        Menu {
            Picker("结果排序", selection: $sort) {
                ForEach(SearchSort.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 34, height: 34)
        }
        .appGlass(.circle)
    }

    // MARK: - 历史与结果

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                SectionHeader(title: "搜索历史")
                Spacer(minLength: 0)
                // 官网 1072：只有点「编辑」后才允许删除历史记录。
                Button {
                    withAnimation(.snappy) { editingHistory.toggle() }
                } label: {
                    Text(editingHistory ? "完成" : "编辑")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                if editingHistory {
                    Button("清空") {
                        SettingsStore.shared.clearSearchHistory()
                    }
                    .font(.caption)
                    .buttonStyle(.plain)
                    .foregroundStyle(.red)
                }
            }

            if history.isEmpty {
                EmptyStateView(symbol: "clock", title: "暂无历史记录", message: "搜索过的关键词会出现在这里")
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 96), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(history, id: \.self) { term in
                        HStack(spacing: 4) {
                            Button {
                                keyword = term
                                performSearch()
                            } label: {
                                Text(term)
                                    .font(.caption)
                                    .lineLimit(1)
                            }
                            .buttonStyle(.plain)

                            if editingHistory {
                                Button {
                                    SettingsStore.shared.searchHistory.removeAll { $0 == term }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .appGlass(.capsule)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "搜索结果 · \(sortedResults.count)")

            if sortedResults.isEmpty {
                EmptyStateView(
                    symbol: "magnifyingglass",
                    title: "没有找到相关内容",
                    message: "换个关键词或搜索分类再试试"
                )
                .padding(.top, 40)
            } else {
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(sortedResults) { video in
                        VideoCard(video: video)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 数据

    @MainActor
    private func performSearch() {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        keyword = trimmed
        SettingsStore.shared.addSearch(trimmed)
        hasSearched = true
        sort = .relevance
        Task {
            let found = await BiliService.shared.search(keyword: trimmed, kind: kind)
            results = found
        }
    }
}
