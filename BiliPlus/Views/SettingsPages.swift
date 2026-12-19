import SwiftUI
import UIKit

// MARK: - 首页与推荐

struct HomeSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "首页与推荐") {
            SettingsGroup {
                PlainPickerRow(
                    title: "默认标签",
                    options: HomeFeed.allCases.map { ($0.rawValue, $0.rawValue) },
                    selection: settingsBinding(\.homeDefaultTab)
                )
                RowDivider()
                PlainPickerRow(
                    title: "推荐来源",
                    subtitle: "App 推荐使用热门/综合排序",
                    options: [("App 推荐", "app"), ("Web 推荐", "web")],
                    selection: settingsBinding(\.recommendSource)
                )
                RowDivider()
                PlainToggleRow(title: "首页显示直播", isOn: settingsBinding(\.showLiveOnHome))
                RowDivider()
                PlainToggleRow(title: "启动时自动刷新", isOn: settingsBinding(\.refreshOnLaunch))
            }

            SectionHeader(title: "视频卡片展示")
            SettingsGroup {
                PlainToggleRow(title: "显示 UP 主名称", isOn: settingsBinding(\.showUploaderName))
                RowDivider()
                PlainToggleRow(title: "显示关注状态", isOn: settingsBinding(\.showFollowStatus))
                RowDivider()
                PlainToggleRow(title: "显示播放数据", subtitle: "播放量、弹幕、发布时间", isOn: settingsBinding(\.showVideoStat))
                RowDivider()
                PlainToggleRow(title: "显示播放量", isOn: settingsBinding(\.showViewCount))
                RowDivider()
                PlainToggleRow(title: "显示弹幕数", isOn: settingsBinding(\.showDanmakuCount))
            }
            SettingsFooterText(text: "这些开关会即时应用到首页、搜索、排行、分区中的视频卡片。")
        }
    }
}

struct VideoCardSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "视频卡片") {
            SectionHeader(title: "布局")
            SettingsGroup {
                ForEach(VideoCardStyle.allCases) { style in
                    PlainChoiceRow(
                        title: style.label,
                        subtitle: subtitle(for: style),
                        selected: SettingsStore.shared.cardStyle == style
                    ) {
                        withAnimation(.snappy) {
                            SettingsStore.shared.cardStyle = style
                        }
                    }
                    if style != VideoCardStyle.allCases.last { RowDivider() }
                }
            }

            SectionHeader(title: "预览")
            VideoCard(video: DemoData.videos[0])
                .padding(.horizontal, 4)
                .allowsHitTesting(false)
        }
    }

    private func subtitle(for style: VideoCardStyle) -> String {
        switch style {
        case .double: return "两列网格，封面 16:9"
        case .single: return "左图右文，信息更完整"
        case .compactSingle: return "紧凑左图右文，统计单行显示"
        }
    }
}

// MARK: - 主题与外观

struct ThemeSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "主题与外观") {
            preview

            SectionHeader(title: "外观模式")
            SettingsGroup {
                ForEach(AppearanceMode.allCases) { mode in
                    PlainChoiceRow(title: mode.label, selected: SettingsStore.shared.appearance == mode) {
                        withAnimation(.snappy) { SettingsStore.shared.appearance = mode }
                    }
                    if mode != AppearanceMode.allCases.last { RowDivider() }
                }
            }

            SettingsGroup {
                PlainToggleRow(title: "纯黑主题", subtitle: "深色模式下使用纯黑背景", isOn: settingsBinding(\.pureBlackTheme))
                RowDivider()
                PlainPickerRow(
                    title: "界面缩放",
                    options: [("紧凑 90%", 0.9), ("标准 100%", 1.0), ("舒展 110%", 1.1), ("大号 120%", 1.2)],
                    selection: settingsBinding(\.interfaceScale)
                )
            }

