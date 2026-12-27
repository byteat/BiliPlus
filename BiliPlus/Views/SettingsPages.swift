import SwiftUI
import UIKit
import PhotosUI

// MARK: - 首页与推荐

struct HomeSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: L10n.t("首页与推荐", "Home & Feed")) {
            SettingsGroup {
                PlainPickerRow(
                    title: L10n.t("默认标签", "Default Tab"),
                    options: HomeFeed.allCases.map { ($0.rawValue, $0.rawValue) },
                    selection: settingsBinding(\.homeDefaultTab)
                )
                RowDivider()
                PlainPickerRow(
                    title: L10n.t("推荐来源", "Recommend Source"),
                    subtitle: "App 推荐走 app.bilibili.com 推荐流，Web 推荐走网页端推荐接口",
                    options: [("App 推荐", "app"), ("Web 推荐", "web")],
                    selection: settingsBinding(\.recommendSource)
                )
                RowDivider()
                PlainToggleRow(title: L10n.t("首页显示直播", "Show Live on Home"), isOn: settingsBinding(\.showLiveOnHome))
                RowDivider()
                PlainToggleRow(title: L10n.t("启动时自动刷新", "Refresh on Launch"), isOn: settingsBinding(\.refreshOnLaunch))
            }

            SectionHeader(title: L10n.t("推荐过滤", "Recommendation Filters"))
            SettingsGroup {
                HStack {
                    Text("标题关键词屏蔽").font(.body)
                    Spacer()
                    TextField("逗号分隔", text: settingsBinding(\.recommendTitleKeywords))
                        .multilineTextAlignment(.center)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassField(.capsule)
                        .frame(maxWidth: 160)
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                RowDivider()
                PlainStepperRow(title: "最短时长（秒，0 关闭）", value: settingsBinding(\.recommendMinDurationSec), range: 0...3600)
                RowDivider()
                PlainStepperRow(title: "最长时长（秒，0 关闭）", value: settingsBinding(\.recommendMaxDurationSec), range: 0...7200)
                RowDivider()
                PlainStepperRow(title: "最低播放量（0 关闭）", value: settingsBinding(\.recommendMinViews), range: 0...1000000)
                RowDivider()
                HStack {
                    Text("分区关键词屏蔽").font(.body)
                    Spacer()
                    TextField("逗号分隔，如 王者荣耀,原神", text: settingsBinding(\.recommendPartitionKeywords))
                        .multilineTextAlignment(.center)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassField(.capsule)
                        .frame(maxWidth: 180)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("recommend-partition-keywords")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                RowDivider()
                PlainToggleRow(title: "已关注 UP 豁免过滤", subtitle: "已关注 UP 主的视频不受以上标题/分区/时长/播放量过滤（需登录）", isOn: settingsBinding(\.recommendExemptFollowed))
                RowDivider()
                PlainToggleRow(title: "保留首页推荐刷新", subtitle: "下拉刷新时保留上次内容，新内容在前并显示「上次看到这里」", isOn: settingsBinding(\.recommendKeepRefresh))
            }
            SettingsFooterText(text: "过滤只作用于首页推荐；分区关键词按接口返回的分区名（tname）匹配。已关注 UP 豁免开启后，加载推荐时会拉取关注列表（最多 4 页 200 个），未登录时不生效。")

            SectionHeader(title: L10n.t("首页标签页", "Home Tabs"))
            HomeFeedEditor()

            SectionHeader(title: L10n.t("视频卡片展示", "Video Card Display"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("显示 UP 主名称", "Show Uploader"), isOn: settingsBinding(\.showUploaderName))
                RowDivider()
                PlainToggleRow(title: L10n.t("显示播放数据", "Show Stats"), subtitle: L10n.t("播放量、弹幕、发布时间", "Views, danmaku & date"), isOn: settingsBinding(\.showVideoStat))
                RowDivider()
                PlainToggleRow(title: L10n.t("显示播放量", "Show Views"), isOn: settingsBinding(\.showViewCount))
                RowDivider()
                PlainToggleRow(title: L10n.t("显示弹幕数", "Show Danmaku Count"), isOn: settingsBinding(\.showDanmakuCount))
            }
            SettingsFooterText(text: "这些开关会即时应用到首页、搜索、排行、分区中的视频卡片。")
        }
    }
}

