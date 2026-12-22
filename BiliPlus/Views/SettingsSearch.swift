import SwiftUI

/// 设置内搜索：按关键词匹配设置分组标题、子页标题与说明（中英文均可），点击结果直接跳转对应子页。
/// 用数据描述每个设置入口，与 SettingsView 的分组顺序一致。
enum SettingsSearch {
    struct Entry: Identifiable {
        let id: String
        let section: String
        let sectionEN: String
        let title: String
        let titleEN: String
        let subtitle: String
        let symbol: String
        let keywords: String

        var searchableText: String {
            [section, sectionEN, title, titleEN, subtitle, keywords]
                .joined(separator: " ")
                .lowercased()
        }
    }

    /// 21 个设置入口，与 SettingsView 现有分组一一对应
    static let entries: [Entry] = [
        Entry(id: "home", section: "通用", sectionEN: "General", title: "首页与推荐", titleEN: "Home & Feed", subtitle: "默认标签、推荐来源、卡片展示", symbol: "house.fill", keywords: "feed recommend 推荐 标签"),
        Entry(id: "card", section: "通用", sectionEN: "General", title: "视频卡片", titleEN: "Video Cards", subtitle: "双列 / 单列 / 紧凑单列", symbol: "square.grid.2x2.fill", keywords: "card layout 卡片 布局"),
        Entry(id: "theme", section: "通用", sectionEN: "General", title: "主题与外观", titleEN: "Theme & Appearance", subtitle: "深浅色、主题色、壁纸、玻璃样式", symbol: "paintbrush.fill", keywords: "theme color glass wallpaper 主题 颜色 玻璃 壁纸 深色"),
        Entry(id: "layout", section: "通用", sectionEN: "General", title: "布局与导航", titleEN: "Layout & Navigation", subtitle: "底部标签、玻璃导航、播放器位置", symbol: "rectangle.split.3x1.fill", keywords: "layout tab dock 底栏 导航 标签"),
        Entry(id: "language", section: "通用", sectionEN: "General", title: "语言与地区", titleEN: "Language & Region", subtitle: "简中 / 繁中 / English", symbol: "globe", keywords: "language region 语言 地区"),

        Entry(id: "playback", section: "播放", sectionEN: "Playback", title: "播放设置", titleEN: "Playback", subtitle: "播放器、画质、音质、自动播放", symbol: "play.rectangle.fill", keywords: "player quality speed 播放器 画质 音质 倍速"),
        Entry(id: "danmaku", section: "播放", sectionEN: "Playback", title: "弹幕设置", titleEN: "Danmaku", subtitle: "开关、字号、透明度、速度、行高", symbol: "text.bubble.fill", keywords: "danmaku block 弹幕 屏蔽 字号"),
        Entry(id: "source", section: "播放", sectionEN: "Playback", title: "画质与视频源", titleEN: "Quality & Video Source", subtitle: "默认画质、音质、解码格式、自定义 CDN", symbol: "slider.horizontal.3", keywords: "cdn codec quality 画质 解码 线路"),
        Entry(id: "sponsor", section: "播放", sectionEN: "Playback", title: "空降助手", titleEN: "SponsorBlock", subtitle: "跳过恰饭、片头片尾等片段", symbol: "forward.end.fill", keywords: "sponsorblock skip 空降 跳过"),

        Entry(id: "reply", section: "内容", sectionEN: "Content", title: "评论设置", titleEN: "Comments", subtitle: "默认排序、折叠行数、显示内容", symbol: "bubble.left.and.bubble.right.fill", keywords: "comment reply 评论 回复"),
        Entry(id: "dynamic", section: "内容", sectionEN: "Content", title: "动态设置", titleEN: "Dynamics", subtitle: "刷新周期、过滤关键词、折叠展示", symbol: "flower.fill", keywords: "dynamic feed 动态 过滤"),
        Entry(id: "search", section: "内容", sectionEN: "Content", title: "搜索设置", titleEN: "Search", subtitle: "搜索建议、热搜、历史记录", symbol: "magnifyingglass", keywords: "search history trending 搜索 历史 热搜"),
        Entry(id: "followingpgc", section: "内容", sectionEN: "Content", title: "我的追番", titleEN: "Following Anime", subtitle: "追番与追剧更新", symbol: "tv.fill", keywords: "follow bangumi pgc anime 追番 番剧 追剧"),

        Entry(id: "download", section: "存储与下载", sectionEN: "Storage & Downloads", title: "下载设置", titleEN: "Download Settings", subtitle: "默认画质、音质、保存位置", symbol: "arrow.down.circle.fill", keywords: "download quality 下载 画质 保存"),
        Entry(id: "downloads", section: "存储与下载", sectionEN: "Storage & Downloads", title: "下载管理", titleEN: "Downloads", subtitle: "任务进度、离线播放与清理", symbol: "tray.and.arrow.down.fill", keywords: "downloads queue offline 下载 队列 离线"),
        Entry(id: "storage", section: "存储与下载", sectionEN: "Storage & Downloads", title: "存储与清理", titleEN: "Storage & Cleanup", subtitle: "缓存占用、清理图片/下载/搜索", symbol: "internaldrive.fill", keywords: "storage cache clean 存储 缓存 清理"),

        Entry(id: "privacy", section: "账号与网络", sectionEN: "Account & Network", title: "账号与隐私", titleEN: "Account & Privacy", subtitle: "隐身模式、登录状态、消息设置", symbol: "lock.shield.fill", keywords: "privacy account incognito 隐私 账号 登录 隐身"),
        Entry(id: "network", section: "账号与网络", sectionEN: "Account & Network", title: "网络与缓存", titleEN: "Network & Cache", subtitle: "重试、代理、缓存上限", symbol: "antenna.radiowaves.left.and.right", keywords: "network proxy cache retry 网络 代理 缓存 重试"),
        Entry(id: "advanced", section: "账号与网络", sectionEN: "Account & Network", title: "高级设置", titleEN: "Advanced", subtitle: "快捷收藏、AI 总结等", symbol: "gearshape.2.fill", keywords: "advanced quick fav ai 高级 收藏 总结"),
        Entry(id: "messages", section: "账号与网络", sectionEN: "Account & Network", title: "消息中心", titleEN: "Messages", subtitle: "回复、@ 与系统消息", symbol: "bubble.left.and.bubble.right.fill", keywords: "message notify reply 消息 通知 回复"),

        Entry(id: "webdav", section: "备份与同步", sectionEN: "Backup & Sync", title: "WebDAV 备份", titleEN: "WebDAV Backup", subtitle: "把设置备份到 WebDAV，或从备份恢复", symbol: "externaldrive.badge.icloud", keywords: "webdav backup restore 备份 恢复"),

        Entry(id: "about", section: "关于", sectionEN: "About", title: "关于 BiliPlus", titleEN: "About BiliPlus", subtitle: "版本、项目说明与致谢", symbol: "info.circle.fill", keywords: "about version credits 关于 版本 致谢"),
    ]