            SectionHeader(title: "主题色")
            SettingsGroup {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 12)], spacing: 12) {
                    ForEach(AccentTheme.allCases) { theme in
                        Button {
                            withAnimation(.snappy) { SettingsStore.shared.accent = theme }
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle().fill(theme.color).frame(width: 32, height: 32)
                                    if SettingsStore.shared.accent == theme {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                                Text(theme.label)
                                    .font(.caption2)
                                    .foregroundStyle(SettingsStore.shared.accent == theme ? theme.color : .secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(12)
            }

            SectionHeader(title: "液态玻璃样式")
            SettingsGroup {
                ForEach(GlassStyle.allCases) { style in
                    PlainChoiceRow(title: style.label, subtitle: glassSubtitle(style), selected: SettingsStore.shared.glassStyle == style) {
                        SettingsStore.shared.glassStyle = style
                    }
                    if style != GlassStyle.allCases.last { RowDivider() }
                }
            }
            SettingsFooterText(text: "液态玻璃用于底部标签栏、播放器控件、弹窗与浮动按钮；内容卡片保持系统分组背景以保证可读性。")

            SectionHeader(title: "浅色壁纸")
            SettingsGroup {
                PlainPickerRow(
                    title: "浅色模式背景",
                    options: WallpaperStyle.allCases.map { ($0.label, $0) },
                    selection: settingsBinding(\.lightWallpaper)
                )
            }
            SectionHeader(title: "深色壁纸")
            SettingsGroup {
                PlainPickerRow(
                    title: "深色模式背景",
                    options: WallpaperStyle.allCases.map { ($0.label, $0) },
                    selection: settingsBinding(\.darkWallpaper)
                )
            }
        }
    }

    private var preview: some View {
        ZStack {
            WallpaperBackground()
                .frame(height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    SettingsIconBadge(symbol: "play.fill", tint: SettingsStore.shared.accent.color)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("BiliPlus").font(.headline)
                        Text("主题与液态玻璃实时预览").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "text.bubble.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                        .frame(width: 34, height: 34)
                        .appGlass(.circle)
                }
                HStack(spacing: 8) {
                    Text("标准玻璃")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .appGlass(.capsule)
                    Text("胶囊按钮")
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .appGlass(.capsule)
                    Spacer()
                }
            }
            .padding(14)
        }
    }

    private func glassSubtitle(_ style: GlassStyle) -> String {
        switch style {
        case .regular: return "系统默认 Liquid Glass"
        case .clear: return "更通透，适合壁纸背景"
        case .tinted: return "跟随主题色染色"
        case .identity: return "关闭玻璃效果，使用系统材质"
        }
    }
}

// MARK: - 布局与导航

struct LayoutSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "布局与导航") {
            SectionHeader(title: "底部标签")
            SettingsGroup {
                ForEach(AppTab.allCases) { tab in
                    PlainToggleRow(
                        title: tab.title,
                        isOn: Binding(
                            get: { SettingsStore.shared.isTabEnabled(tab) },
                            set: { SettingsStore.shared.setTab(tab, enabled: $0) }
                        )
                    )
                    if tab != AppTab.allCases.last { RowDivider() }
                }
            }
            SettingsFooterText(text: "开启的标签越少，原生 Liquid Glass 底栏会自动收窄；至少保留一个标签。")

            SectionHeader(title: "导航与布局")
            SettingsGroup {
                PlainToggleRow(title: "顶部标签居中", subtitle: "首页与动态页标签在栏内居中", isOn: settingsBinding(\.centerTabs))
                RowDivider()
                PlainPickerRow(
                    title: "底栏尺寸",
                    options: [("紧凑", "small"), ("标准", "medium"), ("宽松", "large")],
                    selection: settingsBinding(\.dockSize)
                )
                RowDivider()
                PlainToggleRow(title: "液态玻璃导航栏", isOn: settingsBinding(\.glassNavBar))
                RowDivider()
                PlainToggleRow(title: "评论改为玻璃面板", subtitle: "竖屏视频页使用可拖拽评论面板", isOn: settingsBinding(\.commentSheet))
                RowDivider()
                PlainToggleRow(title: "侧滑关闭二级页面", isOn: settingsBinding(\.slideDismiss))
                RowDivider()
                PlainToggleRow(title: "展示追番时间表", isOn: settingsBinding(\.showPgcTimeline))
            }
        }
    }
}