struct VideoCardSettingsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SettingsPageScaffold(title: L10n.t("视频卡片", "Video Cards")) {
            SectionHeader(title: L10n.t("布局", "Layout"))
            SettingsGroup {
                ForEach(VideoCardStyle.allCases) { style in
                    PlainChoiceRow(
                        title: style.label,
                        subtitle: subtitle(for: style),
                        selected: SettingsStore.shared.cardStyle == style
                    ) {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) {
                            SettingsStore.shared.cardStyle = style
                        }
                    }
                    if style != VideoCardStyle.allCases.last { RowDivider() }
                }
            }

            SectionHeader(title: L10n.t("预览", "Preview"))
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedWallpaper: PhotosPickerItem?

    var body: some View {
        SettingsPageScaffold(title: L10n.t("主题与外观", "Theme & Appearance")) {
            preview

            SectionHeader(title: L10n.t("外观模式", "Appearance"))
            SettingsGroup {
                ForEach(AppearanceMode.allCases) { mode in
                    PlainChoiceRow(title: mode.label, selected: SettingsStore.shared.appearance == mode) {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { SettingsStore.shared.appearance = mode }
                    }
                    if mode != AppearanceMode.allCases.last { RowDivider() }
                }
            }

            SettingsGroup {
                PlainToggleRow(title: L10n.t("纯黑主题", "Pure Black Theme"), subtitle: L10n.t("深色模式下使用纯黑背景", "Pure Black Theme"), isOn: settingsBinding(\.pureBlackTheme))
            }

            SectionHeader(title: L10n.t("主题色", "Accent Color"))
            SettingsGroup {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 12)], spacing: 12) {
                    ForEach(AccentTheme.allCases) { theme in
                        Button {
                            withAnimation(reduceMotion ? nil : MotionToken.ui) { SettingsStore.shared.accent = theme }
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle().fill(theme.swatchColor).frame(width: 32, height: 32)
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

            SectionHeader(title: L10n.t("液态玻璃样式", "Glass Style"))
            SettingsGroup {
                ForEach(GlassStyle.allCases) { style in
                    PlainChoiceRow(title: style.label, subtitle: glassSubtitle(style), selected: SettingsStore.shared.glassStyle == style) {
                        SettingsStore.shared.glassStyle = style
                    }
                    if style != GlassStyle.allCases.last { RowDivider() }
                }
            }
            SettingsFooterText(text: "液态玻璃用于底部标签栏、播放器控件、弹窗与浮动按钮；内容卡片保持系统分组背景以保证可读性。")

            SectionHeader(title: "自定义壁纸")
            SettingsGroup {
                PhotosPicker(selection: $selectedWallpaper, matching: .images, photoLibrary: .shared()) {
                    HStack(spacing: 12) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(SettingsStore.shared.accent.color)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(SettingsStore.shared.customWallpaperPath.isEmpty ? "选择自定义壁纸" : "更换自定义壁纸")
                                .font(.body)
                                .foregroundStyle(.primary)
                            Text(SettingsStore.shared.customWallpaperPath.isEmpty ? "从相册选择一张图片作为全局背景" : "当前已使用自定义壁纸")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("custom-wallpaper-picker")
                if !SettingsStore.shared.customWallpaperPath.isEmpty {
                    RowDivider()
                    Button(role: .destructive) {
                        withAnimation(MotionToken.ui) { SettingsStore.shared.removeCustomWallpaper() }
                    } label: {
                        HStack {
                            Text("移除自定义壁纸").font(.body)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("custom-wallpaper-remove")
                }
                RowDivider()
                PlainSliderRow(
                    title: "背景模糊强度",
                    value: settingsBinding(\.wallpaperBlur),
                    range: 0...1,
                    step: 0.05,
                    identifier: "wallpaper-blur-setting"
                ) { "\(Int($0 * 100))%" }
            }
            SettingsFooterText(text: "默认背景为纯白与系统浅灰 #EFEFF4；选择自定义壁纸后按强度实时模糊（0% 为原图，100% 为 32pt 高斯模糊），并叠加中性蒙层保证前景文字可读。")

            SectionHeader(title: "详情页玻璃")
            SettingsGroup {
                PlainSliderRow(
                    title: "卡片玻璃透明度",
                    value: settingsBinding(\.detailCardGlassOpacity),
                    range: 0...1,
                    step: 0.05,
                    identifier: "detail-glass-opacity-setting"
                ) { "\(Int($0 * 100))%" }
            }
            SettingsFooterText(text: "仅作用于视频详情页的玻璃卡片：数值越高，封面背景透出越多。")

        }
        .onChange(of: selectedWallpaper) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await MainActor.run {
                        withAnimation(MotionToken.ui) { SettingsStore.shared.saveCustomWallpaper(image) }
                    }
                }
                selectedWallpaper = nil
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
            SettingsFooterText(text: "默认开启首页、动态、我的；分区与搜索可按需开启。开启的标签越少，悬浮底栏越窄；至少保留一个标签。")

            SectionHeader(title: L10n.t("启动与空间", "Launch & Space"))
            SettingsGroup {
                PlainPickerRow(
                    title: "启动时默认标签",
                    options: [("首页", "home"), ("动态", "follow"), ("收藏", "favorites"), ("我的", "mine"), ("分区", "category"), ("搜索", "search")],
                    selection: settingsBinding(\.defaultLaunchTab)
                )
                RowDivider()
                PlainPickerRow(
                    title: "UP 空间默认标签",
                    options: [("投稿", "uploads"), ("动态", "dynamics"), ("收藏", "favorites")],
                    selection: settingsBinding(\.userProfileDefaultTab)
                )
            }

            SectionHeader(title: L10n.t("导航与布局", "Navigation & Layout"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("液态玻璃导航栏", "Glass Navigation Bar"), subtitle: "关闭后所有玻璃控件回退为不透明底色", isOn: settingsBinding(\.glassNavBar))
            }
        }
    }
}

struct LanguageSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: L10n.t("语言与地区", "Language & Region")) {
            SectionHeader(title: L10n.t("界面语言", "App Language"))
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
        SettingsPageScaffold(title: L10n.t("播放设置", "Playback")) {
            SectionHeader(title: L10n.t("播放器", "Player"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("进入页面自动播放", "Autoplay on Enter"), isOn: settingsBinding(\.autoPlayOnEnter))
                RowDivider()
                PlainToggleRow(title: L10n.t("自动连播下一个", "Autoplay Next"), isOn: settingsBinding(\.autoPlayNext))
                RowDivider()
                PlainToggleRow(title: "显示高能进度条", subtitle: "在进度条上标记视频看点，可打开看点列表跳转", isOn: settingsBinding(\.showViewPoints))
                RowDivider()
                PlainToggleRow(title: L10n.t("滑动跳转预览视频缩略图", "Seek Preview Thumbnails"), subtitle: "点击或拖动进度条时显示对应时间点的画面预览（需视频提供预览数据）", isOn: settingsBinding(\.showSeekPreview))
            }

            SectionHeader(title: "播放器手势")
            SettingsGroup {
                PlainToggleRow(title: "双击快进/快退", subtitle: "双击画面右半快进 15 秒、左半快退 15 秒", isOn: settingsBinding(\.doubleTapSeekEnabled))
                RowDivider()
                PlainToggleRow(title: "左右滑动跳转进度", subtitle: "右滑快进、左滑快退；幅度随视频时长变化，触摸点离进度条越远步进越精细", isOn: settingsBinding(\.swipeVolumeEnabled))
                RowDivider()
                PlainToggleRow(title: "竖向滑动调亮度/音量", subtitle: "左半屏上下滑调亮度、右半屏上下滑调音量（上滑增大）", isOn: settingsBinding(\.swipeBrightnessEnabled))
            }

            SectionHeader(title: L10n.t("画质与解码", "Quality & Codec"))
            SettingsGroup {
                PlainPickerRow(
                    title: L10n.t("默认画质", "Default Quality"),
                    options: [
                        ("8K 超清", 127), ("4K 超清", 120), ("1080P60", 116),
                        ("1080P+", 112), ("1080P", 80), ("720P", 64),
                        ("480P", 32), ("360P", 16),
                    ],
                    selection: settingsBinding(\.defaultQuality)
                )
                RowDivider()
                PlainPickerRow(
                    title: L10n.t("默认音质", "Default Audio"),
                    options: [("最高", "highest"), ("192K", "192"), ("132K", "132"), ("64K", "64")],
                    selection: settingsBinding(\.defaultAudioQuality)
                )
                RowDivider()
                PlainPickerRow(
                    title: L10n.t("默认解码格式", "Default Codec"),
                    options: StreamCodec.allCases.map { ($0.label, $0.rawValue) },
                    selection: settingsBinding(\.defaultCodec)
                )
            }

            SectionHeader(title: L10n.t("播放行为", "Playback Behavior"))
            SettingsGroup {
                PlainPickerRow(
                    title: L10n.t("默认倍速", "Default Speed"),
                    options: [("0.5x", 0.5), ("0.75x", 0.75), ("1.0x", 1.0), ("1.25x", 1.25), ("1.5x", 1.5), ("2.0x", 2.0)],
                    selection: settingsBinding(\.defaultSpeed)
                )
                RowDivider()
                PlainPickerRow(
                    title: L10n.t("长按倍速", "Long Press Speed"),
                    options: [("2.5x", 2.5), ("3.0x", 3.0)],
                    selection: settingsBinding(\.longPressSpeed)
                )
                RowDivider()
                PlainToggleRow(title: "记住播放进度", subtitle: L10n.t("离开后从上次位置继续播放", "Resume from last position"), isOn: settingsBinding(\.rememberPosition))
                RowDivider()
                PlainToggleRow(title: L10n.t("已下载视频自动保存进度", "Save Downloaded Progress"), isOn: settingsBinding(\.autoSaveDownloadedProgress))
            }

            SectionHeader(title: L10n.t("播放器外观", "Player Appearance"))
            SettingsGroup {
                PlainToggleRow(
                    title: L10n.t("深色播放器", "Dark Player"),
                    subtitle: L10n.t("播放页使用深色背景", "Use dark background on player page"),
                    isOn: settingsBinding(\.darkPlayer)
                )
            }

            SectionHeader(title: L10n.t("字幕", "Subtitles"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("显示字幕", "Show Subtitles"), subtitle: L10n.t("有字幕轨道时在画面底部显示", "Show subtitles at bottom"), isOn: settingsBinding(\.subtitleEnabled))
                RowDivider()
                PlainSliderRow(title: L10n.t("字幕字号", "Subtitle Size"), value: settingsBinding(\.subtitleSize), range: 12...28, step: 1) { "\(Int($0)) pt" }
            }
        }
    }
}

