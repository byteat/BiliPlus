import SwiftUI

/// 个人页：登录状态、功能宫格、隐身模式与退出登录
struct ProfileView: View {
    private struct ActionItem: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let symbol: String
        let tint: Color
        let route: Route
    }

    @State private var showLogin = false

    private let actions: [ActionItem] = [
        ActionItem(title: L10n.t("消息", "Messages", traditional: "訊息"), subtitle: L10n.t("私信会话与聊天", "Private chats", traditional: "私訊會話與聊天"), symbol: "message.fill", tint: .blue, route: .messages),
        ActionItem(title: L10n.t("历史记录", "History", traditional: "歷史記錄"), subtitle: L10n.t("同步观看进度与记录", "Watch history & progress", traditional: "同步觀看進度與記錄"), symbol: "clock.arrow.circlepath", tint: .orange, route: .history),
        ActionItem(title: L10n.t("稍后再看", "Watch Later", traditional: "稍後再看"), subtitle: L10n.t("收藏想稍后观看的视频", "Saved for later", traditional: "收藏想稍後觀看的影片"), symbol: "bookmark.fill", tint: .purple, route: .watchLater),
        ActionItem(title: L10n.t("我的收藏", "Favorites", traditional: "我的收藏"), subtitle: L10n.t("收藏夹与收藏视频", "Folders & saved videos", traditional: "收藏夾與收藏影片"), symbol: "star.fill", tint: .pink, route: .favorites),
        ActionItem(title: L10n.t("我的追番", "Following Anime"), subtitle: L10n.t("追番与追剧列表", "Followed seasons", traditional: "追番與追劇列表"), symbol: "tv.fill", tint: .purple, route: .followingPGC),
        ActionItem(title: L10n.t("下载管理", "Downloads", traditional: "下載管理"), subtitle: L10n.t("已下载视频与离线播放", "Offline videos", traditional: "已下載影片與離線播放"), symbol: "arrow.down.circle.fill", tint: .green, route: .downloads),
        ActionItem(title: L10n.t("设置", "Settings", traditional: "設定"), subtitle: L10n.t("播放、弹幕、主题与隐私", "Playback, danmaku, theme & privacy", traditional: "播放、彈幕、主題與隱私"), symbol: "gearshape.fill", tint: .gray, route: .settings),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    Spacer(minLength: 0)
                    NavigationLink(value: Route.search) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.primary)
                            .frame(width: 40, height: 40)
                            .contentShape(Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .hitArea44()
                    .appGlass(.circle)
                    .accessibilityLabel("搜索")
                    .accessibilityIdentifier("top-search-button")
                }
                .padding(.horizontal, 4)

                if AccountStore.shared.isSignedIn {
                    profileCard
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

                SectionHeader(title: L10n.t("媒体库", "Library", traditional: "媒體庫"))
                VStack(spacing: 0) {
                    ForEach(Array(actions.enumerated()), id: \.element.id) { index, item in
                        NavigationLink(value: item.route) {
                            actionRow(item)
                        }
                        .buttonStyle(PressableButtonStyle())
                        if index < actions.count - 1 {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
                .appSurfaceBorder(cornerRadius: 14)

                if AccountStore.shared.isSignedIn {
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
                                        .foregroundStyle(SettingsStore.shared.accent.color)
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
                                            .foregroundStyle(SettingsStore.shared.accent.color)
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
                                    .foregroundStyle(SettingsStore.shared.accent.color)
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
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("我的")
        .fullScreenCover(isPresented: $showLogin) {
            LoginView()
        }
        .task {
            await AccountStore.shared.bootstrap()
        }
    }

    private var profileCard: some View {
        GlassCard(cornerRadius: 20) {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    AsyncAvatar(url: AccountStore.shared.profile.avatar, size: 64)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(AccountStore.shared.profile.name)
                            .font(.title3.bold())
                        PillLabel("LV\(AccountStore.shared.profile.level)", symbol: "diamond.fill")
                    }
                    Spacer()
                }

                HStack {
                    stat("硬币", "\(AccountStore.shared.profile.coins)")
                    stat("关注", "\(AccountStore.shared.profile.following)")
                    stat("粉丝", compactNumber(AccountStore.shared.profile.followers))
                }
            }
            .padding(16)
        }
    }

    private var guestCard: some View {
        GlassCard(cornerRadius: 20) {
            VStack(spacing: 12) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(SettingsStore.shared.accent.color.opacity(0.8))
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

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func actionRow(_ item: ActionItem) -> some View {
        HStack(spacing: 12) {
            SettingsIconBadge(symbol: item.symbol, tint: item.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(uiColor: .tertiaryLabel))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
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