struct LanguageSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "语言与地区") {
            SectionHeader(title: "界面语言")
            SettingsGroup {
                ForEach(AppLanguage.allCases) { language in
                    PlainChoiceRow(
                        title: language.label,
                        subtitle: language == .english ? "English interface labels where available" : nil,
                        selected: SettingsStore.shared.language == language
                    ) {
                        SettingsStore.shared.language = language
                        applyLocale(language)
                    }
                    if language != AppLanguage.allCases.last { RowDivider() }
                }
            }
            SettingsFooterText(text: "语言设置会立即更新应用区域设置，并持久化保存；视频标题、评论等 B 站内容保持原文。")
        }
    }

    private func applyLocale(_ language: AppLanguage) {
        let identifier: String
        switch language {
        case .simplified: identifier = "zh-Hans"
        case .traditional: identifier = "zh-Hant"
        case .english: identifier = "en"
        }
        UserDefaults.standard.set([identifier], forKey: "AppleLanguages")
    }
}

// MARK: - 播放设置

struct PlaybackSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "播放设置") {
            SectionHeader(title: "播放器")
            SettingsGroup {
                ForEach(PlayerMode.allCases) { mode in
                    PlainChoiceRow(title: mode.label, subtitle: mode == .classic ? "控制栏顶部常驻显示视频标题" : "紧凑状态胶囊", selected: SettingsStore.shared.playerMode == mode) {
                        SettingsStore.shared.playerMode = mode
                    }
                    if mode != PlayerMode.allCases.last { RowDivider() }
                }
                RowDivider()
                PlainToggleRow(title: "进入页面自动播放", isOn: settingsBinding(\.autoPlayOnEnter))
                RowDivider()
                PlainToggleRow(title: "自动连播下一个", isOn: settingsBinding(\.autoPlayNext))
                RowDivider()
                PlainToggleRow(title: "硬件解码", subtitle: "AVPlayer 默认启用硬件解码，关闭后仅用于兼容模式", isOn: settingsBinding(\.enableHardwareDecode))
            }

            SectionHeader(title: "画质与解码")
            SettingsGroup {
                PlainPickerRow(
                    title: "默认画质",
                    options: [
                        ("8K 超清", 127), ("4K 超清", 120), ("1080P60", 116),
                        ("1080P+", 112), ("1080P", 80), ("720P", 64),
                        ("480P", 32), ("360P", 16),
                    ],
                    selection: settingsBinding(\.defaultQuality)
                )
                RowDivider()
                PlainPickerRow(
                    title: "默认音质",
                    options: [("最高", "highest"), ("192K", "192"), ("132K", "132"), ("64K", "64")],
                    selection: settingsBinding(\.defaultAudioQuality)
                )
                RowDivider()
                PlainPickerRow(
                    title: "默认解码格式",
                    options: StreamCodec.allCases.map { ($0.label, $0.rawValue) },
                    selection: settingsBinding(\.defaultCodec)
                )
            }

            SectionHeader(title: "播放行为")
            SettingsGroup {
                PlainPickerRow(
                    title: "默认倍速",
                    options: [("0.5x", 0.5), ("0.75x", 0.75), ("1.0x", 1.0), ("1.25x", 1.25), ("1.5x", 1.5), ("2.0x", 2.0)],
                    selection: settingsBinding(\.defaultSpeed)
                )
                RowDivider()
                PlainPickerRow(
                    title: "长按倍速",
                    options: [("2.0x", 2.0), ("3.0x", 3.0)],
                    selection: settingsBinding(\.longPressSpeed)
                )
                RowDivider()
                PlainToggleRow(title: "返回时继续播放", subtitle: "从上次退出位置接着看", isOn: settingsBinding(\.resumeOnReturn))
                RowDivider()
                PlainToggleRow(title: "记住播放进度", isOn: settingsBinding(\.rememberPosition))
                RowDivider()
                PlainToggleRow(title: "滚动时收起播放器", isOn: settingsBinding(\.collapsePlayerOnScroll))
                RowDivider()
                PlainToggleRow(title: "已下载视频自动保存进度", isOn: settingsBinding(\.autoSaveDownloadedProgress))
            }

