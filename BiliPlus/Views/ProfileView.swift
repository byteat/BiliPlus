import SwiftUI

/// 个人页：登录状态、功能宫格、隐身模式与退出登录
struct ProfileView: View {
    private struct ActionItem: Identifiable {
        let id = UUID()
        let title: String
        let symbol: String
        let route: Route
    }

    @State private var showLogin = false

    private let actions: [ActionItem] = [
        ActionItem(title: "历史记录", symbol: "clock.arrow.circlepath", route: .history),
        ActionItem(title: "稍后再看", symbol: "bookmark", route: .watchLater),
        ActionItem(title: "我的收藏", symbol: "star", route: .favorites),
        ActionItem(title: "下载管理", symbol: "arrow.down.circle", route: .downloads),
        ActionItem(title: "设置", symbol: "gearshape", route: .settings),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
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
                    .appGlass(.capsule)
                }

                SectionHeader(title: "功能")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(actions) { item in
                        NavigationLink(value: item.route) {
                            actionCell(item)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if AccountStore.shared.isSignedIn {
                    Button(role: .destructive) {
                        AccountStore.shared.signOut()
                    } label: {
                        Text("退出登录")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.glass)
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
                    .buttonStyle(.glass)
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

    private func actionCell(_ item: ActionItem) -> some View {
        VStack(spacing: 8) {
            Image(systemName: item.symbol)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(SettingsStore.shared.accent.color)
            Text(item.title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.05), lineWidth: 0.5)
        )
    }
}

// MARK: - 历史记录

struct HistoryView: View {
    private let groups = ["今天", "昨天", "更早"]

    @State private var editing = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if AccountStore.shared.history.isEmpty {
                    EmptyStateView(
                        symbol: "clock.arrow.circlepath",
                        title: "暂无观看记录",
                        message: "观看视频后会自动记录到这里（隐身模式下不记录）"
                    )
                } else {
                    ForEach(groups, id: \.self) { group in
                        let entries = AccountStore.shared.history.filter { $0.group == group }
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
                                        }
                                        .buttonStyle(.plain)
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
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("历史记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(editing ? "完成" : "编辑") {
                    withAnimation { editing.toggle() }
                }
            }
        }
        .task {
            await AccountStore.shared.bootstrap()
        }
        .refreshable {
            await AccountStore.shared.refreshHistory()
        }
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
        .appGlass(.rounded)
    }

    private func delete(_ entry: HistoryEntry) {
        AccountStore.shared.history.removeAll { $0.id == entry.id }
    }
}
