import SwiftUI

/// 个人页：参考 IMG_6252 的设计逻辑——顶部图标快捷入口、头像 + 昵称 + 等级徽标、
/// 硬币/经验与经验进度条、数据行、四宫格入口、稍后再看与观看记录预览；
/// 材质保留真实的 Liquid Glass（顶部圆形玻璃按钮、玻璃资料卡与入口卡）。
struct ProfileView: View {
    @State private var showLogin = false
    @State private var watchLaterPreview: [Video] = []
    @State private var watchLaterTotal = 0
    @State private var isLoadingWatchLater = false

    private var profile: AccountProfile { AccountStore.shared.profile }
    private var accent: Color { SettingsStore.shared.accent.color }

    private var expText: String {
        if profile.nextExp > 0 { return "\(profile.exp)/\(profile.nextExp)" }
        if profile.exp > 0 { return "\(profile.exp)/\(profile.exp)" }
        return "—"
    }

    private var expProgress: Double {
        if profile.nextExp > 0 { return min(max(Double(profile.exp) / Double(profile.nextExp), 0), 1) }
        return profile.exp > 0 ? 1 : 0
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                topBar

                if AccountStore.shared.isSignedIn {
                    profileSection
                } else {
                    guestCard
                }

                if SettingsStore.shared.incognito {
                    HStack(spacing: 6) {
                        Image(systemName: "eye.slash")
                        Text("隐身模式 · 不记录观看历史")
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                }

                quickEntries

                if AccountStore.shared.isSignedIn {
                    watchLaterSection
                    historySection
                    accountSection
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 4)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("我的")
        .fullScreenCover(isPresented: $showLogin) {
            LoginView()
        }
        .task {
            await reload()
        }
        .refreshable {
            await reload()
        }
    }

    // MARK: - 顶部快捷图标行（参考图：纯图标快捷入口，右侧保留搜索）

    private var topBar: some View {
        HStack(spacing: 8) {
            NavigationLink(value: Route.messages) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 38, height: 38)
                        .contentShape(Circle())
                    if AccountStore.shared.messageUnread > 0 {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 8, height: 8)
                            .offset(x: -3, y: 3)
                    }
                }
            }
            .buttonStyle(.plain)
            .hitArea44()
            .appGlass(.circle)
            .accessibilityLabel("消息")

            NavigationLink(value: Route.downloads) {
                Image(systemName: "arrow.down.to.line")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 38, height: 38)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .hitArea44()
            .appGlass(.circle)
            .accessibilityLabel("离线缓存")

            NavigationLink(value: Route.followingPGC) {
                Image(systemName: "tv.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 38, height: 38)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .hitArea44()
            .appGlass(.circle)
            .accessibilityLabel("我的追番")

            NavigationLink {
                ThemeSettingsView()
            } label: {
                Image(systemName: "paintbrush.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 38, height: 38)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .hitArea44()
            .appGlass(.circle)
            .accessibilityLabel("主题与外观")

            NavigationLink(value: Route.settings) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 38, height: 38)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .hitArea44()
            .appGlass(.circle)
            .accessibilityLabel("设置")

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
    }

    // MARK: - 资料卡（头像、昵称 + 等级徽标、硬币/经验与进度条、数据行）

    private var profileSection: some View {
        GlassCard(cornerRadius: 22) {
            VStack(spacing: 16) {
                HStack(alignment: .center, spacing: 14) {
                    AsyncAvatar(url: profile.avatar, size: 64)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Text(profile.name)
                                .font(.title3.bold())
                                .lineLimit(1)
                            LevelBadge(level: profile.level, isVip: profile.isVip)
                        }
                        HStack(spacing: 14) {
                            Text("硬币 \(profile.coins)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("经验 \(expText)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.10))
                                Capsule()
                                    .fill(accent.opacity(0.88))
                                    .frame(width: max(3, geo.size.width * CGFloat(expProgress)))
                            }
                        }
                        .frame(height: 3)
                        .accessibilityHidden(true)
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 0) {
                    stat("关注", "\(profile.following)")
                    stat("粉丝", compactNumber(profile.followers))
                    stat("硬币", "\(profile.coins)")
                }
            }
            .padding(16)
        }
        .accessibilityIdentifier("profile-header-card")
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.headline)
                .monospacedDigit()
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var guestCard: some View {
        GlassCard(cornerRadius: 22) {
            VStack(spacing: 12) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(accent.opacity(0.8))
                Text("登录后同步历史、收藏与下载")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("登录 / 注册") { showLogin = true }
                    .buttonStyle(.borderedProminent)
                    .tint(SettingsStore.shared.accent.fillColor)
            }
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 四宫格快捷入口（离线缓存 / 观看记录 / 我的收藏 / 稍后再看）

    private var quickEntries: some View {
        GlassCard(cornerRadius: 20) {
            HStack(spacing: 0) {
                quickEntry("离线缓存", "arrow.down.circle.fill", .downloads)
                quickEntry("观看记录", "clock.arrow.circlepath", .history)
                quickEntry("我的收藏", "star.fill", .favorites)
                quickEntry("稍后再看", "clock.fill", .watchLater)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 4)
        }
    }

    private func quickEntry(_ title: String, _ symbol: String, _ route: Route) -> some View {
        NavigationLink(value: route) {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(height: 24)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(title)
    }

    // MARK: - 稍后再看预览

    private var watchLaterSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                NavigationLink(value: Route.watchLater) {
                    HStack(spacing: 6) {
                        Text("稍后再看")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text("\(watchLaterTotal > 0 ? watchLaterTotal : watchLaterPreview.count)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("稍后再看")
                Spacer(minLength: 0)
                Button {
                    Task { await loadWatchLater() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("刷新稍后再看")
            }

            if isLoadingWatchLater && watchLaterPreview.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else if watchLaterPreview.isEmpty {
                Text("暂无稍后再看")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 10)
            } else {
                LazyVGrid(columns: previewColumns, alignment: .leading, spacing: 12) {
                    ForEach(Array(watchLaterPreview.prefix(2))) { video in
                        previewCard(video: video, badge: video.durationLabel, progress: nil)
                    }
                }
            }
        }
        .accessibilityIdentifier("profile-watchlater-section")
    }

    // MARK: - 观看记录预览

    private var historySection: some View {
        let entries = Array(AccountStore.shared.history.prefix(2))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                NavigationLink(value: Route.history) {
                    HStack(spacing: 6) {
                        Text("观看记录")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        if AccountStore.shared.history.count > 0 {
                            Text("\(AccountStore.shared.history.count)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("观看记录")
                Spacer(minLength: 0)
                Button {
                    Task { await AccountStore.shared.refreshHistory() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("刷新观看记录")
            }

            if entries.isEmpty {
                Text("暂无观看记录")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 10)
            } else {
                LazyVGrid(columns: previewColumns, alignment: .leading, spacing: 12) {
                    ForEach(entries) { entry in
                        let badge = entry.progress >= 0.98
                            ? "已看完"
                            : "\(timeText(Int(entry.duration * entry.progress)))/\(timeText(Int(entry.duration)))"
                        previewCard(video: entry.video, badge: badge, progress: entry.progress)
                    }
                }
            }
        }
        .accessibilityIdentifier("profile-history-section")
    }

    private var previewColumns: [GridItem] {
        [GridItem(.flexible(), spacing: 10, alignment: .top), GridItem(.flexible(), spacing: 10, alignment: .top)]
    }

    /// 参考图右半部分的卡片：封面（右下角时长/进度胶囊，观看记录带底部进度线）+ 两行标题
    private func previewCard(video: Video, badge: String, progress: Double?) -> some View {
        NavigationLink(value: Route.video(video)) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    Color.clear
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        .overlay(
                            CoverImage(url: video.coverURL, cornerRadius: 12, expand: false)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(alignment: .bottom) {
                            if let progress {
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Rectangle().fill(Color.white.opacity(0.28))
                                        Rectangle()
                                            .fill(accent)
                                            .frame(width: geo.size.width * CGFloat(min(max(progress, 0), 1)))
                                    }
                                }
                                .frame(height: 2)
                                .padding(.horizontal, 8)
                                .padding(.bottom, 4)
                            }
                        }
                    if !badge.isEmpty {
                        Text(badge)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .padding(6)
                    }
                }
                Text(video.title)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(video.title)
    }

    // MARK: - 账号（多账号切换 / 添加账号 / 退出）

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "账号")
            VStack(spacing: 0) {
                ForEach(AccountStore.shared.savedAccounts, id: \.mid) { account in
                    Button {
                        guard account.mid != AccountStore.shared.profile.mid else { return }
                        Task { _ = await AccountStore.shared.switchAccount(mid: account.mid) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "person.crop.circle.fill")
                                .font(.title3)
                                .foregroundStyle(accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(account.name.isEmpty ? "B 站用户" : account.name)
                                    .font(.body)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text("UID \(account.mid)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if account.mid == AccountStore.shared.profile.mid {
                                Text("当前")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(accent)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("切换到 \(account.name.isEmpty ? "B 站用户" : account.name)")
                    RowDivider()
                }
                Button {
                    showLogin = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "person.badge.plus")
                            .font(.title3)
                            .foregroundStyle(accent)
                        Text("添加账号")
                            .font(.body)
                            .foregroundStyle(.primary)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
            }
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .appSurfaceBorder(cornerRadius: 14)

            Button(role: .destructive) {
                AccountStore.shared.signOut()
            } label: {
                Text("退出当前账号")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - 数据加载

    @MainActor
    private func reload() async {
        guard AccountStore.shared.isSignedIn else {
            watchLaterPreview = []
            watchLaterTotal = 0
            return
        }
        await AccountStore.shared.bootstrap()
        await loadWatchLater()
    }

    @MainActor
    private func loadWatchLater() async {
        guard AccountStore.shared.isSignedIn, !isLoadingWatchLater else { return }
        isLoadingWatchLater = true
        defer { isLoadingWatchLater = false }
        let page = await BiliService.shared.watchLaterPage(page: 1, keyword: "", pageSize: 4)
        watchLaterPreview = page.videos
        watchLaterTotal = page.total
        NSLog("%@", "[Profile] watchLater preview count=\(page.videos.count) total=\(page.total)")
    }
}

// MARK: - 历史记录

struct HistoryView: View {
    private let groups = ["今天", "昨天", "更早"]

    @State private var editing = false
    @State private var searchText = ""
    @State private var notice = ""
    @State private var showNotice = false
    @State private var showClearConfirm = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var trimmedQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// `.searchable` 的搜索词在本地对已加载的历史记录按标题 / UP 主名过滤（不区分大小写）。
    private var filteredHistory: [HistoryEntry] {
        let all = AccountStore.shared.history
        guard !trimmedQuery.isEmpty else { return all }
        return all.filter { entry in
            entry.video.title.localizedCaseInsensitiveContains(trimmedQuery)
                || entry.video.uploader.name.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    var body: some View {
        ScrollView {
            if !AccountStore.shared.isSignedIn {
                SignInRequiredView(message: "登录后即可同步观看历史记录")
                    .padding(.top, 20)
            } else if AccountStore.shared.isRefreshingHistory && AccountStore.shared.history.isEmpty {
                ProgressView("正在加载历史记录…")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
            } else if filteredHistory.isEmpty {
                VStack(spacing: 16) {
                    if trimmedQuery.isEmpty {
                        EmptyStateView(
                            symbol: "clock.arrow.circlepath",
                            title: "暂无观看记录",
                            message: "观看视频后会自动记录到这里（隐身模式下不记录）"
                        )
                    } else {
                        EmptyStateView(
                            symbol: "magnifyingglass",
                            title: "没有匹配的观看记录",
                            message: "换个关键词，或加载更多历史记录后再试"
                        )
                    }
                    if AccountStore.shared.historyHasMore {
                        loadMoreButton
                    }
                }
                .padding(.top, 30)
            } else {
                VStack(spacing: 16) {
                    ForEach(groups, id: \.self) { group in
                        let entries = filteredHistory.filter { $0.group == group }
                        if !entries.isEmpty {
                            SectionHeader(title: group)
                            ForEach(entries) { entry in
                                if editing {
                                    HStack(spacing: 8) {
                                        historyRow(entry)
                                        Button(role: .destructive) {
                                            delete(entry)
                                        } label: {
                                            Image(systemName: "trash.circle.fill")
                                                .font(.title3)
                                                .frame(width: 44, height: 44)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("删除 \(entry.video.title)")
                                    }
                                } else {
                                    NavigationLink(value: Route.video(entry.video)) {
                                        historyRow(entry)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    if AccountStore.shared.historyHasMore {
                        loadMoreButton
                    }
                }
                .padding(16)
                .padding(.bottom, 30)
            }
        }
        .background(WallpaperBackground())
        .navigationTitle("历史记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if AccountStore.shared.isSignedIn && !AccountStore.shared.history.isEmpty {
                    Button(editing ? "完成" : "编辑") {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { editing.toggle() }
                    }
                }
            }
            ToolbarItem(placement: .bottomBar) {
                if editing && !AccountStore.shared.history.isEmpty {
                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Label("清空历史", systemImage: "trash")
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "搜索观看记录")
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
        .confirmationDialog("清空全部观看历史？", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button("清空历史", role: .destructive) { clearAll() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将调用 B 站接口删除账号下的全部观看历史，无法撤销。")
        }
        .task {
            await AccountStore.shared.bootstrap()
        }
        .refreshable {
            await AccountStore.shared.refreshHistory()
        }
    }

    private var loadMoreButton: some View {
        Button {
            Task { await AccountStore.shared.loadMoreHistory() }
        } label: {
            HStack(spacing: 6) {
                if AccountStore.shared.isLoadingMoreHistory {
                    ProgressView().controlSize(.small)
                }
                Text(AccountStore.shared.isLoadingMoreHistory ? "加载中…" : "加载更多")
                    .font(.caption.weight(.medium))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
        .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
        .disabled(AccountStore.shared.isLoadingMoreHistory)
    }

    @ViewBuilder
    private func historyRow(_ entry: HistoryEntry) -> some View {
        HStack(spacing: 12) {
            ZStack(alignment: .bottom) {
                CoverImage(url: entry.video.coverURL, cornerRadius: 10)
                    .frame(width: 118, height: 70)
                ProgressView(value: entry.progress)
                    .progressViewStyle(.linear)
                    .tint(SettingsStore.shared.accent.color)
                    .frame(width: 106)
                    .padding(.bottom, 3)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(entry.video.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(entry.progressLabel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(entry.video.uploader.name)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !editing {
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .appSurfaceBorder(cornerRadius: 18)
    }

    private func delete(_ entry: HistoryEntry) {
        AccountStore.shared.history.removeAll { $0.id == entry.id }
        Task {
            let result = await BiliService.shared.deleteHistoryEntry(aid: entry.video.aid)
            if !result.ok {
                await MainActor.run {
                    notice = result.message
                    showNotice = true
                }
            }
        }
    }

    private func clearAll() {
        Task {
            let result = await BiliService.shared.clearHistory()
            if result.ok {
                AccountStore.shared.history.removeAll()
                AccountStore.shared.historyHasMore = false
                await MainActor.run {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { editing = false }
                }
            }
            await MainActor.run {
                notice = result.message
                showNotice = true
            }
        }
    }
}