            SectionHeader(title: "手势")
            SettingsGroup {
                PlainToggleRow(title: "右侧上下滑动调节音量", isOn: settingsBinding(\.swipeVolume))
                RowDivider()
                PlainToggleRow(title: "左侧上下滑动调节亮度", isOn: settingsBinding(\.swipeBrightness))
                RowDivider()
                PlainToggleRow(title: "双指缩放切换画面比例", isOn: settingsBinding(\.fullScreenGesture))
            }
        }
    }
}

// MARK: - 弹幕设置

struct DanmakuSettingsView: View {
    private let colors: [(String, String)] = [
        ("白色", "#FFFFFF"), ("红色", "#FE0302"), ("黄色", "#FFD302"),
        ("绿色", "#00CD00"), ("蓝色", "#4266BE"), ("粉色", "#CC0273"),
    ]

    var body: some View {
        SettingsPageScaffold(title: "弹幕设置") {
            preview

            SectionHeader(title: "开关")
            SettingsGroup {
                PlainToggleRow(title: "弹幕开关", subtitle: "是否展示弹幕", isOn: settingsBinding(\.danmakuEnabled))
                RowDivider()
                PlainToggleRow(title: "启用点击弹幕", subtitle: "点击弹幕悬停，支持点赞、复制、举报", isOn: settingsBinding(\.danmakuTapEnabled))
            }

            SectionHeader(title: "样式")
            SettingsGroup {
                PlainSliderRow(title: "弹幕字号", value: settingsBinding(\.danmakuFontSize), range: 10...28, step: 1) { "\(Int($0)) pt" }
                RowDivider()
                PlainSliderRow(title: "弹幕不透明度", value: settingsBinding(\.danmakuOpacity), range: 0.2...1.0, step: 0.05) { "\(Int($0 * 100))%" }
                RowDivider()
                PlainSliderRow(title: "弹幕速度", value: settingsBinding(\.danmakuSpeed), range: 0.5...2.0, step: 0.1) { String(format: "%.1fx", $0) }
                RowDivider()
                PlainSliderRow(title: "弹幕行高", value: settingsBinding(\.danmakuLineHeight), range: 1.2...2.2, step: 0.1) { String(format: "%.1f", $0) }
                RowDivider()
                PlainPickerRow(
                    title: "弹幕显示区域",
                    options: DanmakuArea.allCases.map { ($0.label, $0) },
                    selection: settingsBinding(\.danmakuArea)
                )
            }

            SectionHeader(title: "弹幕颜色")
            SettingsGroup {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 10)], spacing: 10) {
                    ForEach(colors, id: \.1) { item in
                        Button {
                            SettingsStore.shared.danmakuColorHex = item.1
                        } label: {
                            VStack(spacing: 5) {
                                ZStack {
                                    Circle().fill(colorFromHex(item.1)).frame(width: 28, height: 28)
                                        .overlay(Circle().stroke(Color.primary.opacity(0.15), lineWidth: 1))
                                    if SettingsStore.shared.danmakuColorHex == item.1 {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(item.1 == "#FFFFFF" || item.1 == "#FFD302" ? .black : .white)
                                    }
                                }
                                Text(item.0).font(.caption2).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(12)
            }

            SectionHeader(title: "高级")
            SettingsGroup {
                PlainToggleRow(title: "显示会员彩色弹幕", isOn: settingsBinding(\.danmakuShowVip))
                RowDivider()
                PlainToggleRow(title: "合并相似弹幕", subtitle: "合并一段时间内获取到的相同弹幕", isOn: settingsBinding(\.danmakuMerge))
                RowDivider()
                PlainToggleRow(title: "弹幕加粗", isOn: settingsBinding(\.danmakuBold))
            }
        }
    }

    private var preview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.86))
            GeometryReader { geo in
                let size = SettingsStore.shared.danmakuFontSize
                Text("前方高能预警  ·  666  ·  这也太强了")
                    .font(.system(size: size, weight: SettingsStore.shared.danmakuBold ? .bold : .regular))
                    .foregroundStyle(colorFromHex(SettingsStore.shared.danmakuColorHex).opacity(SettingsStore.shared.danmakuOpacity))
                    .shadow(color: .black.opacity(0.6), radius: 2, y: 1)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
        .frame(height: 110)
    }
}

// MARK: - 评论设置

