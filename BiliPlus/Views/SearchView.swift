import SwiftUI
import UIKit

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
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var searchFocused: Bool
    @State private var keyword = ""
    @State private var kind: SearchKind = .all
    @State private var results: [Video] = []
    @State private var hasSearched = false
    @State private var editingHistory = false
    @State private var sort: SearchSort = .relevance
    @State private var durationFilter: SearchDuration = .all
    @State private var isSearching = false
    @State private var trending: [String] = []
    @State private var suggestions: [String] = []
    @State private var users: [SearchUser] = []
    @State private var pgcResults: [BangumiItem] = []
    @State private var liveResults: [LiveRoomItem] = []
    @State private var articles: [SearchArticle] = []
    @State private var safariURL: SafariURL?
    @State private var defaultKeyword = ""
    @State private var tids: Int = 0
    @State private var page: Int = 1
    @State private var hasMore: Bool = false
    @State private var isLoadingMore: Bool = false
    @State private var showFilterSheet: Bool = false
    @State private var searchError: String?
    @State private var failedGroups: [String] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init() {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "--screenshot-search-query"), args.indices.contains(index + 1) {
            let value = args[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty {
                _keyword = State(initialValue: value)
                _hasSearched = State(initialValue: true)
            }
        }
        if let index = args.firstIndex(of: "--screenshot-search-kind"), args.indices.contains(index + 1),
           let value = SearchKind(rawValue: args[index + 1]) {
            _kind = State(initialValue: value)
        }
        if args.contains("--screenshot-search-filter") {
            _showFilterSheet = State(initialValue: true)
        }
    }

    private var effectiveOrder: String { kind == .video ? sort.rawValue : "totalrank" }
    private var effectiveDuration: String { kind == .video ? durationFilter.rawValue : "0" }
    private var effectiveTids: Int { kind == .video ? tids : 0 }

    private var history: [String] {
        SettingsStore.shared.searchHistory
    }

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double:
            return [GridItem(.adaptive(minimum: 165), spacing: 12)]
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
                    if (SettingsStore.shared.enableHotKey || SettingsStore.shared.enableSearchRcmd), !trending.isEmpty {
                        trendingSection
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 104)
        }
        .ignoresSafeArea(.container, edges: .bottom)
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
            if hasSearched && results.isEmpty && !isSearching {
                performSearch(remember: false)
            }
            if trending.isEmpty {
                trending = await BiliService.shared.trendingKeywords()
            }
            if SettingsStore.shared.enableSearchWord, defaultKeyword.isEmpty,
               let word = await BiliService.shared.defaultSearchKeyword() {
                defaultKeyword = word
            }
        }
        .navigationTitle("搜索")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if kind == .video {
                ToolbarItem(placement: .topBarTrailing) {
                    filterButton
                }
            }
        }
        .sheet(isPresented: $showFilterSheet) {
            filterSheet
        }
        .sheet(item: $safariURL) { item in
            SafariView(url: item.url)
                .ignoresSafeArea()
        }
    }

    // MARK: - 顶部控件

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(searchPlaceholder, text: $keyword)
                .focused($searchFocused)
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
                    .foregroundStyle(SettingsStore.shared.accent.color)
                    .padding(.horizontal, 6)
                    .frame(minWidth: 44, minHeight: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.glass)
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        // 原生搜索框玻璃：可交互玻璃底，内容在玻璃之上
        .glassField(.rounded, focused: searchFocused)
    }

    private var searchPlaceholder: String {
        if SettingsStore.shared.enableSearchWord, !defaultKeyword.isEmpty {
            return defaultKeyword
        }
        return "搜索视频、UP 主"
    }

    private var filterButton: some View {
        Button {
            showFilterSheet = true
        } label: {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 36, height: 36)
        }
        .buttonStyle(.glass)
        .accessibilityLabel("筛选")
    }

    private func filterPill(_ title: String, selected: Bool) -> some View {
        Text(title)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(selected ? (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color) : .primary)
            .multilineTextAlignment(.center)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 40)
            .liquidGlassButton(.capsule, selected: selected, insetY: 4)
            .contentShape(Capsule())
    }

    private var filterSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SectionHeader(title: "排序")
                    SettingsGroup {
                        ForEach(Array(SearchSort.allCases.enumerated()), id: \.element) { index, option in
                            Button {
                                sort = option
                            } label: {
                                HStack {
                                    Text(option.label).font(.body).foregroundStyle(.primary)
                                    Spacer()
                                    if sort == option {
                                        Image(systemName: "checkmark").foregroundStyle(SettingsStore.shared.accent.color)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if index < SearchSort.allCases.count - 1 { RowDivider() }
                        }
                    }
                    SectionHeader(title: "时长")
                    SettingsGroup {
                        ForEach(Array(SearchDuration.allCases.enumerated()), id: \.element) { index, option in
                            Button {
                                durationFilter = option
                            } label: {
                                HStack {
                                    Text(option.label).font(.body).foregroundStyle(.primary)
                                    Spacer()
                                    if durationFilter == option {
                                        Image(systemName: "checkmark").foregroundStyle(SettingsStore.shared.accent.color)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if index < SearchDuration.allCases.count - 1 { RowDivider() }
                        }
                    }
                    SectionHeader(title: "分区")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                        Button { tids = 0 } label: { filterPill("全部分区", selected: tids == 0) }.buttonStyle(.plain)
                        ForEach(CategoryCatalog.all) { category in
                            Button { tids = category.id } label: { filterPill(category.name, selected: tids == category.id) }.buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
            }
            .background(WallpaperBackground())
            .navigationTitle("筛选")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { showFilterSheet = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - 历史与结果

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                SectionHeader(title: "搜索历史")
                Spacer(minLength: 0)
                // 官网 1072：只有点「编辑」后才允许删除历史记录。
                Button {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { editingHistory.toggle() }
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
                                    .multilineTextAlignment(.center)
                                    .lineLimit(nil)
                                    .fixedSize(horizontal: false, vertical: true)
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
                        .glassBadge(.capsule)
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
                                .multilineTextAlignment(.center)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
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
                                    .multilineTextAlignment(.center)
                                    .lineLimit(nil)
                                    .fixedSize(horizontal: false, vertical: true)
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

    private var resultCount: Int {
        switch kind {
        case .all: return results.count + pgcResults.count + users.count + liveResults.count + articles.count
        case .video: return results.count
        case .bangumi, .movie: return pgcResults.count
        case .user: return users.count
        case .live: return liveResults.count
        case .article: return articles.count
        }
    }

    @ViewBuilder
    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeader(title: "搜索结果 · \(resultCount)")
                if isSearching {
                    ProgressView().controlSize(.small)
                }
            }

            if isSearching && resultCount == 0 {
                ProgressView("正在搜索…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 50)
            } else if let searchError, resultCount == 0 {
                VStack(spacing: 12) {
                    EmptyStateView(
                        symbol: "wifi.exclamationmark",
                        title: "加载失败，点击重试",
                        message: searchError
                    )
                    Button {
                        performSearch(remember: false)
                    } label: {
                        Label("重试", systemImage: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.glassProminent)
                }
                .padding(.top, 30)
            } else if resultCount == 0 {
                EmptyStateView(
                    symbol: "magnifyingglass",
                    title: "没有找到相关内容",
                    message: "换个关键词或筛选条件再试试"
                )
                .padding(.top, 40)
            } else {
                if !failedGroups.isEmpty {
                    Button {
                        performSearch(remember: false)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                            Text("\(failedGroups.joined(separator: "、"))加载失败，点击重试")
                            Image(systemName: "arrow.clockwise")
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassField(.rounded)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                switch kind {
                case .all:
                    allSection
                case .video:
                    LazyVGrid(columns: gridColumns, spacing: 16) {
                        ForEach(results) { video in
                            VideoCard(video: video)
                        }
                    }
                case .bangumi, .movie:
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
                        ForEach(pgcResults) { item in
                            NavigationLink(value: Route.bangumi(item)) {
                                pgcCard(item)
                            }
                            .buttonStyle(PressableButtonStyle())
                        }
                    }
                case .user:
                    GlassCard(cornerRadius: 16) {
                        VStack(spacing: 0) {
                            ForEach(Array(users.enumerated()), id: \.element.id) { index, user in
                                NavigationLink(value: Route.user(Uploader(id: user.id, name: user.name, face: user.face))) {
                                    userRow(user)
                                }
                                .buttonStyle(PressableButtonStyle())
                                if index < users.count - 1 {
                                    Divider().padding(.leading, 68)
                                }
                            }
                        }
                    }
                case .live:
                    VStack(spacing: 10) {
                        ForEach(liveResults) { room in
                            NavigationLink(value: Route.live(room)) {
                                liveRow(room)
                            }
                            .buttonStyle(PressableButtonStyle())
                        }
                    }
                case .article:
                    GlassCard(cornerRadius: 16) {
                        VStack(spacing: 0) {
                            ForEach(Array(articles.enumerated()), id: \.element.id) { index, article in
                                articleRow(article)
                                if index < articles.count - 1 {
                                    Divider().padding(.leading, 14)
                                }
                            }
                        }
                    }
                }

                if kind != .all && hasMore {
                    Button {
                        loadMore()
                    } label: {
                        HStack(spacing: 6) {
                            if isLoadingMore { ProgressView().controlSize(.small) }
                            Text(isLoadingMore ? "加载中…" : "加载更多")
                                .font(.footnote.weight(.medium))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .liquidGlassButton(.capsule, insetY: 4)
                    .disabled(isLoadingMore)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var allSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !results.isEmpty {
                allSectionHeader("视频", target: .video)
                LazyVGrid(columns: gridColumns, spacing: 16) {
                    ForEach(Array(results.prefix(4))) { video in
                        VideoCard(video: video)
                    }
                }
            }
            if !pgcResults.isEmpty {
                allSectionHeader("番剧 / 影视", target: .bangumi)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
                    ForEach(Array(pgcResults.prefix(3))) { item in
                        NavigationLink(value: Route.bangumi(item)) {
                            pgcCard(item)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
            }
            if !users.isEmpty {
                allSectionHeader("用户", target: .user)
                GlassCard(cornerRadius: 16) {
                    VStack(spacing: 0) {
                        ForEach(Array(users.prefix(3).enumerated()), id: \.element.id) { index, user in
                            NavigationLink(value: Route.user(Uploader(id: user.id, name: user.name, face: user.face))) {
                                userRow(user)
                            }
                            .buttonStyle(PressableButtonStyle())
                            if index < min(users.count, 3) - 1 {
                                Divider().padding(.leading, 68)
                            }
                        }
                    }
                }
            }
            if !liveResults.isEmpty {
                allSectionHeader("直播", target: .live)
                VStack(spacing: 10) {
                    ForEach(Array(liveResults.prefix(3))) { room in
                        NavigationLink(value: Route.live(room)) {
                            liveRow(room)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
            }
            if !articles.isEmpty {
                allSectionHeader("专栏", target: .article)
                GlassCard(cornerRadius: 16) {
                    VStack(spacing: 0) {
                        ForEach(Array(articles.prefix(3).enumerated()), id: \.element.id) { index, article in
                            articleRow(article)
                            if index < min(articles.count, 3) - 1 {
                                Divider().padding(.leading, 14)
                            }
                        }
                    }
                }
            }
        }
    }

    private func allSectionHeader(_ title: String, target: SearchKind) -> some View {
        HStack {
            SectionHeader(title: title)
            Spacer()
            Button {
                kind = target
            } label: {
                HStack(spacing: 2) {
                    Text("查看更多")
                    Image(systemName: "chevron.right").font(.caption2)
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(SettingsStore.shared.accent.color)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func pgcCard(_ item: BangumiItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            CoverImage(url: item.coverURL, cornerRadius: 10)
                .frame(maxWidth: .infinity)
                .aspectRatio(3 / 4, contentMode: .fill)
                .clipped()
            Text(item.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if !item.indexShow.isEmpty {
                Text(item.indexShow)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func userRow(_ user: SearchUser) -> some View {
        HStack(spacing: 12) {
            AsyncAvatar(url: user.face, size: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text(user.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                if !user.sign.isEmpty {
                    Text(user.sign)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("\(compactNumber(user.fans)) 粉丝 · \(user.videos) 个投稿")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private func liveRow(_ room: LiveRoomItem) -> some View {
        HStack(spacing: 12) {
            CoverImage(url: room.coverURL, cornerRadius: 10)
                .frame(width: 118, height: 76)
                .overlay(alignment: .bottomLeading) {
                    Text("直播中")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(SettingsStore.shared.accent.fillColor, in: Capsule())
                        .padding(5)
                }
            VStack(alignment: .leading, spacing: 5) {
                Text(room.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text("\(room.areaName) · \(room.uname)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                if !room.watchedText.isEmpty {
                    Text(room.watchedText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background {
            GlassCardSurface(shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .appSurfaceBorder(cornerRadius: 14)
    }

    @ViewBuilder
    private func articleRow(_ article: SearchArticle) -> some View {
        if let url = article.url {
            Button {
                if SettingsStore.shared.openInBrowser {
                    UIApplication.shared.open(url)
                } else {
                    safariURL = SafariURL(url: url)
                }
            } label: {
                HStack(spacing: 12) {
                    if !article.cover.isEmpty {
                        CoverImage(url: article.cover, cornerRadius: 8)
                            .frame(width: 90, height: 60)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(article.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        if !article.desc.isEmpty {
                            Text(article.desc)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Text("\(article.category) · \(compactNumber(article.view)) 阅读")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
        }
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
        searchError = nil
        failedGroups = []
        page = 1
        hasMore = false
        isLoadingMore = false
        let currentKind = kind
        let order = effectiveOrder
        let duration = effectiveDuration
        let tidsValue = effectiveTids
        results = []
        users = []
        pgcResults = []
        liveResults = []
        articles = []
        Task {
            switch currentKind {
            case .all:
                async let videosTask: BiliService.SearchResult<Video> = BiliService.shared.searchOutcome(keyword: trimmed, kind: .video, order: "totalrank", duration: "0", page: 1, tids: 0)
                async let pgcTask: BiliService.SearchResult<BangumiItem> = BiliService.shared.searchPGCOutcome(keyword: trimmed, isMovie: false)
                async let usersTask: BiliService.SearchResult<SearchUser> = BiliService.shared.searchUsersOutcome(keyword: trimmed)
                async let liveTask: BiliService.SearchResult<LiveRoomItem> = BiliService.shared.searchLiveOutcome(keyword: trimmed)
                async let articlesTask: BiliService.SearchResult<SearchArticle> = BiliService.shared.searchArticlesOutcome(keyword: trimmed)
                let videos = await videosTask
                let pgc = await pgcTask
                let userList = await usersTask
                let lives = await liveTask
                let articlesList = await articlesTask
                guard kind == currentKind else { return }
                results = videos.items
                pgcResults = pgc.items
                users = userList.items
                liveResults = lives.items
                articles = articlesList.items
                var failed: [String] = []
                var firstMessage: String?
                if videos.failed { failed.append("视频"); firstMessage = firstMessage ?? videos.message }
                if pgc.failed { failed.append("番剧/影视"); firstMessage = firstMessage ?? pgc.message }
                if userList.failed { failed.append("用户"); firstMessage = firstMessage ?? userList.message }
                if lives.failed { failed.append("直播"); firstMessage = firstMessage ?? lives.message }
                if articlesList.failed { failed.append("专栏"); firstMessage = firstMessage ?? articlesList.message }
                failedGroups = failed
                if failed.count == 5 {
                    searchError = firstMessage ?? "网络错误，请稍后重试"
                } else if let first = failed.first {
                    searchError = "\(first)分组：\(firstMessage ?? "网络错误，请稍后重试")"
                }
            case .video:
                let outcome = await BiliService.shared.searchOutcome(keyword: trimmed, kind: .video, order: order, duration: duration, page: 1, tids: tidsValue)
                guard kind == currentKind else { return }
                if outcome.failed {
                    searchError = outcome.message ?? "网络错误，请稍后重试"
                } else {
                    results = outcome.items
                    hasMore = outcome.items.count >= 20
                }
            case .bangumi, .movie:
                let outcome = await BiliService.shared.searchPGCOutcome(keyword: trimmed, isMovie: currentKind == .movie, page: 1)
                guard kind == currentKind else { return }
                if outcome.failed {
                    searchError = outcome.message ?? "网络错误，请稍后重试"
                } else {
                    pgcResults = outcome.items
                    hasMore = outcome.items.count >= 20
                }
            case .user:
                let outcome = await BiliService.shared.searchUsersOutcome(keyword: trimmed, page: 1)
                guard kind == currentKind else { return }
                if outcome.failed {
                    searchError = outcome.message ?? "网络错误，请稍后重试"
                } else {
                    users = outcome.items
                    hasMore = outcome.items.count >= 20
                }
            case .live:
                let outcome = await BiliService.shared.searchLiveOutcome(keyword: trimmed, page: 1)
                guard kind == currentKind else { return }
                if outcome.failed {
                    searchError = outcome.message ?? "网络错误，请稍后重试"
                } else {
                    liveResults = outcome.items
                    hasMore = outcome.items.count >= 20
                }
            case .article:
                let outcome = await BiliService.shared.searchArticlesOutcome(keyword: trimmed, page: 1)
                guard kind == currentKind else { return }
                if outcome.failed {
                    searchError = outcome.message ?? "网络错误，请稍后重试"
                } else {
                    articles = outcome.items
                    hasMore = outcome.items.count >= 20
                }
            }
            isSearching = false
        }
    }

    /// 当前类型加载下一页并追加（各类型独立分页；切换类型后重新从第 1 页加载）。
    private func loadMore() {
        guard hasSearched, hasMore, !isLoadingMore, !isSearching, kind != .all else { return }
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let currentKind = kind
        let nextPage = page + 1
        let order = effectiveOrder
        let duration = effectiveDuration
        let tidsValue = effectiveTids
        isLoadingMore = true
        Task {
            defer { if kind == currentKind { isLoadingMore = false } }
            switch currentKind {
            case .video:
                let outcome = await BiliService.shared.searchOutcome(keyword: trimmed, kind: .video, order: order, duration: duration, page: nextPage, tids: tidsValue)
                guard kind == currentKind, !outcome.failed else { return }
                appendUniqueVideos(outcome.items)
                hasMore = outcome.items.count >= 20
            case .bangumi, .movie:
                let outcome = await BiliService.shared.searchPGCOutcome(keyword: trimmed, isMovie: currentKind == .movie, page: nextPage)
                guard kind == currentKind, !outcome.failed else { return }
                let existing = Set(pgcResults.map(\.id))
                pgcResults.append(contentsOf: outcome.items.filter { !existing.contains($0.id) })
                hasMore = outcome.items.count >= 20
            case .user:
                let outcome = await BiliService.shared.searchUsersOutcome(keyword: trimmed, page: nextPage)
                guard kind == currentKind, !outcome.failed else { return }
                let existing = Set(users.map(\.id))
                users.append(contentsOf: outcome.items.filter { !existing.contains($0.id) })
                hasMore = outcome.items.count >= 20
            case .live:
                let outcome = await BiliService.shared.searchLiveOutcome(keyword: trimmed, page: nextPage)
                guard kind == currentKind, !outcome.failed else { return }
                let existing = Set(liveResults.map(\.id))
                liveResults.append(contentsOf: outcome.items.filter { !existing.contains($0.id) })
                hasMore = outcome.items.count >= 20
            case .article:
                let outcome = await BiliService.shared.searchArticlesOutcome(keyword: trimmed, page: nextPage)
                guard kind == currentKind, !outcome.failed else { return }
                let existing = Set(articles.map(\.id))
                articles.append(contentsOf: outcome.items.filter { !existing.contains($0.id) })
                hasMore = outcome.items.count >= 20
            case .all:
                break
            }
            if kind == currentKind { page = nextPage }
        }
    }

    private func appendUniqueVideos(_ more: [Video]) {
        let existing = Set(results.map(\.id))
        results.append(contentsOf: more.filter { !existing.contains($0.id) })
    }
}
