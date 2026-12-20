import SwiftUI

struct FollowView: View {
    @State private var kind: DynamicItem.Kind = .comprehensive
    @State private var items: [DynamicItem] = []
    @State private var followedAuthors: Set<String> = []
    @State private var likedIDs: Set<String> = []
    @State private var followConfirmation: (author: String, willFollow: Bool)?
    @State private var nextOffset = ""
    @State private var hasMore = false
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var notice = ""
    @State private var showNotice = false
    @State private var showPublish = false

    private var confirmBinding: Binding<Bool> {
        let pending = $followConfirmation
        return Binding(
            get: { pending.wrappedValue != nil },
            set: { presented in
                if !presented { pending.wrappedValue = nil }
            }
        )
    }

    /// 应用动态设置里的筛选、关键词过滤，再按标签过滤。
    private var filteredItems: [DynamicItem] {
        var list = items
        let tag = SettingsStore.shared.dynFilterTag
        if tag == "video" { list = list.filter { $0.video != nil } }
        if tag == "image" { list = list.filter { !$0.imageURLs.isEmpty } }
        if SettingsStore.shared.antiGoodsDyn {
            list = list.filter { !$0.text.contains("带货") && !$0.text.contains("广告") }
        }
        let keywords = SettingsStore.shared.dynKeywordFilter
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !keywords.isEmpty {
            list = list.filter { item in
                !keywords.contains { item.text.localizedCaseInsensitiveContains($0) }
            }
        }
        return list
    }

    /// 「综合」显示全部动态，其余按类型筛选。
    private var visibleItems: [DynamicItem] {
        switch kind {
        case .comprehensive: return filteredItems
        case .video: return filteredItems.filter { $0.video != nil }
        case .bangumi: return filteredItems.filter { $0.kind == .bangumi }
        }
    }

