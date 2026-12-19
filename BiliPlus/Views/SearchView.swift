import SwiftUI

/// 搜索排序（对应 B 站 order 参数）。
private enum SearchSort: String, CaseIterable, Identifiable {
    case relevance = "totalrank"
    case newest = "pubdate"
    case views = "click"
    case danmaku = "dm"
    case favorites = "stow"

    var id: String { rawValue }
    var label: String {
        switch self {
        case .relevance: return "综合排序"
        case .newest: return "最新发布"
        case .views: return "最多播放"
        case .danmaku: return "最多弹幕"
        case .favorites: return "最多收藏"
        }
    }
}

private enum SearchDuration: String, CaseIterable, Identifiable {
    case all = "0"
    case short = "1"
    case medium = "2"
    case long = "3"
    case extraLong = "4"

    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "全部时长"
        case .short: return "10 分钟以下"
        case .medium: return "10–30 分钟"
        case .long: return "30–60 分钟"
        case .extraLong: return "60 分钟以上"
        }
    }
}

struct SearchView: View {
    @State private var keyword = ""
    @State private var kind: SearchKind = .video
    @State private var results: [Video] = []
    @State private var hasSearched = false
    @State private var editingHistory = false
    @State private var sort: SearchSort = .relevance
    @State private var durationFilter: SearchDuration = .all
    @State private var isSearching = false
    @State private var trending: [String] = []
    @State private var suggestions: [String] = []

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

    private var sortedResults: [Video] { results }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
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
                    if SettingsStore.shared.searchSuggestion, !suggestions.isEmpty, !keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        suggestionSection
                    }
                    historySection
                    if SettingsStore.shared.enableHotKey, !trending.isEmpty {
                        trendingSection
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .onChange(of: sort) { _, _ in
            if hasSearched { performSearch(remember: false) }
        }
        .onChange(of: durationFilter) { _, _ in
            if hasSearched { performSearch(remember: false) }
        }
        .onChange(of: kind) { _, _ in
            if hasSearched { performSearch(remember: false) }
        }
        .onChange(of: keyword) { _, newValue in
            guard !hasSearched, SettingsStore.shared.searchSuggestion else {
                suggestions = []
                return
            }
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                suggestions = []
                return
            }
            Task {
                try? await Task.sleep(for: .milliseconds(280))
                if Task.isCancelled { return }
                let list = await BiliService.shared.searchSuggestions(keyword: trimmed)
                if keyword.trimmingCharacters(in: .whitespacesAndNewlines) == trimmed {
                    suggestions = list
                }
            }
        }
        .task {
            if trending.isEmpty {
                trending = await BiliService.shared.trendingKeywords()
            }
        }
        .background(WallpaperBackground())
        .navigationTitle("搜索")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                filterMenu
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
            Picker("排序", selection: $sort) {
                ForEach(SearchSort.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
            Picker("时长", selection: $durationFilter) {
                ForEach(SearchDuration.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 36, height: 36)
                .contentShape(Circle())
        }
        .appGlass(.circle)
        .accessibilityLabel("筛选")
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
                        .background(
                            Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .overlay(Capsule().stroke(Color.primary.opacity(0.05), lineWidth: 0.5))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var suggestionSection: some View {
        GlassCard(cornerRadius: 16) {
            VStack(spacing: 0) {
                ForEach(Array(suggestions.prefix(8).enumerated()), id: \.offset) { index, suggestion in
                    Button {
                        keyword = suggestion
                        performSearch()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(suggestion)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if index < min(suggestions.count, 8) - 1 {
                        Divider().padding(.leading, 36)
                    }
                }
            }
        }
    }

    private var trendingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "热搜")
            GlassCard(cornerRadius: 16) {
                VStack(spacing: 0) {
                    ForEach(Array(trending.prefix(20).enumerated()), id: \.offset) { index, word in
                        Button {
                            keyword = word
                            performSearch()
                        } label: {
                            HStack(spacing: 12) {
                                Text("\(index + 1)")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(index < 3 ? SettingsStore.shared.accent.color : .secondary)
                                    .frame(width: 24, alignment: .leading)
                                Text(word)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer()
                                if index < 3 {
                                    Image(systemName: "flame.fill")
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if index < min(trending.count, 20) - 1 {
                            Divider().padding(.leading, 48)
                        }
                    }
                }
            }
        }
    }

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeader(title: "搜索结果 · \(sortedResults.count)")
                if isSearching {
                    ProgressView().controlSize(.small)
                }
            }

            if isSearching && sortedResults.isEmpty {
                ProgressView("正在搜索…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 50)
            } else if sortedResults.isEmpty {
                EmptyStateView(
                    symbol: "magnifyingglass",
                    title: "没有找到相关内容",
                    message: "换个关键词或筛选条件再试试"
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
    private func performSearch(remember: Bool = true) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        keyword = trimmed
        if remember { SettingsStore.shared.addSearch(trimmed) }
        hasSearched = true
        isSearching = true
        let order = sort.rawValue
        let duration = durationFilter.rawValue
        let currentKind = kind
        Task {
            let found = await BiliService.shared.search(
                keyword: trimmed,
                kind: currentKind,
                order: order,
                duration: duration
            )
            results = found
            isSearching = false
        }
    }
}
