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
    @State private var users: [SearchUser] = []
    @State private var pgcResults: [BangumiItem] = []
    @State private var liveResults: [LiveRoomItem] = []
    @State private var articles: [SearchArticle] = []
    @State private var safariURL: SafariURL?
    @State private var defaultKeyword = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            if SettingsStore.shared.enableSearchWord, defaultKeyword.isEmpty,
               let word = await BiliService.shared.defaultSearchKeyword() {
                defaultKeyword = word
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
                    .padding(.horizontal, 8)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .appSurfaceBorder(cornerRadius: 18)
    }

    private var searchPlaceholder: String {
        if SettingsStore.shared.enableSearchWord, !defaultKeyword.isEmpty {
            return defaultKeyword
        }
        return "搜索视频、UP 主"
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
                .appGlass(.circle)
                .hitArea44()
        }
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
                        .overlay(Capsule().stroke(Color(uiColor: .separator), lineWidth: 0.5))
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

    private var resultCount: Int {
        switch kind {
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
            } else if resultCount == 0 {
                EmptyStateView(
                    symbol: "magnifyingglass",
                    title: "没有找到相关内容",
                    message: "换个关键词或筛选条件再试试"
                )
                .padding(.top, 40)
            } else {
                switch kind {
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
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                    .lineLimit(1)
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
                    .lineLimit(1)
                if !user.sign.isEmpty {
                    Text(user.sign)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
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
                        .background(SettingsStore.shared.accent.color.opacity(0.9), in: Capsule())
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
                    .lineLimit(1)
                if !room.watchedText.isEmpty {
                    Text(room.watchedText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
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
        let order = sort.rawValue
        let duration = durationFilter.rawValue
        let currentKind = kind
        results = []
        users = []
        pgcResults = []
        liveResults = []
        articles = []
        Task {
            switch currentKind {
            case .video:
                results = await BiliService.shared.search(
                    keyword: trimmed, kind: .video, order: order, duration: duration
                )
            case .bangumi, .movie:
                pgcResults = await BiliService.shared.searchPGC(
                    keyword: trimmed, isMovie: currentKind == .movie
                )
            case .user:
                users = await BiliService.shared.searchUsers(keyword: trimmed, order: order)
            case .live:
                liveResults = await BiliService.shared.searchLive(keyword: trimmed)
            case .article:
                articles = await BiliService.shared.searchArticles(keyword: trimmed)
            }
            isSearching = false
        }
    }
}