struct ReplySettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "评论设置") {
            SectionHeader(title: "评论排序")
            SettingsGroup {
                PlainPickerRow(
                    title: "默认排序",
                    options: [("按热度", "hot"), ("按时间", "new")],
                    selection: settingsBinding(\.replyDefaultSort)
                )
            }

            SectionHeader(title: "展示")
            SettingsGroup {
                PlainStepperRow(title: "长评论折叠行数", subtitle: "超过该行数自动折叠", value: settingsBinding(\.replyFoldLines), range: 3...20)
                RowDivider()
                PlainToggleRow(title: "显示评论地区", isOn: settingsBinding(\.replyShowLocation))
                RowDivider()
                PlainToggleRow(title: "显示 IP 属地", isOn: settingsBinding(\.replyShowIP))
                RowDivider()
                PlainToggleRow(title: "显示评论图片", isOn: settingsBinding(\.replyShowImages))
                RowDivider()
                PlainToggleRow(title: "显示表情", isOn: settingsBinding(\.replyShowEmote))
            }
            SettingsFooterText(text: "修改后重新进入评论区即可生效。")
        }
    }
}

// MARK: - 动态设置

struct DynamicSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "动态设置") {
            SectionHeader(title: "刷新")
            SettingsGroup {
                PlainStepperRow(title: "检查未读动态周期", subtitle: "单位：分钟", value: settingsBinding(\.dynamicCheckInterval), range: 1...60)
                RowDivider()
                PlainPickerRow(
                    title: "动态展示",
                    options: [("综合", "all"), ("仅视频", "video"), ("仅图文", "image")],
                    selection: settingsBinding(\.dynFilterTag)
                )
            }

            SectionHeader(title: "内容过滤")
            SettingsGroup {
                PlainToggleRow(title: "显示动态警告/争议信息", isOn: settingsBinding(\.showDynDispute))
                RowDivider()
                PlainToggleRow(title: "屏蔽带货动态", isOn: settingsBinding(\.antiGoodsDyn))
                RowDivider()
                HStack {
                    Text("动态关键词过滤").font(.body)
                    Spacer()
                    TextField("以逗号分隔", text: settingsBinding(\.dynKeywordFilter))
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(maxWidth: 160)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            SectionHeader(title: "互动与操作")
            SettingsGroup {
                PlainToggleRow(title: "显示动态互动内容", subtitle: "点赞、热评等", isOn: settingsBinding(\.showDynInteraction))
                RowDivider()
                PlainToggleRow(title: "详情页展示底部操作栏", isOn: settingsBinding(\.showDynActionBar))
            }
        }
    }
}

// MARK: - 搜索设置

