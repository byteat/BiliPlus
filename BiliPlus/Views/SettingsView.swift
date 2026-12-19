import SwiftUI
import UIKit

/// 设置主页：按 PiliPlus / iOS 设置分组，所有设置项统一入口。
struct SettingsView: View {
    @State private var showLogin = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                accountCard

                SectionHeader(title: "通用")
                SettingsGroup {
                    SettingsLinkRow(
                        title: "首页与推荐",
                        subtitle: "默认标签、推荐来源、卡片展示",
                        value: SettingsStore.shared.homeDefaultTab,
                        symbol: "house.fill",
                        tint: .blue
                    ) { HomeSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "视频卡片",
                        subtitle: "双列 / 单列 / 紧凑单列",
                        value: SettingsStore.shared.cardStyle.label,
                        symbol: "square.grid.2x2.fill",
                        tint: .indigo
                    ) { VideoCardSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "主题与外观",
                        subtitle: "深浅色、主题色、壁纸、玻璃样式",
                        value: SettingsStore.shared.accent.label,
                        symbol: "paintbrush.fill",
                        tint: .pink
                    ) { ThemeSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "布局与导航",
                        subtitle: "底部标签、玻璃导航、播放器位置",
                        value: "\(SettingsStore.shared.enabledTabs.count) 个标签",
                        symbol: "rectangle.split.3x1.fill",
                        tint: .teal
                    ) { LayoutSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "语言与地区",
                        value: SettingsStore.shared.language.label,
                        symbol: "globe",
                        tint: .cyan
                    ) { LanguageSettingsView() }
                }

                SectionHeader(title: "播放")
                SettingsGroup {
                    SettingsLinkRow(
                        title: "播放设置",
                        subtitle: "播放器、画质、音质、解码、手势",
                        value: SettingsStore.shared.playerMode.label,
                        symbol: "play.rectangle.fill",
                        tint: SettingsStore.shared.accent.color
                    ) { PlaybackSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "弹幕设置",
                        subtitle: "开关、字号、透明度、速度、行高",
                        value: SettingsStore.shared.danmakuEnabled ? "已开启" : "已关闭",
                        symbol: "text.bubble.fill",
                        tint: .orange
                    ) { DanmakuSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "画质与视频源",
                        subtitle: "自定义 CDN、音质、免登录 1080P",
                        symbol: "slider.horizontal.3",
                        tint: .purple
                    ) { VideoSourceSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "空降助手",
                        subtitle: "跳过恰饭、片头片尾等片段",
                        value: SettingsStore.shared.enableSponsorBlock ? "已开启" : "已关闭",
                        symbol: "forward.end.fill",
                        tint: .green
                    ) { SponsorBlockView() }
                }

                SectionHeader(title: "内容")
                SettingsGroup {
                    SettingsLinkRow(
                        title: "评论设置",
                        subtitle: "默认排序、折叠行数、显示内容",
                        symbol: "bubble.left.and.bubble.right.fill",
                        tint: .blue
                    ) { ReplySettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "动态设置",
                        subtitle: "刷新周期、过滤关键词、折叠展示",
                        symbol: "flower.fill",
                        tint: .pink
                    ) { DynamicSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "搜索设置",
                        subtitle: "搜索建议、热搜、历史记录",
                        symbol: "magnifyingglass",
                        tint: .indigo
                    ) { SearchSettingsView() }
                }

                SectionHeader(title: "存储与下载")
                SettingsGroup {
                    SettingsLinkRow(
                        title: "下载设置",
                        subtitle: "默认画质、音质、保存位置",
                        value: SettingsStore.shared.downloadQuality,
                        symbol: "arrow.down.circle.fill",
                        tint: .green
                    ) { DownloadSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "下载管理",
                        subtitle: "任务进度、离线播放与清理",
                        value: "\(DownloadManager.shared.finishedTasks.count)",
                        symbol: "tray.and.arrow.down.fill",
                        tint: .blue
                    ) { DownloadsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "存储与清理",
                        subtitle: "缓存占用、清理图片/下载/搜索",
                        symbol: "internaldrive.fill",
                        tint: .orange
                    ) { StorageSettingsView() }
                }

                SectionHeader(title: "账号与网络")
                SettingsGroup {
                    SettingsLinkRow(
                        title: "账号与隐私",
                        subtitle: "隐身模式、登录状态、消息设置",
                        value: SettingsStore.shared.incognito ? "隐身" : (AccountStore.shared.isSignedIn ? "已登录" : "未登录"),
                        symbol: "lock.shield.fill",
                        tint: .teal
                    ) { PrivacySettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "网络与缓存",
                        subtitle: "HTTP/2、重试、代理、缓存上限",
                        symbol: "antenna.radiowaves.left.and.right",
                        tint: .purple
                    ) { NetworkSettingsView() }
                    RowDivider()
                    SettingsLinkRow(
                        title: "高级设置",
                        subtitle: "图片菜单、Live Photo、快捷收藏等",
                        symbol: "gearshape.2.fill",
                        tint: .gray
                    ) { AdvancedSettingsView() }
                }

                SectionHeader(title: "关于")
                SettingsGroup {
                    SettingsLinkRow(
                        title: "关于 BiliPlus",
                        value: "1.2",
                        symbol: "info.circle.fill",
                        tint: SettingsStore.shared.accent.color
                    ) { AboutView() }
                }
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

    private var accountCard: some View {
        Button {
            if !AccountStore.shared.isSignedIn {
                showLogin = true
            }
        } label: {
            HStack(spacing: 12) {
                if AccountStore.shared.isSignedIn {
                    AsyncAvatar(url: AccountStore.shared.profile.avatar, size: 52)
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
                    Text(AccountStore.shared.isSignedIn ? AccountStore.shared.profile.name : "未登录")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(AccountStore.shared.isSignedIn
                         ? "UID \(AccountStore.shared.profile.mid) · LV\(AccountStore.shared.profile.level)"
                         : "点击扫码登录，同步历史、收藏与动态")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !AccountStore.shared.isSignedIn {
                    Text("登录")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(14)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.primary.opacity(0.05), lineWidth: 0.5)
            )
        }
        .buttonStyle(PressableButtonStyle())
    }
}