    static func results(for query: String) -> [Entry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return entries.filter { $0.searchableText.contains(q) }
    }
}

/// 设置入口 id → 目标子页（设置内搜索结果与路由共用）
struct SettingsEntryDestination: View {
    let id: String

    var body: some View {
        switch id {
        case "home": HomeSettingsView()
        case "card": VideoCardSettingsView()
        case "theme": ThemeSettingsView()
        case "layout": LayoutSettingsView()
        case "language": LanguageSettingsView()
        case "playback": PlaybackSettingsView()
        case "danmaku": DanmakuSettingsView()
        case "source": VideoSourceSettingsView()
        case "sponsor": SponsorBlockView()
        case "reply": ReplySettingsView()
        case "dynamic": DynamicSettingsView()
        case "search": SearchSettingsView()
        case "followingpgc": FollowPGCView()
        case "messages": MessagesView()
        case "download": DownloadSettingsView()
        case "downloads": DownloadsView()
        case "storage": StorageSettingsView()
        case "privacy": PrivacySettingsView()
        case "network": NetworkSettingsView()
        case "advanced": AdvancedSettingsView()
        case "webdav": WebDAVSettingsView()
        case "about": AboutView()
        default: SettingsView()
        }
    }
}

/// 搜索结果行：纯展示内容，由外层 NavigationLink 接管点击（内部不能再放 Button/手势）
struct SettingsSearchRow: View {
    let entry: SettingsSearch.Entry

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(SettingsStore.shared.accent.color)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text("\(entry.section) · \(entry.subtitle)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }
}
