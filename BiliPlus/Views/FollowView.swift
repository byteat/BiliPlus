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
    @State private var selectedAuthorMid: Int?
    @State private var watchLaterAdded: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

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

    /// 当前列表里出现过的 UP 主（去重、保持出现顺序），用于头像栏。
    private var followedAuthors: [(mid: Int, name: String, face: String)] {
        var seen = Set<Int>()
        var result: [(mid: Int, name: String, face: String)] = []
        for item in items where item.authorMid > 0 && !seen.contains(item.authorMid) {
            seen.insert(item.authorMid)
            result.append((item.authorMid, item.author, item.avatar))
            if result.count >= 12 { break }
        }
        return result
    }

    var body: some View {
        Group {
            if !AccountStore.shared.isSignedIn && !ProcessInfo.processInfo.arguments.contains("--demo-dynamics") {
                signedOutView
            } else {
                feed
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

    /// 未登录态：与「稍后再看」一致的玻璃顶栏 + 大标题 + 垂直居中的登录提示，不再使用系统导航栏
    private var signedOutView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Spacer(minLength: 0)
                NavigationLink(value: Route.search) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .hitArea44()
                .appGlass(.circle)
                .accessibilityLabel("搜索")
                .accessibilityIdentifier("top-search-button")
            }
            Text("动态")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.primary)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            SignInRequiredView(message: "登录后查看关注 UP 主的动态")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 104)
        .ignoresSafeArea(.container, edges: .bottom)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var feed: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                topBar
                Text("动态")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.primary)
                    .padding(.leading, 4)
                    .accessibilityAddTraits(.isHeader)
                avatarBar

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
                    .frame(maxWidth: .infinity)
                } else if visibleItems.isEmpty {
                    EmptyStateView(
                        symbol: "flower",
                        title: selectedAuthorMid == nil ? "这里还没有动态" : "这位 UP 主暂时没有符合条件的动态",
                        message: selectedAuthorMid == nil ? "关注喜欢的 UP 主后，最新动态会出现在这里" : "点上方「全部」查看其他 UP 主的动态"
                    )
                    .frame(maxWidth: .infinity)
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
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 104)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .toolbar(.hidden, for: .navigationBar)
        .task { await load(reset: true) }
        .refreshable { await load(reset: true) }
    }

    // MARK: - 顶部：玻璃胶囊分段 + 发布圆钮

    private var topBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                ForEach(DynamicItem.Kind.allCases) { item in
                    Button {
                        withAnimation(reduceMotion ? nil : MotionToken.selection) {
                            kind = item
                        }
                    } label: {
                        Text(item.rawValue)
                            .font(.subheadline.weight(kind == item ? .semibold : .regular))
                            .foregroundStyle(kind == item ? Color.white : Color.primary)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .background {
                                if kind == item {
                                    Capsule().fill(SettingsStore.shared.accent.fillColor)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(kind == item ? .isSelected : [])
                }
            }
            .padding(4)
            .appGlass(.capsule)

            Spacer(minLength: 0)

            NavigationLink(value: Route.search) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 40, height: 40)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .hitArea44()
            .appGlass(.circle)
            .accessibilityLabel("搜索")
            .accessibilityIdentifier("top-search-button")

            Button {
                showPublish = true
            } label: {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                    .frame(width: 46, height: 46)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
            .appGlass(.circle)
            .accessibilityLabel("发布动态")
        }
    }

    // MARK: - 横向头像栏（全部 + 已关注 UP 头像；最新一位有未读时显示红点）

    private var avatarBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 16) {
                Button {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { selectedAuthorMid = nil }
                } label: {
                    VStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                                .frame(width: 54, height: 54)
                            Image(systemName: "play.tv.fill")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(SettingsStore.shared.accent.color)
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if selectedAuthorMid == nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(SettingsStore.shared.accent.color)
                                    .background(Circle().fill(.white))
                                    .offset(x: 2, y: 2)
                            }
                        }
                        Text("全部")
                            .font(.caption2.weight(selectedAuthorMid == nil ? .semibold : .regular))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    .frame(width: 62)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("全部动态")
                .accessibilityAddTraits(selectedAuthorMid == nil ? .isSelected : [])

                ForEach(followedAuthors, id: \.mid) { author in
                    Button {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) {
                            selectedAuthorMid = selectedAuthorMid == author.mid ? nil : author.mid
                        }
                    } label: {
                        VStack(spacing: 6) {
                            AsyncAvatar(url: author.face, size: 54)
                                .overlay(
                                    Circle().stroke(
                                        selectedAuthorMid == author.mid
                                            ? SettingsStore.shared.accent.color
                                            : Color.clear,
                                        lineWidth: 2.5
                                    )
                                )
                                .overlay(alignment: .topTrailing) {
                                    if AccountStore.shared.hasNewDynamics,
                                       followedAuthors.first?.mid == author.mid,
                                       selectedAuthorMid != author.mid {
                                        Circle()
                                            .fill(Color.red)
                                            .frame(width: 11, height: 11)
                                            .overlay(Circle().stroke(.white, lineWidth: 1.5))
                                            .offset(x: 1, y: -1)
                                    }
                                }
                            Text(author.name)
                                .font(.caption2.weight(selectedAuthorMid == author.mid ? .semibold : .regular))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .frame(width: 62)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(author.name) 的动态")
                    .accessibilityAddTraits(selectedAuthorMid == author.mid ? .isSelected : [])
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
        }
        .appGlass(.capsule)
    }

    // MARK: - 动态卡片（内容卡片用系统材质 + 主题着色近似参考图半透明卡片，不用 glassEffect）

    private func dynamicCard(_ item: DynamicItem) -> some View {
        let following = followOverrides[item.authorMid] ?? item.followed
        let liked = likedIDs.contains(item.id)
        let shareURL = URL(string: "https://t.bilibili.com/\(item.id)")
        let cardShape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        let tint = SettingsStore.shared.accent.fillColor

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                AsyncAvatar(url: item.avatar, size: 44)
                    .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 1.5))
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.author)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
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
                            .foregroundStyle(following ? .secondary : SettingsStore.shared.accent.color)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().stroke(.white.opacity(0.4), lineWidth: 0.8))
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
                // 布局按用户要求：左下角点赞；中间评论 + 添加到稍后再看；右边分享
                HStack(spacing: 6) {
                    Button {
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
                    } label: {
                        capsuleLabel(
                            symbol: liked ? "heart.fill" : "heart",
                            text: compactNumber(item.likes + (liked ? 1 : 0)),
                            active: liked,
                            expand: false
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("点赞 \(item.likes)")
                    .accessibilityIdentifier("dyn-like-\(item.id)")

                    Spacer(minLength: 0)

                    NavigationLink(value: Route.dynamic(item)) {
                        capsuleLabel(symbol: "bubble.left", text: compactNumber(item.comments), active: false, expand: false)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("评论 \(item.comments)")
                    .accessibilityIdentifier("dyn-comment-\(item.id)")

                    Button {
                        addToWatchLater(item)
                    } label: {
                        capsuleLabel(
                            symbol: watchLaterAdded.contains(item.id) ? "clock.fill" : "clock",
                            text: watchLaterAdded.contains(item.id) ? "已添加" : "稍后再看",
                            active: watchLaterAdded.contains(item.id),
                            expand: false
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .layoutPriority(1)
                    .accessibilityLabel(watchLaterAdded.contains(item.id) ? "已加入稍后再看" : "添加到稍后再看")
                    .accessibilityIdentifier("dyn-watchlater-\(item.id)")

                    Spacer(minLength: 0)

                    if let shareURL {
                        ShareLink(item: shareURL) {
                            capsuleLabel(symbol: "arrowshape.turn.up.right", text: "分享", active: false, expand: false)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel("分享动态")
                        .accessibilityIdentifier("dyn-share-\(item.id)")
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: cardShape)
        .background(
            LinearGradient(
                colors: [
                    Color.white.opacity(colorScheme == .dark ? 0.10 : 0.34),
                    tint.opacity(colorScheme == .dark ? 0.10 : 0.14),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: cardShape
        )
        .overlay(cardShape.stroke(Color.white.opacity(colorScheme == .dark ? 0.22 : 0.55), lineWidth: 1))
        .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: 4)
    }

    private func capsuleLabel(
        symbol: String,
        text: String?,
        active: Bool,
        expand: Bool = true
    ) -> some View {
        let accent = SettingsStore.shared.accent.color
        return HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
            if let text {
                Text(text)
                    .font(.footnote.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .foregroundStyle(active ? Color.white : accent)
        .padding(.horizontal, 9)
        .frame(maxWidth: expand ? .infinity : nil)
        .frame(minHeight: 40)
        .background(
            active ? AnyShapeStyle(accent) : AnyShapeStyle(.ultraThinMaterial),
            in: Capsule()
        )
        .overlay(Capsule().stroke(Color.white.opacity(active ? 0 : 0.5), lineWidth: 0.8))
        .contentShape(Capsule())
    }

    private func addToWatchLater(_ item: DynamicItem) {
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后加入稍后再看"
            showNotice = true
            return
        }
        guard let video = item.video else {
            notice = "这条动态没有可加入稍后再看的视频"
            showNotice = true
            return
        }
        if watchLaterAdded.contains(item.id) { return }
        Task {
            let result = await BiliService.shared.addToWatchLater(aid: video.aid, bvid: video.bvid)
            if result.ok {
                watchLaterAdded.insert(item.id)
            } else {
                notice = result.message
                showNotice = true
            }
        }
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

        // 仅 UI 测试探针：未登录时用本地示例动态验证卡片操作栏布局（不写入任何真实数据）
        if !AccountStore.shared.isSignedIn, ProcessInfo.processInfo.arguments.contains("--demo-dynamics") {
            if reset { items = DemoData.dynamics }
            loadFailed = false
            hasMore = false
            return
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
