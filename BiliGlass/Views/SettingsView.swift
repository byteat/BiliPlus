import SwiftUI

/// 设置主页：分组标题与官网一致，点行进入同文件内的子页面
struct SettingsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                SectionHeader(title: "通用")
                GlassCard(cornerRadius: 18) {
                    VStack(spacing: 0) {
                        row("首页与推荐", symbol: "house",
                            value: SettingsStore.shared.cardStyle.label) {
                            HomeSettingsView()
                        }
                        row("视频源与画质", symbol: "server.rack",
                            value: SettingsStore.shared.customCDN.isEmpty ? "默认" : "自定义") {
                            VideoSourceSettingsView()
                        }
                        row("播放器与弹幕", symbol: "play.rectangle",
                            value: SettingsStore.shared.danmakuEnabled ? "弹幕开" : "弹幕关") {
                            PlaybackSettingsView()
                        }
                        row("主题与背景", symbol: "paintbrush",
                            value: SettingsStore.shared.accent.label) {
                            AppearanceSettingsView()
                        }
                        row("布局与导航", symbol: "square.grid.2x2",
                            value: SettingsStore.shared.cardStyle.label) {
                            LayoutSettingsView()
                        }
                        row("账号与隐私", symbol: "hand.raised",
                            value: SettingsStore.shared.incognito ? "隐身" : "关闭") {
                            PrivacySettingsView()
                        }
                    }
                    .padding(.vertical, 4)
                }

                SectionHeader(title: "存储与下载")
                GlassCard(cornerRadius: 18) {
                    VStack(spacing: 0) {
                        row("下载管理", symbol: "arrow.down.circle",
                            value: "\(DownloadManager.shared.tasks.count)") {
                            DownloadsView()
                        }
                        row("本地占用", symbol: "internaldrive", value: "128 MB") {
                            StorageSettingsView()
                        }
                        row("下载视频", symbol: "film", value: "64 MB") {
                            StorageSettingsView()
                        }
                        row("图片缓存", symbol: "photo", value: "32 MB") {
                            StorageSettingsView()
                        }
                        row("网络缓存", symbol: "network", value: "18 MB") {
                            StorageSettingsView()
                        }
                        row("临时文件", symbol: "trash", value: "14 MB") {
                            StorageSettingsView()
                        }
                        row("清理缓存", symbol: "sparkles") {
                            StorageSettingsView()
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row<Destination: View>(
        _ title: String,
        symbol: String,
        value: String? = nil,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .frame(width: 24)
                Text(title)
                    .font(.subheadline)
                Spacer()
                if let value {
                    Text(value)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 通用子页

/// 主题与背景：顶部实时预览，改主题色/玻璃/壁纸立即看到效果（官网 1067）
struct AppearanceSettingsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                SettingsPreview()

                SectionHeader(title: "主题色")
                GlassCard(cornerRadius: 18) {
                    ForEach(AccentTheme.allCases) { theme in
                        choiceRow(theme.label, color: theme.color,
                                  selected: SettingsStore.shared.accent == theme) {
                            SettingsStore.shared.accent = theme
                        }
                    }
                }

                SectionHeader(title: "玻璃样式")
                GlassCard(cornerRadius: 18) {
                    ForEach(GlassStyle.allCases) { style in
                        choiceRow(style.label,
                                  selected: SettingsStore.shared.glassStyle == style) {
                            SettingsStore.shared.glassStyle = style
                        }
                    }
                }

                SectionHeader(title: "浅色壁纸")
                GlassCard(cornerRadius: 18) {
                    ForEach(WallpaperStyle.allCases) { style in
                        choiceRow(style.label,
                                  selected: SettingsStore.shared.lightWallpaper == style) {
                            SettingsStore.shared.lightWallpaper = style
                        }
                    }
                }

                SectionHeader(title: "深色壁纸")
                GlassCard(cornerRadius: 18) {
                    ForEach(WallpaperStyle.allCases) { style in
                        choiceRow(style.label,
                                  selected: SettingsStore.shared.darkWallpaper == style) {
                            SettingsStore.shared.darkWallpaper = style
                        }
                    }
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("主题与背景")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 播放器与弹幕
struct PlaybackSettingsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                SettingsPreview()

                SectionHeader(title: "播放器样式")
                GlassCard(cornerRadius: 18) {
                    Picker("播放器样式", selection: bound(\.playerMode)) {
                        ForEach(PlayerMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(12)
                    Text("经典播放器会在控制栏显示视频标题。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                }

                SectionHeader(title: "播放")
                GlassCard(cornerRadius: 18) {
                    toggleRow("返回时继续播放", subtitle: "从上次退出的位置接着看",
                              isOn: bound(\.resumeOnReturn))
                    toggleRow("已下载视频自动保存进度",
                              subtitle: "画中画恢复后从上次进度继续，不从头播放",
                              isOn: bound(\.autoSaveDownloadedProgress))
                    toggleRow("自动连播下一个", isOn: bound(\.autoPlayNext))
                    toggleRow("右侧上下滑动调节音量", isOn: bound(\.swipeVolume))
                    toggleRow("滚动时收起播放器", isOn: bound(\.collapsePlayerOnScroll))
                }

                SectionHeader(title: "弹幕")
                GlassCard(cornerRadius: 18) {
                    toggleRow("显示弹幕", isOn: bound(\.danmakuEnabled))
                    toggleRow("点击弹幕显示操作面板", isOn: bound(\.danmakuTapEnabled))
                    toggleRow("显示弹幕数量", isOn: bound(\.showDanmakuCount))
                }

                SectionHeader(title: "自动跳过片段")
                GlassCard(cornerRadius: 18) {
                    ForEach(SkipSegment.allCases) { segment in
                        let isOn = SettingsStore.shared.skipSegments.contains(segment.rawValue)
                        Button {
                            toggleSegment(segment.rawValue)
                        } label: {
                            HStack {
                                Text(segment.rawValue)
                                    .font(.subheadline)
                                Spacer()
                                if isOn {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(SettingsStore.shared.accent.color)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("播放器与弹幕")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 首页与推荐
struct HomeSettingsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                SettingsPreview()

                SectionHeader(title: "首页卡片")
                GlassCard(cornerRadius: 18) {
                    ForEach(VideoCardStyle.allCases) { style in
                        choiceRow(style.label,
                                  selected: SettingsStore.shared.cardStyle == style) {
                            SettingsStore.shared.cardStyle = style
                        }
                    }
                }

                SectionHeader(title: "推荐显示")
                GlassCard(cornerRadius: 18) {
                    toggleRow("显示播放量", isOn: bound(\.showViewCount))
                    toggleRow("显示弹幕数", isOn: bound(\.showDanmakuCount))
                    toggleRow("自动连播下一个", isOn: bound(\.autoPlayNext))
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("首页与推荐")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 视频源与画质
struct VideoSourceSettingsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                SettingsPreview()

                SectionHeader(title: "自定义 CDN")
                GlassCard(cornerRadius: 18) {
                    TextField("留空则使用默认线路", text: bound(\.customCDN))
                        .textFieldStyle(.plain)
                        .padding(12)
                    Text("填写后优先从该地址拉取视频资源。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                }

                SectionHeader(title: "跳过服务器")
                GlassCard(cornerRadius: 18) {
                    TextField("跳过片段服务器地址（可选）", text: bound(\.skipServer))
                        .textFieldStyle(.plain)
                        .padding(12)
                }

                SectionHeader(title: "默认跳过的片段类型")
                GlassCard(cornerRadius: 18) {
                    ForEach(SkipSegment.allCases) { segment in
                        let isOn = SettingsStore.shared.skipSegments.contains(segment.rawValue)
                        Button {
                            toggleSegment(segment.rawValue)
                        } label: {
                            HStack {
                                Text(segment.rawValue)
                                    .font(.subheadline)
                                Spacer()
                                if isOn {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(SettingsStore.shared.accent.color)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("视频源与画质")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 布局与导航
struct LayoutSettingsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                SettingsPreview()

                SectionHeader(title: "视频卡片布局")
                GlassCard(cornerRadius: 18) {
                    ForEach(VideoCardStyle.allCases) { style in
                        choiceRow(style.label,
                                  selected: SettingsStore.shared.cardStyle == style) {
                            SettingsStore.shared.cardStyle = style
                        }
                    }
                }

                SectionHeader(title: "底部标签")
                GlassCard(cornerRadius: 18) {
                    ForEach(AppTab.allCases) { tab in
                        toggleRow(tab.title, isOn: Binding(
                            get: { SettingsStore.shared.isTabEnabled(tab) },
                            set: { SettingsStore.shared.setTab(tab, enabled: $0) }
                        ))
                    }
                }
                Text("底部导航栏会按开启的标签数量自动调整宽度，至少保留一个标签。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                SectionHeader(title: "导航")
                GlassCard(cornerRadius: 18) {
                    toggleRow("滚动时收起播放器", isOn: bound(\.collapsePlayerOnScroll))
                }

                SectionHeader(title: "界面语言")
                GlassCard(cornerRadius: 18) {
                    Picker("界面语言", selection: bound(\.language)) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.label).tag(language)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(12)
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("布局与导航")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 账号与隐私
struct PrivacySettingsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                GlassCard(cornerRadius: 18) {
                    toggleRow("隐身模式", subtitle: "不记录观看历史",
                              isOn: bound(\.incognito))
                    toggleRow("记录搜索历史", isOn: bound(\.rememberSearchHistory))
                }

                SectionHeader(title: "搜索历史（\(SettingsStore.shared.searchHistory.count)）")
                GlassCard(cornerRadius: 18) {
                    if SettingsStore.shared.searchHistory.isEmpty {
                        Text("暂无搜索历史")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(14)
                    } else {
                        ForEach(SettingsStore.shared.searchHistory, id: \.self) { keyword in
                            HStack {
                                Image(systemName: "magnifyingglass")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(keyword)
                                    .font(.subheadline)
                                Spacer()
                                Button {
                                    removeHistory(keyword)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                        }
                        Button("清除全部") {
                            SettingsStore.shared.clearSearchHistory()
                        }
                        .buttonStyle(.glass)
                        .padding(12)
                    }
                }

                SectionHeader(title: "界面语言")
                GlassCard(cornerRadius: 18) {
                    Picker("界面语言", selection: bound(\.language)) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.label).tag(language)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(12)
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("账号与隐私")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func removeHistory(_ keyword: String) {
        SettingsStore.shared.searchHistory.removeAll { $0 == keyword }
    }
}

// MARK: - 存储与下载子页

struct StorageSettingsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                SectionHeader(title: "存储概览")
                GlassCard(cornerRadius: 18) {
                    storageRow("下载视频", value: "64.2 MB", symbol: "film")
                    storageRow("图片缓存", value: "31.8 MB", symbol: "photo")
                    storageRow("网络缓存", value: "18.4 MB", symbol: "network")
                    storageRow("临时文件", value: "14.1 MB", symbol: "doc")
                    HStack {
                        Text("合计 128.5 MB")
                            .font(.headline)
                        Spacer()
                    }
                    .padding(14)
                }

                SectionHeader(title: "操作")
                GlassCard(cornerRadius: 18) {
                    NavigationLink {
                        DownloadsView()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.down.circle")
                            Text("下载管理")
                                .font(.subheadline)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button("清理缓存") {
                        SearchCache.clear()
                        SettingsStore.shared.clearSearchHistory()
                        DownloadManager.shared.clearFinished()
                    }
                    .buttonStyle(.glass)
                    .padding(12)
                }
            }
            .padding(16)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("本地占用")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 公共小组件

/// 设置子页顶部的实时预览：壁纸、玻璃与主题色随设置即时变化
private struct SettingsPreview: View {
    var body: some View {
        ZStack {
            WallpaperBackground()
            VStack(spacing: 10) {
                GlassCard(cornerRadius: 14) {
                    HStack(spacing: 10) {
                        AsyncAvatar(url: "", size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("实时预览")
                                .font(.subheadline.weight(.semibold))
                            Text("主题 · 玻璃 · 壁纸")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        PillLabel("LV6", symbol: "diamond.fill")
                    }
                    .padding(10)
                }
                HStack(spacing: 8) {
                    Button("点赞") {}.buttonStyle(.glass)
                    Button("投币") {}.buttonStyle(.glass)
                    Button("收藏") {}.buttonStyle(.glass)
                }
            }
            .padding(14)
        }
        .frame(height: 170)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.25), lineWidth: 1)
        )
    }
}

@MainActor
private func bound<T>(_ keyPath: ReferenceWritableKeyPath<SettingsStore, T>) -> Binding<T> {
    Binding(
        get: { SettingsStore.shared[keyPath: keyPath] },
        set: { SettingsStore.shared[keyPath: keyPath] = $0 }
    )
}

@MainActor
private func toggleRow(_ title: String, subtitle: String? = nil,
                       isOn: Binding<Bool>) -> some View {
    Toggle(isOn: isOn) {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline)
            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
    .toggleStyle(.switch)
    .tint(SettingsStore.shared.accent.color)
    .padding(.horizontal, 14)
    .padding(.vertical, 8)
}

@MainActor
private func choiceRow(_ label: String, color: Color? = nil, selected: Bool,
                       choose: @escaping () -> Void) -> some View {
    Button(action: choose) {
        HStack(spacing: 10) {
            if let color {
                Circle()
                    .fill(color)
                    .frame(width: 18, height: 18)
            }
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.primary)
            Spacer()
            if selected {
                Image(systemName: "checkmark")
                    .foregroundStyle(SettingsStore.shared.accent.color)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
}

private func storageRow(_ title: String, value: String, symbol: String) -> some View {
    HStack(spacing: 10) {
        Image(systemName: symbol)
            .foregroundStyle(.secondary)
        Text(title)
            .font(.subheadline)
        Spacer()
        Text(value)
            .font(.caption)
            .foregroundStyle(.secondary)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
}

@MainActor
private func toggleSegment(_ rawValue: String) {
    if SettingsStore.shared.skipSegments.contains(rawValue) {
        SettingsStore.shared.skipSegments.remove(rawValue)
    } else {
        SettingsStore.shared.skipSegments.insert(rawValue)
    }
}