    var body: some View {
        Group {
            if !AccountStore.shared.isSignedIn {
                ScrollView {
                    SignInRequiredView(message: "登录后查看关注 UP 主的动态")
                        .padding(.horizontal, 20)
                }
                .background(WallpaperBackground())
            } else {
                feed
            }
        }
        .navigationTitle("关注")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showPublish = true
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 17, weight: .semibold))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("发布动态")
            }
        }
        .sheet(isPresented: $showPublish) {
            PublishDynamicView()
        }
        .confirmationDialog(
            followConfirmation?.willFollow == true ? "关注这个 UP 主？" : "取消关注这个 UP 主？",
            isPresented: confirmBinding,
            titleVisibility: .visible
        ) {
            if followConfirmation?.willFollow == true {
                Button("关注") { applyFollowDecision() }
            } else {
                Button("取消关注", role: .destructive) { applyFollowDecision() }
            }
            Button("再想想", role: .cancel) { followConfirmation = nil }
        } message: {
            Text(followConfirmation?.willFollow == true
                 ? "关注后可以在动态页看到 TA 的最新投稿。"
                 : "取消关注后将不再收到 TA 的动态更新。")
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
    }

    private var feed: some View {
        ScrollView {
            VStack(spacing: 14) {
                SegmentedPills(
                    items: DynamicItem.Kind.allCases,
                    label: { $0.rawValue },
                    selection: $kind
                )

                if isLoading && items.isEmpty {
                    ProgressView("正在加载动态…")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                } else if visibleItems.isEmpty {
                    EmptyStateView(
                        symbol: "flower",
                        title: "这里还没有动态",
                        message: "关注喜欢的 UP 主后，最新动态会出现在这里"
                    )
                } else {
                    LazyVStack(spacing: 14) {
                        ForEach(visibleItems) { item in
                            dynamicCard(item)
                        }
                    }

                    if hasMore {
                        Button {
                            Task { await loadMore() }
                        } label: {
                            HStack(spacing: 6) {
                                if isLoadingMore { ProgressView().controlSize(.small) }
                                Text(isLoadingMore ? "加载中…" : "加载更多动态")
                                    .font(.caption.weight(.medium))
                            }
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 44)
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                        .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                        .disabled(isLoadingMore)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(WallpaperBackground())
        .task { await load(reset: true) }
        .refreshable { await load(reset: true) }
    }

    // MARK: - 动态卡片

    private func dynamicCard(_ item: DynamicItem) -> some View {
        let following = followedAuthors.contains(item.author)
        let liked = likedIDs.contains(item.id)

        return GlassCard(cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    AsyncAvatar(url: item.avatar, size: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.author)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Text(item.timeText)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Button {
                        followConfirmation = (author: item.author, willFollow: !following)
                    } label: {
                        Text(following ? "已关注" : "+ 关注")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(following ? .secondary : .primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                }

                if !item.text.isEmpty {
                    Text(item.text)
                        .font(.body)
                        .lineLimit(6)
                }

                if !item.imageURLs.isEmpty {
                    threeImageGrid(item)
                }

                if let video = item.video {
                    NavigationLink(value: Route.video(video)) {
                        HStack(spacing: 10) {
                            CoverImage(url: video.coverURL, cornerRadius: 8)
                                .frame(width: 96, height: 60)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(video.title)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(2)
                                Text(video.uploader.name)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(8)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(PressableButtonStyle())
                }

                if SettingsStore.shared.showDynActionBar {
                    Divider().opacity(0.4)

                    HStack(spacing: 0) {
                        actionButton(
                        system: liked ? "hand.thumbsup.fill" : "hand.thumbsup",
                        count: item.likes + (liked ? 1 : 0),
                        active: liked
                    ) {
                        guard AccountStore.shared.isSignedIn else {
                            notice = "请先登录后点赞"
                            showNotice = true
                            return
                        }
                        let target = !liked
                        Task {
                            let result = await BiliService.shared.thumbDynamic(dynamicID: item.id, like: target)
                            if result.ok {
                                if target {
                                    likedIDs.insert(item.id)
                                } else {
                                    likedIDs.remove(item.id)
                                }
                            } else {
                                notice = result.message
                                showNotice = true
                            }
                        }
                    }
                    actionButton(system: "bubble.left", count: item.comments, active: false) {}
                        actionButton(system: "square.and.arrow.up", count: item.shares, active: false) {}
                        NavigationLink(value: Route.dynamic(item)) {
                            HStack(spacing: 5) {
                                Image(systemName: "list.bullet.rectangle")
                                    .font(.system(size: 15, weight: .medium))
                                Text("详情")
                                    .font(.caption)
                            }
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
        }
    }

    private func threeImageGrid(_ item: DynamicItem) -> some View {
        let count = min(item.imageURLs.count, 3)
        return HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                CoverImage(url: item.imageURLs[index], cornerRadius: 8)
                    .frame(maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fill)
                    .clipped()
            }
        }
    }

    private func actionButton(
        system: String,
        count: Int,
        active: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: system)
                    .font(.system(size: 15, weight: .medium))
                Text(compactNumber(count))
                    .font(.caption)
            }
            .foregroundStyle(active ? SettingsStore.shared.accent.color : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 数据

    @MainActor
    private func load(reset: Bool) async {
        if reset {
            isLoading = true
            nextOffset = ""
            items = []
            hasMore = false
        } else {
            isLoadingMore = true
        }
        defer {
            isLoading = false
            isLoadingMore = false
        }

        let page = await BiliService.shared.dynamicsFeed(offset: reset ? "" : nextOffset)
        if reset {
            items = page.items
            followedAuthors = Set(page.items.map(\.author))
        } else {
            let existing = Set(items.map(\.id))
            items.append(contentsOf: page.items.filter { !existing.contains($0.id) })
        }
        nextOffset = page.offset
        hasMore = page.hasMore && !page.offset.isEmpty
    }

    @MainActor
    private func loadMore() async {
        guard !isLoadingMore, hasMore else { return }
        await load(reset: false)
    }

    @MainActor
    private func applyFollowDecision() {
        guard let pending = followConfirmation else { return }
        if pending.willFollow {
            followedAuthors.insert(pending.author)
        } else {
            followedAuthors.remove(pending.author)
        }
        followConfirmation = nil
    }
}