struct SearchSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "搜索设置") {
            SectionHeader(title: "搜索")
            SettingsGroup {
                PlainToggleRow(title: "搜索建议", isOn: settingsBinding(\.searchSuggestion))
                RowDivider()
                PlainToggleRow(title: "大家都在搜", isOn: settingsBinding(\.enableHotKey))
                RowDivider()
                PlainToggleRow(title: "搜索发现", isOn: settingsBinding(\.enableSearchRcmd))
                RowDivider()
                PlainToggleRow(title: "搜索默认词", subtitle: "在首页搜索框展示提示词", isOn: settingsBinding(\.enableSearchWord))
                RowDivider()
                PlainToggleRow(title: "记录搜索历史", isOn: settingsBinding(\.rememberSearchHistory))
                RowDivider()
                Button(role: .destructive) {
                    SettingsStore.shared.clearSearchHistory()
                } label: {
                    HStack {
                        Text("清空搜索历史").font(.body)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            SectionHeader(title: "体验")
            SettingsGroup {
                PlainToggleRow(title: "使用外部浏览器打开链接", isOn: settingsBinding(\.openInBrowser))
                RowDivider()
                PlainToggleRow(title: "震动反馈", subtitle: "按钮与切换时提供轻震动", isOn: settingsBinding(\.vibrationFeedback))
            }
        }
    }
}

// MARK: - 空降助手

struct SponsorBlockView: View {
    var body: some View {
        SettingsPageScaffold(title: "空降助手") {
            SectionHeader(title: "开关")
            SettingsGroup {
                PlainToggleRow(title: "启用空降助手", subtitle: "自动跳过指定片段", isOn: settingsBinding(\.enableSponsorBlock))
            }

            SectionHeader(title: "跳过的片段类型")
            SettingsGroup {
                ForEach(SkipSegment.allCases) { segment in
                    let isOn = SettingsStore.shared.skipSegments.contains(segment.rawValue)
                    PlainToggleRow(
                        title: segment.rawValue,
                        isOn: Binding(
                            get: { SettingsStore.shared.skipSegments.contains(segment.rawValue) },
                            set: { enabled in
                                if enabled {
                                    SettingsStore.shared.skipSegments.insert(segment.rawValue)
                                } else {
                                    SettingsStore.shared.skipSegments.remove(segment.rawValue)
                                }
                            }
                        )
                    )
                    .opacity(isOn ? 1 : 0.75)
                    if segment != SkipSegment.allCases.last { RowDivider() }
                }
            }

            SectionHeader(title: "服务器")
            SettingsGroup {
                HStack {
                    Text("自定义空降服务器").font(.body)
                    Spacer()
                    TextField("留空使用内置", text: settingsBinding(\.skipServer))
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .frame(maxWidth: 180)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            SettingsFooterText(text: "默认仅跳过「恰饭广告」片段。")
        }
    }
}

// MARK: - 画质与视频源

struct VideoSourceSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "画质与视频源") {
            SectionHeader(title: "视频线路")
            SettingsGroup {
                HStack {
                    Text("视频 CDN").font(.body)
                    Spacer()
                    TextField("留空自动选择", text: settingsBinding(\.customCDN))
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .frame(maxWidth: 190)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            SettingsFooterText(text: "自定义 CDN 会在解析到多个视频节点时优先尝试该域名。")

            SectionHeader(title: "画质")
            SettingsGroup {
                PlainPickerRow(
                    title: "默认画质",
                    options: [
                        ("8K 超清", 127), ("4K 超清", 120), ("1080P60", 116),
                        ("1080P+", 112), ("1080P", 80), ("720P", 64),
                        ("480P", 32), ("360P", 16),
                    ],
                    selection: settingsBinding(\.defaultQuality)
                )
                RowDivider()
                PlainPickerRow(
                    title: "默认音质",
                    options: [("最高", "highest"), ("192K", "192"), ("132K", "132"), ("64K", "64")],
                    selection: settingsBinding(\.defaultAudioQuality)
                )
                RowDivider()
                PlainPickerRow(
                    title: "默认解码格式",
                    options: StreamCodec.allCases.map { ($0.label, $0.rawValue) },
                    selection: settingsBinding(\.defaultCodec)
                )
            }
            SettingsFooterText(text: "播放时可在播放器右上角临时切换清晰度；未登录时高画质可能受限，可在播放器开启「免登录 1080P」尝试。")
        }
    }
}

// MARK: - 下载设置

struct DownloadSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "下载设置") {
            SectionHeader(title: "默认下载")
            SettingsGroup {
                PlainPickerRow(
                    title: "默认下载画质",
                    options: [("720P", "720P"), ("480P", "480P"), ("360P", "360P")],
                    selection: settingsBinding(\.downloadQuality)
                )
                RowDivider()
                PlainPickerRow(
                    title: "默认下载音质",
                    options: [("最高", "highest"), ("192K", "192"), ("132K", "132"), ("64K", "64")],
                    selection: settingsBinding(\.downloadAudioQuality)
                )
                RowDivider()
                HStack {
                    Text("保存位置").font(.body)
                    Spacer()
                    Text(SettingsStore.shared.downloadPathLabel)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                RowDivider()
                PlainToggleRow(title: "自动保存下载进度", subtitle: "离线播放时记住上次位置", isOn: settingsBinding(\.autoSaveDownloadedProgress))
            }

            SettingsLinkRow(
                title: "打开下载管理",
                subtitle: "查看任务进度与已完成视频",
                symbol: "tray.and.arrow.down.fill",
                tint: .blue
            ) { DownloadsView() }
            SettingsFooterText(text: "下载的视频保存在「App 文稿 / Downloads」，完成后可在下载管理中离线播放，也会优先于网络流使用本地文件。")
        }
    }
}

// MARK: - 账号与隐私

