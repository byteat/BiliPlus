import SwiftUI

enum AppTab: Int, Identifiable, CaseIterable {
    case home, follow, category, mine

    static var allCases: [AppTab] { [.home, .follow, .category, .mine] }
    static var allKeys: [String] { allCases.map(\.key) }

    var id: Int { rawValue }
    var key: String { String(rawValue) }
    var title: String {
        switch self {
        case .home: return "首页"
        case .follow: return "关注"
        case .category: return "分区"
        case .mine: return "我的"
        }
    }
    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .follow: return "flower.fill"
        case .category: return "square.grid.2x2.fill"
        case .mine: return "person.crop.circle.fill"
        }
    }
}

struct RootTabView: View {
    @State private var selection: AppTab = .home
    @State private var path = NavigationPath()
    @State private var showSearch = false

    /// 只展示设置里开启的标签
    private var visibleTabs: [AppTab] {
        let tabs = AppTab.allCases.filter { SettingsStore.shared.isTabEnabled($0) }
        return tabs.isEmpty ? [.home] : tabs
    }

    /// 标签越少，单个标签越宽；底栏整体宽度随标签数量变化
    private var tabWidth: CGFloat {
        min(78, max(52, 260 / CGFloat(visibleTabs.count)))
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        switch tab {
        case .home: HomeView()
        case .follow: FollowView()
        case .category: CategoryView()
        case .mine: ProfileView()
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .bottom) {
                WallpaperBackground()

                TabView(selection: $selection) {
                    ForEach(visibleTabs) { tab in
                        tabContent(for: tab)
                            .tag(tab)
                    }
                }
                .toolbar(.hidden, for: .tabBar)
                .padding(.bottom, 96)

                VStack(spacing: 10) {
                    if let video = PlayerStore.shared.current, PlayerStore.shared.isMini {
                        MiniPlayerBar(video: video) {
                            PlayerStore.shared.expand()
                            path.append(Route.video(video))
                        }
                        .padding(.horizontal, 16)
                    }

                    GlassEffectContainer(spacing: 18) {
                        HStack(spacing: 4) {
                            ForEach(visibleTabs) { tab in
                                Button {
                                    withAnimation(.snappy) { selection = tab }
                                } label: {
                                    VStack(spacing: 3) {
                                        Image(systemName: tab.symbol)
                                            .font(.system(size: 21, weight: .semibold))
                                        Text(tab.title)
                                            .font(.caption2.weight(.medium))
                                    }
                                    .foregroundStyle(selection == tab ? SettingsStore.shared.accent.color : .secondary)
                                    .frame(width: tabWidth)
                                    .padding(.vertical, 9)
                                }
                                .buttonStyle(.plain)
                                .appGlass(.capsule)
                            }

                            Button {
                                showSearch = true
                            } label: {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 22, weight: .semibold))
                                    .frame(width: 46, height: 46)
                            }
                            .buttonStyle(.plain)
                            .appGlass(.circle)
                        }
                        .padding(.horizontal, visibleTabs.count <= 2 ? 16 : 10)
                    }
                    .animation(.snappy, value: visibleTabs.map(\.key))
                }
                .padding(.bottom, 12)
            }
            .navigationDestination(for: Route.self) { route in
                destination(for: route)
            }
        }
        .fullScreenCover(isPresented: $showSearch) {
            SearchView()
        }
        .onChange(of: SettingsStore.shared.enabledTabs) { _, _ in
            // 关闭当前所在标签时自动回到第一个仍然开启的标签
            if !visibleTabs.contains(selection) { selection = visibleTabs[0] }
        }
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .video(let video):
            VideoDetailView(video: video)
        case .search:
            SearchView()
        case .settings:
            SettingsView()
        case .downloads:
            DownloadsView()
        case .live(let title, let viewers):
            LiveRoomView(title: title, viewers: viewers)
        case .category(let category):
            CategoryDetailView(category: category)
        case .user(let uploader):
            UserProfileView(uploader: uploader)
        case .history:
            HistoryView()
        case .watchLater:
            CollectionView(title: "稍后再看", videos: Array(DemoData.videos[3...7]))
        case .favorites:
            CollectionView(title: "我的收藏", videos: Array(DemoData.videos[1...5]))
        }
    }
}

// MARK: - 悬浮迷你播放器

private struct MiniPlayerBar: View {
    let video: Video
    let expand: () -> Void

    var body: some View {
        GlassCard(cornerRadius: 20) {
            HStack(spacing: 12) {
                CoverImage(url: video.coverURL, cornerRadius: 10)
                    .frame(width: 56, height: 42)
                VStack(alignment: .leading, spacing: 3) {
                    Text(video.title).font(.caption.weight(.semibold)).lineLimit(1)
                    Text(video.uploader.name).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                Button { PlayerStore.shared.toggle() } label: {
                    Image(systemName: PlayerStore.shared.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title2)
                }
                .buttonStyle(.plain)
                Button { PlayerStore.shared.close() } label: {
                    Image(systemName: "xmark").font(.caption.weight(.bold))
                }
                .buttonStyle(.plain)
            }
            .padding(10)
            .contentShape(Rectangle())
            .onTapGesture(perform: expand)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

// MARK: - UP 主空间 / 收藏类简单页面

struct UserProfileView: View {
    let uploader: Uploader

    private var uploads: [Video] {
        DemoData.videos.filter { $0.uploader.name == uploader.name }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    AsyncAvatar(url: uploader.face, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(uploader.name).font(.title3.bold())
                        Text("UP 主 · \(uploads.count) 个投稿").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(uploads) { video in VideoCard(video: video) }
                }
            }
            .padding()
        }
        .background(WallpaperBackground())
        .navigationTitle(uploader.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CollectionView: View {
    let title: String
    let videos: [Video]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                ForEach(videos) { video in VideoCard(video: video) }
            }
            .padding()
        }
        .background(WallpaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