// MARK: - 弹幕设置

struct DanmakuSettingsView: View {
    @State private var showSyncRules = false
    private let colors: [(String, String)] = [
        ("白色", "#FFFFFF"), ("红色", "#FE0302"), ("黄色", "#FFD302"),
        ("绿色", "#00CD00"), ("蓝色", "#4266BE"), ("粉色", "#CC0273"),
    ]

    var body: some View {
        SettingsPageScaffold(title: L10n.t("弹幕设置", "Danmaku")) {
            preview

            SectionHeader(title: L10n.t("开关", "Toggles"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("弹幕开关", "Danmaku Enabled"), subtitle: L10n.t("是否展示弹幕", "Show Danmaku"), isOn: settingsBinding(\.danmakuEnabled))
                RowDivider()
                PlainToggleRow(title: L10n.t("启用点击弹幕", "Enable Tapable Danmaku"), subtitle: L10n.t("点击弹幕可复制或关闭", "Tap a danmaku to copy or close"), isOn: settingsBinding(\.danmakuTapEnabled))
            }

            SectionHeader(title: "样式")
            SettingsGroup {
                PlainSliderRow(title: L10n.t("弹幕字号", "Danmaku Font Size"), value: settingsBinding(\.danmakuFontSize), range: 10...28, step: 1) { "\(Int($0)) pt" }
                RowDivider()
                PlainSliderRow(title: L10n.t("弹幕不透明度", "Danmaku Opacity"), value: settingsBinding(\.danmakuOpacity), range: 0.2...1.0, step: 0.05) { "\(Int($0 * 100))%" }
                RowDivider()
                PlainSliderRow(title: L10n.t("弹幕速度", "Danmaku Speed"), value: settingsBinding(\.danmakuSpeed), range: 0.5...2.0, step: 0.1) { String(format: "%.1fx", $0) }
                RowDivider()
                PlainSliderRow(title: L10n.t("弹幕行高", "Danmaku Line Height"), value: settingsBinding(\.danmakuLineHeight), range: 1.2...2.2, step: 0.1) { String(format: "%.1f", $0) }
                RowDivider()
                PlainPickerRow(
                    title: L10n.t("弹幕显示区域", "Danmaku Area"),
                    options: DanmakuArea.allCases.map { ($0.label, $0) },
                    selection: settingsBinding(\.danmakuArea)
                )
            }

            SectionHeader(title: L10n.t("弹幕颜色", "Danmaku Color"))
            SettingsGroup {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 10)], spacing: 10) {
                    ForEach(colors, id: \.1) { item in
                        Button {
                            SettingsStore.shared.danmakuColorHex = item.1
                        } label: {
                            VStack(spacing: 5) {
                                ZStack {
                                    Circle().fill(colorFromHex(item.1)).frame(width: 28, height: 28)
                                        .overlay(Circle().stroke(Color(uiColor: .separator), lineWidth: 1))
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
                PlainToggleRow(title: L10n.t("合并相似弹幕", "Merge Similar Danmaku"), subtitle: L10n.t("合并一段时间内获取到的相同弹幕", "Merge Duplicate Danmaku"), isOn: settingsBinding(\.danmakuMerge))
                RowDivider()
                PlainToggleRow(title: L10n.t("弹幕加粗", "Bold Danmaku"), isOn: settingsBinding(\.danmakuBold))
            }

            SectionHeader(title: "弹幕屏蔽")
            SettingsGroup {
                HStack {
                    Text("关键词屏蔽").font(.body)
                    Spacer()
                    TextField("逗号分隔", text: settingsBinding(\.danmakuBlockKeywords))
                        .multilineTextAlignment(.center)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassField(.capsule)
                        .frame(maxWidth: 170)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("danmaku-block-keywords")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                RowDivider()
                HStack {
                    Text("正则屏蔽").font(.body)
                    Spacer()
                    TextField("每行一个正则", text: settingsBinding(\.danmakuBlockRegex))
                        .multilineTextAlignment(.center)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassField(.capsule)
                        .frame(maxWidth: 170)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("danmaku-block-regex")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                RowDivider()
                PlainSliderRow(
                    title: "智能云屏蔽等级",
                    value: Binding(
                        get: { Double(SettingsStore.shared.danmakuWeight) },
                        set: { SettingsStore.shared.danmakuWeight = Int($0.rounded()) }
                    ),
                    range: 0...11,
                    step: 1
                ) { "\(Int($0)) 级 · 屏蔽低于此权重" }
                RowDivider()
                ForEach(Array(danmakuBlockTypeOptions.enumerated()), id: \.element.0) { index, option in
                    PlainToggleRow(
                        title: "屏蔽\(option.1)",
                        isOn: Binding(
                            get: { SettingsStore.shared.danmakuBlockTypes.contains(option.0) },
                            set: { enabled in
                                if enabled { SettingsStore.shared.danmakuBlockTypes.insert(option.0) }
                                else { SettingsStore.shared.danmakuBlockTypes.remove(option.0) }
                            }
                        )
                    )
                    if index < danmakuBlockTypeOptions.count - 1 { RowDivider() }
                }
                RowDivider()
                Button {
                    showSyncRules = true
                } label: {
                    HStack {
                        Text("同步屏蔽词").font(.body)
                        Spacer()
                        Text("\(SettingsStore.shared.danmakuSyncedRules.count) 条规则")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("danmaku-sync-rules")
            }
            SettingsFooterText(text: "本地关键词/正则与云端同步屏蔽词合并生效；智能云屏蔽按弹幕权重过滤，按类型可屏蔽滚动/顶部/底部/彩色/高级弹幕。")
        }
        .sheet(isPresented: $showSyncRules) {
            NavigationStack { DanmakuBlockRulesView() }
        }
    }

    private var danmakuBlockTypeOptions: [(Int, String)] {
        [(2, "滚动弹幕"), (5, "顶部弹幕"), (4, "底部弹幕"), (6, "彩色弹幕"), (7, "高级弹幕")]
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

/// 云端同步屏蔽词管理：拉取 /x/dm/filter/user、新增与删除规则，与本地规则合并生效
private struct DanmakuBlockRulesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var rules: [DanmakuFilterRule] = SettingsStore.shared.danmakuSyncedRules
    @State private var message = ""
    @State private var showMessage = false
    @State private var loading = false
    @State private var newType = 0
    @State private var newFilter = ""

    private let typeOptions: [(Int, String)] = [(0, "关键词"), (1, "正则"), (2, "用户")]

    var body: some View {
        List {
            Section("新增规则") {
                Picker("类型", selection: $newType) {
                    ForEach(typeOptions, id: \.0) { Text($0.1).tag($0.0) }
                }
                HStack {
                    TextField(newType == 2 ? "用户 UID 或 midHash" : (newType == 1 ? "正则表达式" : "关键词"), text: $newFilter)
                        .multilineTextAlignment(.center)
                        .autocorrectionDisabled()
                    Button("添加") { Task { await addRule() } }
                        .disabled(newFilter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || loading)
                }
            }
            Section("云端规则（\(rules.count)）") {
                if rules.isEmpty {
                    Text(AccountStore.shared.isSignedIn ? "暂无云端屏蔽规则，点右上角拉取" : "请先登录后拉取云端屏蔽规则")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(rules) { rule in
                        HStack(spacing: 8) {
                            Text(typeLabel(rule.type))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 36, alignment: .leading)
                            Text(rule.filter)
                                .font(.subheadline)
                                .lineLimit(2)
                            Spacer(minLength: 4)
                            Button(role: .destructive) {
                                Task { await deleteRule(rule) }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("删除规则 \(rule.filter)")
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .background(WallpaperBackground())
        .navigationTitle("同步屏蔽词")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await fetchRules() }
                } label: {
                    if loading { ProgressView().controlSize(.small) }
                    else { Text("拉取") }
                }
                .disabled(loading)
            }
        }
        .alert("提示", isPresented: $showMessage) {
            Button("好", role: .cancel) {}
        } message: {
            Text(message)
        }
        .task { await fetchRules() }
    }

    private func typeLabel(_ type: Int) -> String {
        switch type {
        case 0: return "关键词"
        case 1: return "正则"
        case 2: return "用户"
        default: return "其他"
        }
    }

    @MainActor
    private func fetchRules() async {
        loading = true
        defer { loading = false }
        let page = await BiliService.shared.danmakuFilterRules()
        if page.success {
            rules = page.rules
            SettingsStore.shared.danmakuSyncedRules = page.rules
        } else {
            message = page.message
            showMessage = true
        }
    }

    @MainActor
    private func addRule() async {
        loading = true
        defer { loading = false }
        let result = await BiliService.shared.addDanmakuFilterRule(type: newType, filter: newFilter)
        message = result.message
        showMessage = true
        if result.ok {
            newFilter = ""
            await fetchRules()
        }
    }

    @MainActor
    private func deleteRule(_ rule: DanmakuFilterRule) async {
        loading = true
        defer { loading = false }
        let result = await BiliService.shared.deleteDanmakuFilterRules(ids: [rule.id])
        message = result.message
        showMessage = true
        if result.ok { await fetchRules() }
    }
}

// MARK: - 评论设置

struct ReplySettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "评论设置") {
            SectionHeader(title: "评论排序")
            SettingsGroup {
                PlainPickerRow(
                    title: L10n.t("默认排序", "Default Sort"),
                    options: [("按热度", "hot"), ("按时间", "new")],
                    selection: settingsBinding(\.replyDefaultSort)
                )
            }

            SectionHeader(title: L10n.t("展示", "Display"))
            SettingsGroup {
                PlainStepperRow(title: L10n.t("长评论折叠行数", "Comment Fold Lines"), subtitle: L10n.t("超过该行数自动折叠", "Fold after lines"), value: settingsBinding(\.replyFoldLines), range: 3...20)
                RowDivider()
                PlainToggleRow(title: L10n.t("显示评论地区", "Show Comment Location"), isOn: settingsBinding(\.replyShowLocation))
                RowDivider()
                PlainToggleRow(title: L10n.t("显示 IP 属地", "Show IP Location"), isOn: settingsBinding(\.replyShowIP))
                RowDivider()
                PlainToggleRow(title: L10n.t("显示评论图片", "Show Comment Images"), isOn: settingsBinding(\.replyShowImages))
                RowDivider()
                PlainToggleRow(title: L10n.t("显示表情", "Show Emojis"), isOn: settingsBinding(\.replyShowEmote))
                RowDivider()
                HStack {
                    Text("评论关键词屏蔽").font(.body)
                    Spacer()
                    TextField("逗号分隔", text: settingsBinding(\.replyKeywordFilter))
                        .multilineTextAlignment(.center)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassField(.capsule)
                        .frame(maxWidth: 160)
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                RowDivider()
                PlainStepperRow(title: "@ 数量隐藏阈值（0 关闭）", subtitle: "@ 数量超过该值的评论将被隐藏", value: settingsBinding(\.replyAtHideThreshold), range: 0...20)
            }
            SettingsFooterText(text: "修改后重新进入评论区即可生效。")
        }
    }
}

// MARK: - 动态设置

struct DynamicSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: L10n.t("动态设置", "Dynamics")) {
            SectionHeader(title: L10n.t("刷新", "Refresh"))
            SettingsGroup {
                PlainStepperRow(title: L10n.t("检查未读动态周期", "Check Interval"), subtitle: L10n.t("单位：分钟", "Unit: min"), value: settingsBinding(\.dynamicCheckInterval), range: 1...60)
                RowDivider()
                PlainPickerRow(
                    title: L10n.t("动态展示", "Dynamic Display"),
                    options: [("综合", "all"), ("仅视频", "video"), ("仅图文", "image")],
                    selection: settingsBinding(\.dynFilterTag)
                )
            }

            SectionHeader(title: L10n.t("默认显示", "Default Tab"))
            SettingsGroup {
                PlainPickerRow(
                    title: L10n.t("动态页默认显示", "Default Dynamic Tab"),
                    subtitle: L10n.t("打开动态页时默认选中的分段", "Tab selected when opening Activity"),
                    options: [("综合", "综合"), ("视频", "视频"), ("追番", "追番")],
                    selection: settingsBinding(\.dynDefaultKind)
                )
            }

            SectionHeader(title: L10n.t("内容过滤", "Content Filter"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("显示关注按钮", "Show Follow Button"), subtitle: "在动态卡片右上角显示关注/已关注按钮", isOn: settingsBinding(\.showFollowStatus))
                RowDivider()
                PlainToggleRow(title: L10n.t("屏蔽带货动态", "Block Promotional Dynamics"), isOn: settingsBinding(\.antiGoodsDyn))
                RowDivider()
                HStack {
                    Text("动态关键词过滤").font(.body)
                    Spacer()
                    TextField("以逗号分隔", text: settingsBinding(\.dynKeywordFilter))
                        .multilineTextAlignment(.center)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassField(.capsule)
                        .frame(maxWidth: 160)
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            SectionHeader(title: L10n.t("互动与操作", "Interactions"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("显示动态互动内容", "Show Interactions"), subtitle: L10n.t("点赞、热评等", "Likes & Hot Comments"), isOn: settingsBinding(\.showDynInteraction))
                RowDivider()
                PlainToggleRow(title: L10n.t("详情页展示底部操作栏", "Show Action Bar"), isOn: settingsBinding(\.showDynActionBar))
            }
        }
    }
}

// MARK: - 搜索设置

struct SearchSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: L10n.t("搜索设置", "Search")) {
            SectionHeader(title: "搜索")
            SettingsGroup {
                PlainToggleRow(title: L10n.t("搜索建议", "Search Suggestions"), isOn: settingsBinding(\.searchSuggestion))
                RowDivider()
                PlainToggleRow(title: "大家都在搜", isOn: settingsBinding(\.enableHotKey))
                RowDivider()
                PlainToggleRow(title: L10n.t("搜索发现", "Search Discovery"), isOn: settingsBinding(\.enableSearchRcmd))
                RowDivider()
                PlainToggleRow(title: L10n.t("搜索默认词", "Default Search Word"), subtitle: L10n.t("在首页搜索框展示提示词", "Search Placeholder"), isOn: settingsBinding(\.enableSearchWord))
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

            SectionHeader(title: L10n.t("体验", "Experience"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("震动反馈", "Haptics"), subtitle: "按钮与切换时提供轻震动", isOn: settingsBinding(\.vibrationFeedback))
            }
        }
    }
}

// MARK: - 空降助手

struct SponsorBlockView: View {
    var body: some View {
        SettingsPageScaffold(title: L10n.t("空降助手", "SponsorBlock")) {
            SectionHeader(title: L10n.t("开关", "Toggles"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("启用空降助手", "Enable SponsorBlock"), subtitle: L10n.t("自动跳过指定片段", "Auto Skip Segments"), isOn: settingsBinding(\.enableSponsorBlock))
            }

            SectionHeader(title: L10n.t("跳过的片段类型", "Segment Types"))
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

            SectionHeader(title: L10n.t("服务器", "Server"))
            SettingsGroup {
                HStack {
                    Text("自定义空降服务器").font(.body)
                    Spacer()
                    TextField("留空使用内置", text: settingsBinding(\.skipServer))
                        .multilineTextAlignment(.center)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassField(.capsule)
                        .frame(maxWidth: 180)
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            SettingsFooterText(text: "默认仅跳过「恰饭广告」片段；留空使用内置主节点 https://bsb.prts.cc，已填写时以自定义服务器为准。")
        }
    }
}

// MARK: - 画质与视频源

struct VideoSourceSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: L10n.t("画质与视频源", "Quality & Video Source")) {
            SectionHeader(title: L10n.t("视频线路", "Video Source"))
            SettingsLinkRow(
                title: "CDN 设置",
                subtitle: "自动测速，或手动选择腾讯云 / 阿里云 / 华为云等线路",
                value: SettingsStore.shared.cdnMode == "auto" ? "自动" : "手动",
                symbol: "speedometer",
                tint: .purple
            ) { CDNSettingsView() }
            SettingsFooterText(text: "CDN 设置会作用于普通视频、番剧与直播解析出的播放地址域名；资源路径保持不变。")

            SectionHeader(title: L10n.t("画质", "Quality"))
            SettingsGroup {
                PlainPickerRow(
                    title: L10n.t("默认画质", "Default Quality"),
                    options: [
                        ("8K 超清", 127), ("4K 超清", 120), ("1080P60", 116),
                        ("1080P+", 112), ("1080P", 80), ("720P", 64),
                        ("480P", 32), ("360P", 16),
                    ],
                    selection: settingsBinding(\.defaultQuality)
                )
                RowDivider()
                PlainPickerRow(
                    title: L10n.t("默认音质", "Default Audio"),
                    options: [("最高", "highest"), ("192K", "192"), ("132K", "132"), ("64K", "64")],
                    selection: settingsBinding(\.defaultAudioQuality)
                )
                RowDivider()
                PlainPickerRow(
                    title: L10n.t("默认解码格式", "Default Codec"),
                    options: StreamCodec.allCases.map { ($0.label, $0.rawValue) },
                    selection: settingsBinding(\.defaultCodec)
                )
            }
            SettingsFooterText(text: "播放时可在播放器右上角临时切换清晰度；未登录时高画质可能受限（请求固定携带 try_look=1，由服务端决定可用的清晰度）。")
        }
    }
}

// MARK: - 下载设置

struct DownloadSettingsView: View {
    /// 当前账号状态下可下载的全部清晰度（来自公开视频 playStream.support_formats）
    @State private var availableQualities: [PlayQuality] = []
    @State private var qualitiesLoaded = false

    private var qualityOptions: [(label: String, value: String)] {
        var options: [(label: String, value: String)]
        if qualitiesLoaded, !availableQualities.isEmpty {
            options = availableQualities.map { ($0.label, $0.label) }
        } else {
            options = [("1080P", "1080P"), ("720P", "720P"), ("480P", "480P"), ("360P", "360P")]
        }
        // 当前保存值不在选项里时也作为一项保留，胶囊始终有内容可显示
        let current = SettingsStore.shared.downloadQuality
        if !current.isEmpty, !options.contains(where: { $0.value == current }) {
            options.append((current, current))
        }
        return options
    }

    var body: some View {
        SettingsPageScaffold(title: L10n.t("下载设置", "Download Settings")) {
            SectionHeader(title: L10n.t("默认下载", "Default Download"))
            SettingsGroup {
                PlainPickerRow(
                    title: L10n.t("默认下载画质", "Default Download Quality"),
                    options: qualityOptions,
                    selection: settingsBinding(\.downloadQuality),
                    badgeFor: { label in
                        availableQualities.first { $0.label == label }?.requiresVip ?? false
                    }
                )
                RowDivider()
                PlainPickerRow(
                    title: L10n.t("默认下载音质", "Default Download Audio"),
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
                PlainToggleRow(title: L10n.t("自动保存下载进度", "Auto Save Download Progress"), subtitle: L10n.t("离线播放时记住上次位置", "Remember Offline Progress"), isOn: settingsBinding(\.autoSaveDownloadedProgress))
            }

            SettingsLinkRow(
                title: "打开下载管理",
                subtitle: L10n.t("查看任务进度与已完成视频", "View downloads"),
                symbol: "tray.and.arrow.down.fill",
                tint: .blue
            ) { DownloadsView() }
            SettingsFooterText(text: qualitiesLoaded && !availableQualities.isEmpty
                ? "画质选项来自当前账号可访问的清晰度；下载时仍可单独选择。下载的视频保存在「App 文稿 / Downloads」，完成后可离线播放。"
                : "未取到当前账号可用清晰度，暂显示基础画质；请联网后重进本页。下载的视频保存在「App 文稿 / Downloads」，完成后可离线播放。")
        }
        .task {
            guard let detail = await BiliService.shared.video(bvid: "BV1bY4y1v7Mb"),
                  let stream = await BiliService.shared.playStream(for: detail, cid: nil),
                  !stream.qualities.isEmpty else {
                qualitiesLoaded = false
                return
            }
            let sorted = stream.qualities.sorted { $0.qn > $1.qn }
            availableQualities = sorted
            qualitiesLoaded = true
            // 接口返回的清晰度名称带后缀（如「720P 高清」），旧设置值可能是不带后缀的「720P」：
            // 按 qn 对齐到当前接口的真实名称，既让胶囊显示正确选项，也让下载时能按名称匹配到同一档 qn。
            let current = SettingsStore.shared.downloadQuality
            if !current.isEmpty, !sorted.contains(where: { $0.label == current }) {
                let canonicalQNs = [127, 126, 125, 120, 116, 112, 80, 74, 64, 32, 16, 6]
                if let canonical = canonicalQNs.first(where: { BiliService.qualityLabel($0) == current }),
                   let match = sorted.first(where: { $0.qn == canonical }) {
                    SettingsStore.shared.downloadQuality = match.label
                    NSLog("%@", "[DownloadSettings] quality \(current) -> \(match.label) qn=\(match.qn)")
                }
            }
        }
    }
}

// MARK: - 账号与隐私

struct PrivacySettingsView: View {
    @State private var showLogin = false

    var body: some View {
        SettingsPageScaffold(title: L10n.t("账号与隐私", "Account & Privacy")) {
            SectionHeader(title: L10n.t("播放与历史", "Playback & History"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("隐身模式", "Incognito"), subtitle: L10n.t("不记录观看历史，也不同步 B 站历史", "Incognito Mode"), isOn: settingsBinding(\.incognito))
                RowDivider()
                PlainToggleRow(title: "记录搜索历史", isOn: settingsBinding(\.rememberSearchHistory))
                RowDivider()
                PlainToggleRow(title: L10n.t("消息页禁用「收到的赞」", "Hide Likes in Messages"), isOn: settingsBinding(\.hideLikeMessage))
            }

            SectionHeader(title: L10n.t("账号", "Account"))
            if AccountStore.shared.isSignedIn {
                SettingsGroup {
                    HStack(spacing: 12) {
                        AsyncAvatar(url: AccountStore.shared.profile.avatar, size: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(AccountStore.shared.profile.name).font(.headline)
                            Text("UID \(String(AccountStore.shared.profile.mid))").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(14)
                    RowDivider()
                    Button {
                        showLogin = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "person.badge.plus")
                                .font(.body)
                                .foregroundStyle(SettingsStore.shared.accent.color)
                            Text("添加账号").font(.body).foregroundStyle(.primary)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-add-account")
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
        .fullScreenCover(isPresented: $showLogin) {
            LoginView()
        }
    }
}

// MARK: - 网络与缓存

struct NetworkSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: L10n.t("网络与缓存", "Network & Cache")) {
            SectionHeader(title: L10n.t("网络", "Network"))
            SettingsGroup {
                PlainStepperRow(title: L10n.t("连接重试次数", "Retry Count"), subtitle: L10n.t("为 0 时禁用", "0 to disable"), value: settingsBinding(\.retryCount), range: 0...10)
                RowDivider()
                PlainStepperRow(title: L10n.t("连接重试间隔", "Retry Interval"), subtitle: L10n.t("单位：秒，实际间隔 = 间隔 × 重试次数", "Unit: sec, interval × retries"), value: settingsBinding(\.retryInterval), range: 0...10)
                RowDivider()
                HStack {
                    Text("代理").font(.body)
                    Spacer()
                    TextField("host:port", text: settingsBinding(\.proxyHost))
                        .multilineTextAlignment(.center)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassField(.capsule)
                        .frame(maxWidth: 170)
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            SectionHeader(title: L10n.t("缓存", "Cache"))
            SettingsGroup {
                PlainStepperRow(title: L10n.t("最大缓存大小", "Max Cache Size"), subtitle: L10n.t("单位：MB", "Unit: MB"), value: settingsBinding(\.maxCacheSizeMB), range: 128...4096)
            }
            SettingsFooterText(text: "缓存上限与代理保存在本机：最大缓存大小写入 URLCache 磁盘容量、代理写入 URLSession 配置，二者在 App 启动创建网络客户端时生效，修改后需重启 App；连接重试次数与间隔每次请求实时读取。")
        }
    }
}

// MARK: - 高级设置

struct AdvancedSettingsView: View {
    var body: some View {
        SettingsPageScaffold(title: "高级设置") {
            SectionHeader(title: L10n.t("图片与内容", "Images & Content"))
            SettingsGroup {
                PlainToggleRow(title: L10n.t("快速收藏", "Quick Favorite"), subtitle: L10n.t("点按收藏至默认收藏夹", "Quick Favorite"), isOn: settingsBinding(\.enableQuickFav))
                RowDivider()
                PlainToggleRow(title: L10n.t("启用 AI 总结", "Enable AI Summary"), subtitle: "视频详情页展示 AI 总结入口", isOn: settingsBinding(\.enableAI))
            }

            SettingsFooterText(text: "快速收藏关闭时，点击收藏会弹出收藏夹选择面板；开启时直接收藏到默认收藏夹。AI 总结开启后会在视频详情页尝试加载 AI 总结。")
        }
    }
}

// MARK: - 存储与清理

struct StorageSettingsView: View {
    @State private var downloadsBytes: Int64 = 0
    @State private var cacheBytes: Int64 = 0
    @State private var downloadsCount: Int = 0

    var body: some View {
        SettingsPageScaffold(title: L10n.t("存储与清理", "Storage & Cleanup")) {
            SectionHeader(title: L10n.t("占用", "Usage"))
            SettingsGroup {
                infoRow("下载视频", value: formatBytes(downloadsBytes), symbol: "film")
                RowDivider()
                infoRow("图片与网络缓存", value: formatBytes(cacheBytes), symbol: "photo.on.rectangle")
                RowDivider()
                infoRow("已下载任务", value: "\(downloadsCount) 个", symbol: "arrow.down.circle")
                RowDivider()
                infoRow("搜索历史", value: "\(SettingsStore.shared.searchHistory.count) 条", symbol: "clock.arrow.circlepath")
            }

            SectionHeader(title: L10n.t("清理", "Cleanup"))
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

/// 直接加载真实 AppIcon 资源，84×84、圆角 18.8pt，不填渐变底色
private struct AboutAppIcon: View {
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: 18.8, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemFill))
            }
        }
        .frame(width: 84, height: 84)
        .clipShape(RoundedRectangle(cornerRadius: 18.8, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
        .task { image = Self.load() }
    }

    private static func load() -> UIImage? {
        // Assets.car 里的 AppIcon 单张 PNG 无法用 UIImage(named:) 取到，优先读普通资源副本
        if let icon = UIImage(named: "appicon-1024") { return icon }
        if let url = Bundle.main.url(forResource: "appicon-1024", withExtension: "png"),
           let icon = UIImage(contentsOfFile: url.path) {
            return icon
        }
        if let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleIconName") as? String,
           let icon = UIImage(named: name) {
            return icon
        }
        if let icon = UIImage(named: "AppIcon") { return icon }
        return nil
    }
}

struct AboutView: View {
    @State private var safariURL: SafariURL?
    var body: some View {
        SettingsPageScaffold(title: L10n.t("关于 BiliPlus", "About BiliPlus")) {
            VStack(spacing: 12) {
                AboutAppIcon()
                Text("BiliPlus")
                    .font(.title2.bold())
                Text("版本 \(AppVersion.short) (Build \(AppVersion.build))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("纯原生 SwiftUI 编写的第三方哔哩哔哩客户端")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)

            SectionHeader(title: L10n.t("项目说明", "About"))
            SettingsGroup {
                VStack(alignment: .leading, spacing: 8) {
                    Text("BiliPlus 是学习用途的独立实现，功能与信息架构参考 PiliPlus（GPL-3.0），部分交互与视觉参考 MiniBili 公开资料；界面采用 Apple Liquid Glass 规范。")
                    Text("本项目借助 DeepSeek Harness 完成开发与测试。")
                    Text("• 所有请求直接发送到 B 站公开接口，没有自有服务器\n• 登录凭证只保存在系统钥匙串\n• 不包含广告、跟踪器或内购")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            SectionHeader(title: L10n.t("致谢", "Credits"))
            SettingsGroup {
                VStack(alignment: .leading, spacing: 8) {
                    Text("PiliPlus / PiliPala 社区")
                    Text("MiniBili 公开资料")
                    Text("DeepSeek Harness")
                    Text("Apple SwiftUI · Liquid Glass · AVFoundation")
                    Text("bilibili-API-collect 接口文档")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            SettingsGroup {
                Button {
                    if let url = URL(string: "https://github.com/byteat/BiliPlus") {
                        safariURL = SafariURL(url: url)
                    }
                } label: {
                    HStack {
                        Text("GitHub 项目地址").font(.body).foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            SettingsFooterText(text: "本应用与哔哩哔哩官方无关，仅供学习与个人使用。")
        }
        .sheet(item: $safariURL) { item in
            SafariView(url: item.url)
        }
    }
}


// MARK: - 首页标签页编辑

private struct HomeFeedEditor: View {
    @State private var order: [HomeFeed] = []
    @State private var disabled: Set<String> = []

    var body: some View {
        SettingsGroup {
            ForEach(order) { feed in
                HStack(spacing: 10) {
                    Image(systemName: "line.3.horizontal")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    Text(feed.title)
                        .font(.subheadline)
                        .foregroundStyle(disabled.contains(feed.rawValue) ? .secondary : .primary)
                    Spacer()
                    Toggle("", isOn: binding(for: feed))
                        .labelsHidden()
                        .tint(SettingsStore.shared.accent.color)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
            .onMove { from, to in
                order.move(fromOffsets: from, toOffset: to)
                commit()
            }
        }
        .onAppear {
            let parsed = SettingsStore.shared.homeFeedOrder
                .split(separator: ",")
                .compactMap { HomeFeed(rawValue: String($0).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "排行", with: "分区")) }
            var full = parsed
            for feed in HomeFeed.allCases where !full.contains(feed) {
                full.append(feed)
            }
            order = full.isEmpty ? HomeFeed.allCases : full
            disabled = Set(
                SettingsStore.shared.homeFeedDisabled
                    .split(separator: ",")
                    .map { String($0).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "排行", with: "分区") }
            )
        }
    }

    private func binding(for feed: HomeFeed) -> Binding<Bool> {
        Binding(
            get: { !disabled.contains(feed.rawValue) },
            set: { enabled in
                if enabled {
                    disabled.remove(feed.rawValue)
                } else {
                    disabled.insert(feed.rawValue)
                }
                commit()
            }
        )
    }

    private func commit() {
        SettingsStore.shared.homeFeedOrder = order.map(\.rawValue).joined(separator: ",")
        SettingsStore.shared.homeFeedDisabled = disabled.sorted().joined(separator: ",")
    }
}