struct PrivacySettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "账号与隐私") {
            SectionHeader(title: "播放与历史")
            SettingsGroup {
                PlainToggleRow(title: "隐身模式", subtitle: "不记录观看历史，也不同步 B 站历史", isOn: settingsBinding(\.incognito))
                RowDivider()
                PlainToggleRow(title: "记录搜索历史", isOn: settingsBinding(\.rememberSearchHistory))
                RowDivider()
                PlainToggleRow(title: "消息页禁用「收到的赞」", isOn: settingsBinding(\.hideLikeMessage))
            }

            SectionHeader(title: "账号")
            if AccountStore.shared.isSignedIn {
                SettingsGroup {
                    HStack(spacing: 12) {
                        AsyncAvatar(url: AccountStore.shared.profile.avatar, size: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(AccountStore.shared.profile.name).font(.headline)
                            Text("UID \(AccountStore.shared.profile.mid)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(14)
                    RowDivider()
                    Button(role: .destructive) {
                        AccountStore.shared.signOut()
                    } label: {
                        HStack {
                            Text("退出登录").font(.body)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                SettingsFooterText(text: "当前未登录。请在「设置」顶部账号卡片或「我的」页面扫码登录。")
            }
            SettingsFooterText(text: "登录凭证只保存在系统钥匙串（Keychain）中，所有请求直接发给 B 站官方接口。")
        }
    }
}

// MARK: - 网络与缓存

struct NetworkSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "网络与缓存") {
            SectionHeader(title: "网络")
            SettingsGroup {
                PlainToggleRow(title: "启用 HTTP/2", subtitle: "需要重启 App 生效", isOn: settingsBinding(\.http2Enabled))
                RowDivider()
                PlainStepperRow(title: "连接重试次数", subtitle: "为 0 时禁用", value: settingsBinding(\.retryCount), range: 0...10)
                RowDivider()
                PlainStepperRow(title: "连接重试间隔", subtitle: "单位：秒，实际间隔 = 间隔 × 重试次数", value: settingsBinding(\.retryInterval), range: 0...10)
                RowDivider()
                HStack {
                    Text("代理").font(.body)
                    Spacer()
                    TextField("host:port", text: settingsBinding(\.proxyHost))
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(maxWidth: 170)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            SectionHeader(title: "缓存")
            SettingsGroup {
                PlainStepperRow(title: "最大缓存大小", subtitle: "单位：MB", value: settingsBinding(\.maxCacheSizeMB), range: 128...4096)
            }
            SettingsFooterText(text: "缓存大小与代理设置会持久化保存；当前版本使用系统 URLSession 默认网络策略。")
        }
    }
}

// MARK: - 高级设置

struct AdvancedSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "高级设置") {
            SectionHeader(title: "图片与内容")
            SettingsGroup {
                PlainToggleRow(title: "静默下载图片", subtitle: "不显示下载 Loading 弹窗", isOn: settingsBinding(\.silentDownImg))
                RowDivider()
                PlainToggleRow(title: "长按显示图片菜单", isOn: settingsBinding(\.enableImgMenu))
                RowDivider()
                PlainToggleRow(title: "预览 Live Photo", subtitle: "以视频形式预览 Live Photo", isOn: settingsBinding(\.enableLivePhoto))
                RowDivider()
                PlainToggleRow(title: "快速收藏", subtitle: "点按收藏至默认收藏夹", isOn: settingsBinding(\.enableQuickFav))
                RowDivider()
                PlainToggleRow(title: "启用 AI 总结", subtitle: "视频详情页展示 AI 总结入口", isOn: settingsBinding(\.enableAI))
            }

            SectionHeader(title: "更新")
            SettingsGroup {
                PlainToggleRow(title: "检查更新", subtitle: "每次启动检查新版本", isOn: settingsBinding(\.autoUpdate))
            }
            SettingsFooterText(text: "高级设置项已全部持久化；涉及在线服务的能力会在对应页面使用。")
        }
    }
}

// MARK: - 存储与清理

struct StorageSettingsView: View {
    @State private var downloadsBytes: Int64 = 0
    @State private var cacheBytes: Int64 = 0
    @State private var downloadsCount: Int = 0

