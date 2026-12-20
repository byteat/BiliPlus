import SwiftUI

/// 未登录时的统一提示
struct SignInRequiredView: View {
    let message: String
    @State private var showLogin = false

    var body: some View {
        VStack(spacing: 14) {
            EmptyStateView(
                symbol: "person.crop.circle.badge.exclamationmark",
                title: "需要登录",
                message: message
            )
            Button("登录 / 注册") { showLogin = true }
                .buttonStyle(.borderedProminent)
                .tint(SettingsStore.shared.accent.fillColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 30)
        .fullScreenCover(isPresented: $showLogin) {
            LoginView()
        }
    }
}

// MARK: - 稍后再看

struct WatchLaterView: View {
    @State private var videos: [Video] = []
    @State private var isLoading = true

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double: return [GridItem(.adaptive(minimum: 165), spacing: 12)]
        case .single, .compactSingle: return [GridItem(.flexible())]
        }
    }

    var body: some View {
        ScrollView {
            if !AccountStore.shared.isSignedIn {
                SignInRequiredView(message: "登录后即可查看稍后再看列表")
            } else if isLoading && videos.isEmpty {
                ProgressView("正在加载稍后再看…")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
            } else if videos.isEmpty {
                EmptyStateView(
                    symbol: "bookmark",
                    title: "稍后再看是空的",
                    message: "在视频播放页点击更多菜单加入稍后再看"
                )
                .padding(.top, 50)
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
        .navigationTitle("稍后再看")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @MainActor
    private func load() async {
        guard AccountStore.shared.isSignedIn else {
            isLoading = false
            return
        }
        isLoading = true
        defer { isLoading = false }
        videos = await BiliService.shared.watchLaterVideos()
    }
}

// MARK: - 收藏夹列表

struct FavoritesView: View {
    @State private var folders: [FavoriteFolder] = []
    @State private var isLoading = true
    @State private var editing = false
    @State private var selected: Set<Int> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showCreate = false
    @State private var newFolderTitle = ""
    @State private var notice = ""
    @State private var showNotice = false

    var body: some View {
        ScrollView {
            if !AccountStore.shared.isSignedIn {
                SignInRequiredView(message: "登录后即可查看收藏夹")
            } else if isLoading && folders.isEmpty {
                ProgressView("正在加载收藏夹…")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
            } else if folders.isEmpty {
                EmptyStateView(
                    symbol: "star",
                    title: "暂无收藏夹",
                    message: "在 B 站收藏视频后会显示在这里"
                )
                .padding(.top, 50)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(folders) { folder in
                        NavigationLink(value: Route.favoriteFolder(id: folder.id, title: folder.title)) {
                            GlassCard(cornerRadius: 18) {
                                HStack(spacing: 12) {
                                    CoverImage(url: folder.coverURL, cornerRadius: 10)
                                        .frame(width: 96, height: 60)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(folder.title)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                        Text("\(folder.mediaCount) 个视频")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if editing {
                                        Image(systemName: selected.contains(folder.id)
                                              ? "checkmark.circle.fill" : "circle")
                                            .font(.title3)
                                            .foregroundStyle(selected.contains(folder.id)
                                                              ? SettingsStore.shared.accent.color : .secondary)
                                    } else {
                                        Image(systemName: "chevron.right")
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(10)
                            }
                        }
                        .buttonStyle(PressableButtonStyle())
                        .disabled(editing)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            guard editing else { return }
                            if selected.contains(folder.id) {
                                selected.remove(folder.id)
                            } else {
                                selected.insert(folder.id)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .background(WallpaperBackground())
        .navigationTitle("我的收藏")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 10) {
                    Button {
                        showCreate = true
                    } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    if !folders.isEmpty {
                        Button(editing ? "完成" : "编辑") {
                            withAnimation(reduceMotion ? nil : MotionToken.ui) { editing.toggle() }
                            selected.removeAll()
                        }
                    }
                }
            }
            ToolbarItem(placement: .bottomBar) {
                if editing {
                    Button(role: .destructive) {
                        let ids = Array(selected)
                        selected.removeAll()
                        Task {
                            let result = await BiliService.shared.deleteFavoriteFolders(ids: ids)
                            await MainActor.run {
                                notice = result.message
                                showNotice = true
                            }
                            await load()
                        }
                    } label: {
                        Label("删除选中", systemImage: "trash")
                            .foregroundStyle(.red)
                    }
                    .disabled(selected.isEmpty)
                }
            }
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
        .sheet(isPresented: $showCreate) {
            favoriteCreateSheet
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private var favoriteCreateSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("收藏夹名称")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("请输入名称", text: $newFolderTitle)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(
                        Color(uiColor: .secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                Spacer()
            }
            .padding(18)
            .background(WallpaperBackground())
            .navigationTitle("新建收藏夹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { showCreate = false }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("创建") {
                        let title = newFolderTitle
                        newFolderTitle = ""
                        showCreate = false
                        Task {
                            let result = await BiliService.shared.createFavoriteFolder(title: title)
                            await MainActor.run {
                                notice = result.message
                                showNotice = true
                            }
                            await load()
                        }
                    }
                    .disabled(newFolderTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }

    @MainActor
    private func load() async {
        guard AccountStore.shared.isSignedIn else {
            isLoading = false
            return
        }
        isLoading = true
        defer { isLoading = false }
        if AccountStore.shared.profile.mid == 0 {
            await AccountStore.shared.refreshProfile()
        }
        folders = await BiliService.shared.favoriteFolders(mid: AccountStore.shared.profile.mid)
    }
}

// MARK: - 收藏夹视频

struct FavoriteVideosView: View {
    let mediaID: Int
    let title: String

    @State private var videos: [Video] = []
    @State private var page = 1
    @State private var hasMore = false
    @State private var total = 0
    @State private var isLoading = true
    @State private var isLoadingMore = false

    private var gridColumns: [GridItem] {
        switch SettingsStore.shared.cardStyle {
        case .double: return [GridItem(.adaptive(minimum: 165), spacing: 12)]
        case .single, .compactSingle: return [GridItem(.flexible())]
        }
    }

    var body: some View {
        ScrollView {
            if isLoading && videos.isEmpty {
                ProgressView("正在加载收藏内容…")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
            } else if videos.isEmpty {
                EmptyStateView(
                    symbol: "star",
                    title: "收藏夹为空",
                    message: "这个收藏夹里还没有视频"
                )
                .padding(.top, 50)
            } else {
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(videos) { video in
                        VideoCard(video: video)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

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
                    .padding(.bottom, 24)
                }
            }
        }
        .background(WallpaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load(reset: true) }
        .refreshable { await load(reset: true) }
    }

    @MainActor
    private func load(reset: Bool) async {
        if reset {
            page = 1
            isLoading = true
            videos = []
        } else {
            isLoadingMore = true
        }
        defer {
            isLoading = false
            isLoadingMore = false
        }
        let result = await BiliService.shared.favoriteVideos(mediaID: mediaID, page: page)
        if reset {
            videos = result.videos
            total = result.total
        } else {
            let existing = Set(videos.map(\.id))
            videos.append(contentsOf: result.videos.filter { !existing.contains($0.id) })
        }
        hasMore = result.hasMore
    }

    @MainActor
    private func loadMore() async {
        guard !isLoadingMore, hasMore else { return }
        page += 1
        await load(reset: false)
    }
}
