import SwiftUI
import UIKit

/// 设置主页：按 PiliPlus / iOS 设置分组，所有设置项统一入口。
struct SettingsView: View {
    @FocusState private var searchFocused: Bool
    @State private var showLogin = false
    @State private var searchText = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                accountCard

                // 设置内搜索：中文/英文标题与说明匹配，实时过滤
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("搜索设置", text: $searchText)
                        .textFieldStyle(.plain)
                        .focused($searchFocused)
                        .autocorrectionDisabled()
                        .accessibilityLabel("搜索设置")
                        .accessibilityIdentifier("settings-search-field")
                    if !searchText.isEmpty {
                        // 文章规范：搜索框有字时「捏」出清除按钮（缩放 + 透明度，弹簧 256/19.2）
                        Button {
                            withAnimation(MotionToken.press) { searchText = "" }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                                .frame(width: 32, height: 32)
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressableButtonStyle())
                        .transition(.scale(scale: 0.55, anchor: .trailing).combined(with: .opacity))
                        .accessibilityLabel("清除搜索")
                    }
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .glassField(.capsule, focused: searchFocused)
                .animation(MotionToken.press, value: searchText.isEmpty)

                if !searchText.isEmpty {
                    settingsSearchResults
                } else {
                SectionHeader(title: L10n.t("通用", "General"))
                SettingsGroup {
                    SettingsLinkRow(
                        title: L10n.t("首页与推荐", "Home & Feed"),
                        subtitle: "默认标签、推荐来源、卡片展示",
                        value: SettingsStore.shared.homeDefaultTab,
                        symbol: "house.fill",
                        tint: .blue
                    ) { HomeSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("视频卡片", "Video Cards"),
                        subtitle: "双列 / 单列 / 紧凑单列",
                        value: SettingsStore.shared.cardStyle.label,
                        symbol: "square.grid.2x2.fill",
                        tint: .indigo
                    ) { VideoCardSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("主题与外观", "Theme & Appearance"),
                        subtitle: "深浅色、主题色、壁纸、玻璃样式",
                        value: SettingsStore.shared.accent.label,
                        symbol: "paintbrush.fill",
                        tint: .pink
                    ) { ThemeSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("布局与导航", "Layout & Navigation"),
                        subtitle: "底部标签、玻璃导航、播放器位置",
                        value: "\(SettingsStore.shared.enabledTabs.count) 个标签",
                        symbol: "rectangle.split.3x1.fill",
                        tint: .teal
                    ) { LayoutSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("语言与地区", "Language & Region"),
                        value: SettingsStore.shared.language.label,
                        symbol: "globe",
                        tint: .cyan
                    ) { LanguageSettingsView() }
                }

                SectionHeader(title: L10n.t("播放", "Playback"))
                SettingsGroup {
                    SettingsLinkRow(
                        title: L10n.t("播放设置", "Playback"),
                        subtitle: "播放器、画质、音质、自动播放",
                        value: "默认播放器",
                        symbol: "play.rectangle.fill",
                        tint: SettingsStore.shared.accent.color
                    ) { PlaybackSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("弹幕设置", "Danmaku"),
                        subtitle: "开关、字号、透明度、速度、行高",
                        value: SettingsStore.shared.danmakuEnabled ? "已开启" : "已关闭",
                        symbol: "text.bubble.fill",
                        tint: .orange
                    ) { DanmakuSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("画质与视频源", "Quality & Video Source"),
                        subtitle: "默认画质、音质、解码格式、CDN 线路",
                        symbol: "slider.horizontal.3",
                        tint: .purple
                    ) { VideoSourceSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("空降助手", "SponsorBlock"),
                        subtitle: "跳过恰饭、片头片尾等片段",
                        value: SettingsStore.shared.enableSponsorBlock ? "已开启" : "已关闭",
                        symbol: "forward.end.fill",
                        tint: .green
                    ) { SponsorBlockView() }
                }

                SectionHeader(title: L10n.t("内容", "Content"))
                SettingsGroup {
                    SettingsLinkRow(
                        title: L10n.t("评论设置", "Comments"),
                        subtitle: "默认排序、折叠行数、显示内容",
                        symbol: "bubble.left.and.bubble.right.fill",
                        tint: .blue
                    ) { ReplySettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("动态设置", "Dynamics"),
                        subtitle: "刷新周期、过滤关键词、折叠展示",
                        symbol: "arrow.triangle.2.circlepath",
                        tint: .pink
                    ) { DynamicSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("搜索设置", "Search"),
                        subtitle: "搜索建议、热搜、历史记录",
                        symbol: "magnifyingglass",
                        tint: .indigo
                    ) { SearchSettingsView() }
                }

                SectionHeader(title: L10n.t("存储与下载", "Storage & Downloads"))
                SettingsGroup {
                    SettingsLinkRow(
                        title: L10n.t("下载设置", "Download Settings"),
                        subtitle: "默认画质、音质、保存位置",
                        value: SettingsStore.shared.downloadQuality,
                        symbol: "arrow.down.circle.fill",
                        tint: .green
                    ) { DownloadSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("下载管理", "Downloads"),
                        subtitle: "任务进度、离线播放与清理",
                        value: "\(DownloadManager.shared.finishedTasks.count)",
                        symbol: "tray.and.arrow.down.fill",
                        tint: .blue
                    ) { DownloadsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("存储与清理", "Storage & Cleanup"),
                        subtitle: "缓存占用、清理图片/下载/搜索",
                        symbol: "internaldrive.fill",
                        tint: .orange
                    ) { StorageSettingsView() }
                }

                SectionHeader(title: L10n.t("账号与网络", "Account & Network"))
                SettingsGroup {
                    SettingsLinkRow(
                        title: L10n.t("账号与隐私", "Account & Privacy"),
                        subtitle: "隐身模式、登录状态、消息设置",
                        value: SettingsStore.shared.incognito ? "隐身" : ((DemoData.isScreenshotDemoMode || AccountStore.shared.isSignedIn) ? "已登录" : "未登录"),
                        symbol: "lock.shield.fill",
                        tint: .teal
                    ) { PrivacySettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("网络与缓存", "Network & Cache"),
                        subtitle: "重试、代理、缓存上限",
                        symbol: "antenna.radiowaves.left.and.right",
                        tint: .purple
                    ) { NetworkSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: L10n.t("高级设置", "Advanced"),
                        subtitle: "快捷收藏、AI 总结等",
                        symbol: "gearshape.2.fill",
                        tint: .gray
                    ) { AdvancedSettingsView() }
                }

                SectionHeader(title: L10n.t("备份与同步", "Backup & Sync"))
                SettingsGroup {
                    SettingsLinkRow(
                        title: L10n.t("备份与恢复", "Backup & Restore"),
                        subtitle: "本地文件或 WebDAV 导出/导入全部设置与账号",
                        value: WebDAVConfigStore.current.isConfigured ? "WebDAV 已配置" : "本地 / WebDAV",
                        symbol: "externaldrive.badge.icloud",
                        tint: .blue
                    ) { WebDAVSettingsView() }
                }

                SectionHeader(title: L10n.t("关于", "About"))
                SettingsGroup {
                    SettingsLinkRow(
                        title: L10n.t("关于 BiliPlus", "About BiliPlus"),
                        value: AppVersion.short,
                        symbol: "info.circle.fill",
                        tint: SettingsStore.shared.accent.color
                    ) { AboutView() }
                }
                } // end else (no search)
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .background(WallpaperBackground())
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showLogin) {
            LoginView()
        }
    }

    /// 设置内搜索结果：按关键词过滤 20 个设置入口，点击跳转对应子页
    @ViewBuilder
    private var settingsSearchResults: some View {
        let results = SettingsSearch.results(for: searchText)
        if results.isEmpty {
            EmptyStateView(
                symbol: "magnifyingglass",
                title: "没有找到设置",
                message: "换个关键词试试，例如「弹幕」「画质」「WebDAV」"
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 60)
            .accessibilityIdentifier("settings-search-empty")
        } else {
            SettingsGroup {
                ForEach(results) { entry in
                    NavigationLink {
                        SettingsEntryDestination(id: entry.id)
                    } label: {
                        SettingsSearchRow(entry: entry)
                    }
                    .buttonStyle(.plain)
                    if entry.id != results.last?.id { RowDivider() }
                }
            }
            Text("找到 \(results.count) 项设置")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("settings-search-count")
        }
    }

    private var accountCard: some View {
        Group {
            if (DemoData.isScreenshotDemoMode || AccountStore.shared.isSignedIn) {
                NavigationLink(value: Route.user(Uploader(
                    id: (DemoData.isScreenshotDemoMode ? DemoData.screenshotProfile : AccountStore.shared.profile).mid,
                    name: (DemoData.isScreenshotDemoMode ? DemoData.screenshotProfile : AccountStore.shared.profile).name,
                    face: (DemoData.isScreenshotDemoMode ? DemoData.screenshotProfile : AccountStore.shared.profile).avatar
                ))) {
                    accountCardContent
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier("settings-account-card")
            } else {
                Button { showLogin = true } label: { accountCardContent }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityIdentifier("settings-account-card")
            }
        }
    }

    private var accountCardContent: some View {
        GlassCard(cornerRadius: 16) {
            HStack(spacing: 12) {
                if (DemoData.isScreenshotDemoMode || AccountStore.shared.isSignedIn) {
                    AsyncAvatar(url: (DemoData.isScreenshotDemoMode ? DemoData.screenshotProfile : AccountStore.shared.profile).avatar, size: 52)
                } else {
                    ZStack {
                        Circle().fill(SettingsStore.shared.accent.color.opacity(0.15))
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(SettingsStore.shared.accent.color)
                    }
                    .frame(width: 52, height: 52)
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text((DemoData.isScreenshotDemoMode || AccountStore.shared.isSignedIn) ? (DemoData.isScreenshotDemoMode ? DemoData.screenshotProfile : AccountStore.shared.profile).name : L10n.t("未登录", "Not signed in"))
                            .font(.headline)
                            .foregroundStyle(.primary)
                        if (DemoData.isScreenshotDemoMode || AccountStore.shared.isSignedIn) {
                            LevelBadge(level: (DemoData.isScreenshotDemoMode ? DemoData.screenshotProfile : AccountStore.shared.profile).level, isVip: (DemoData.isScreenshotDemoMode ? DemoData.screenshotProfile : AccountStore.shared.profile).isVip)
                        }
                    }
                    Text((DemoData.isScreenshotDemoMode || AccountStore.shared.isSignedIn)
                         ? "UID \(String((DemoData.isScreenshotDemoMode ? DemoData.screenshotProfile : AccountStore.shared.profile).mid))"
                         : "点击扫码登录，同步历史、收藏与动态")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !(DemoData.isScreenshotDemoMode || AccountStore.shared.isSignedIn) {
                    Text(L10n.t("登录", "Sign in"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(14)
        }
    }
}