    var body: some View {
        SettingsPageScaffold(title: "存储与清理") {
            SectionHeader(title: "占用")
            SettingsGroup {
                infoRow("下载视频", value: formatBytes(downloadsBytes), symbol: "film")
                RowDivider()
                infoRow("图片与网络缓存", value: formatBytes(cacheBytes), symbol: "photo.on.rectangle")
                RowDivider()
                infoRow("已下载任务", value: "\(downloadsCount) 个", symbol: "arrow.down.circle")
                RowDivider()
                infoRow("搜索历史", value: "\(SettingsStore.shared.searchHistory.count) 条", symbol: "clock.arrow.circlepath")
            }

            SectionHeader(title: "清理")
            SettingsGroup {
                Button {
                    RemoteImageLoader.shared.clearCache()
                    recalc()
                } label: {
                    cleanRow("清理图片与网络缓存", symbol: "trash")
                }
                .buttonStyle(.plain)
                RowDivider()
                Button {
                    DownloadManager.shared.clearFinished()
                    recalc()
                } label: {
                    cleanRow("清理已完成下载", symbol: "trash.circle")
                }
                .buttonStyle(.plain)
                RowDivider()
                Button {
                    SettingsStore.shared.clearSearchHistory()
                } label: {
                    cleanRow("清空搜索历史", symbol: "magnifyingglass.circle")
                }
                .buttonStyle(.plain)
            }
            SettingsFooterText(text: "清理缓存不会影响账号登录状态与设置。")
        }
        .task { recalc() }
    }

    private func infoRow(_ title: String, value: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(SettingsStore.shared.accent.color)
                .frame(width: 24)
            Text(title).font(.body)
            Spacer()
            Text(value).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private func cleanRow(_ title: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.red)
                .frame(width: 24)
            Text(title).font(.body).foregroundStyle(.primary)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    @MainActor
    private func recalc() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        let downloadDir = documents?.appendingPathComponent("Downloads", isDirectory: true)
        var bytes: Int64 = 0
        var count = 0
        if let downloadDir,
           let files = try? FileManager.default.contentsOfDirectory(at: downloadDir, includingPropertiesForKeys: [.fileSizeKey]) {
            for file in files {
                let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                bytes += Int64(size)
                count += 1
            }
        }
        downloadsBytes = bytes
        downloadsCount = count
        cacheBytes = Int64(URLCache.shared.currentDiskUsage + URLCache.shared.currentMemoryUsage)
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

// MARK: - 关于

struct AboutView: View {
    var body: some View {
        SettingsPageScaffold(title: "关于 BiliPlus") {
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [SettingsStore.shared.accent.color, SettingsStore.shared.accent.color.opacity(0.65)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 84, height: 84)
                    Image(systemName: "play.fill")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.white)
                }
                .shadow(color: SettingsStore.shared.accent.color.opacity(0.3), radius: 12, y: 6)
                Text("BiliPlus")
                    .font(.title2.bold())
                Text("版本 1.2 (Build 6)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("纯原生 SwiftUI 编写的第三方哔哩哔哩客户端")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)

            SectionHeader(title: "项目说明")
            SettingsGroup {
                VStack(alignment: .leading, spacing: 8) {
                    Text("BiliPlus 是学习用途的独立实现，界面与功能设计参考 PiliPlus（GPL-3.0）与 Apple Human Interface Guidelines。")
                    Text("• 所有请求直接发送到 B 站公开接口，没有自有服务器\n• 登录凭证只保存在系统钥匙串\n• 不包含广告、跟踪器或内购")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            SectionHeader(title: "致谢")
            SettingsGroup {
                VStack(alignment: .leading, spacing: 8) {
                    Text("PiliPlus / PiliPala 社区")
                    Text("Apple SwiftUI · Liquid Glass · AVFoundation")
                    Text("bilibili-API-collect 接口文档")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            SettingsGroup {
                Link(destination: URL(string: "https://github.com/byteat/BiliPlus")!) {
                    HStack {
                        Text("GitHub 项目地址").font(.body).foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                }
            }
            SettingsFooterText(text: "本应用与哔哩哔哩官方无关，仅供学习与个人使用。")
        }
    }
}
