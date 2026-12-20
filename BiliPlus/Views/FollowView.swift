import SwiftUI

struct FollowView: View {
    private struct PendingFollow {
        let mid: Int
        let author: String
        let willFollow: Bool
    }

    @State private var kind: DynamicItem.Kind = .comprehensive
    @State private var items: [DynamicItem] = []
    @State private var followOverrides: [Int: Bool] = [:]
    @State private var likedIDs: Set<String> = []
    @State private var followConfirmation: PendingFollow?
    @State private var followBusy = false
    @State private var nextOffset = ""
    @State private var hasMore = false
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var loadFailed = false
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
        .navigationTitle("动态")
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
                } else if loadFailed && items.isEmpty {
                    VStack(spacing: 12) {
                        EmptyStateView(
                            symbol: "wifi.exclamationmark",
                            title: "动态加载失败",
                            message: "网络异常或接口风控，请稍后重试"
                        )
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
        let following = followOverrides[item.authorMid] ?? item.followed
        let liked = likedIDs.contains(item.id)
        let shareURL = URL(string: "https://t.bilibili.com/\(item.id)")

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
                    if SettingsStore.shared.showFollowStatus && item.authorMid > 0 {
                        Button {
                            followConfirmation = PendingFollow(
                                mid: item.authorMid,
                                author: item.author,
                                willFollow: !following
                            )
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
                        .disabled(followBusy)
                    }
                }

                DynamicContentView(item: item, textLineLimit: 6)

                if SettingsStore.shared.showDynInteraction {
                    HStack(spacing: 10) {
                        Label("\(compactNumber(item.likes)) 人点赞", systemImage: "hand.thumbsup")
                        Label("\(compactNumber(item.comments)) 条评论", systemImage: "bubble.left")
                        Label("\(compactNumber(item.shares)) 次转发", systemImage: "arrow.2.squarepath")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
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

                        NavigationLink(value: Route.dynamic(item)) {
                            HStack(spacing: 5) {
                                Image(systemName: "bubble.left")
                                    .font(.system(size: 15, weight: .medium))
                                Text(compactNumber(item.comments))
                                    .font(.caption)
                            }
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("评论 \(item.comments)")

                        if let shareURL {
                            ShareLink(item: shareURL) {
                                HStack(spacing: 5) {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.system(size: 15, weight: .medium))
                                    Text(compactNumber(item.shares))
                                        .font(.caption)
                                }
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("分享动态")
                        }

                        NavigationLink(value: Route.dynamic(item)) {
                            HStack(spacing: 5) {
                                Image(systemName: "list.bullet.rectangle")
                                    .font(.system(size: 15, weight: .medium))
                                Text("详情")
                                    .font(.caption)
                            }
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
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
            .frame(minHeight: 44)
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
        loadFailed = page.failed
        if reset {
            items = page.items
            if let topID = page.items.first?.id {
                AccountStore.shared.markDynamicsSeen(topID: topID)
            }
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

    private func applyFollowDecision() {
        guard let pending = followConfirmation, !followBusy else { return }
        followConfirmation = nil
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后关注 UP 主"
            showNotice = true
            return
        }
        followBusy = true
        Task {
            let result = await BiliService.shared.followUser(mid: pending.mid, follow: pending.willFollow)
            if result.ok {
                followOverrides[pending.mid] = pending.willFollow
            } else {
                notice = result.message
                showNotice = true
            }
            followBusy = false
        }
    }
}
