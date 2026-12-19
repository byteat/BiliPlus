import SwiftUI

// MARK: - 外观枚举

enum AccentTheme: String, CaseIterable, Identifiable {
    case blue, pink, indigo, green, orange

    var id: String { rawValue }
    var label: String {
        switch self {
        case .blue: return "B 站蓝"
        case .pink: return "樱花粉"
        case .indigo: return "靛紫"
        case .green: return "青竹绿"
        case .orange: return "暖橙"
        }
    }
    var color: Color {
        switch self {
        case .blue: return .blue
        case .pink: return .pink
        case .indigo: return .indigo
        case .green: return .green
        case .orange: return .orange
        }
    }
}

enum GlassStyle: String, CaseIterable, Identifiable {
    case regular, clear, tinted, identity

    var id: String { rawValue }
    var label: String {
        switch self {
        case .regular: return "标准玻璃"
        case .clear: return "清澈玻璃"
        case .tinted: return "染色玻璃"
        case .identity: return "无玻璃"
        }
    }

    func glass(accent: Color) -> Glass {
        switch self {
        case .regular: return .regular.interactive(true)
        case .clear: return .clear.interactive(true)
        case .tinted: return .regular.tint(accent).interactive(true)
        case .identity: return .identity
        }
    }
}

enum WallpaperStyle: String, CaseIterable, Identifiable {
    case sky, ocean, blossom, night, none

    var id: String { rawValue }
    var label: String {
        switch self {
        case .sky: return "晴空"
        case .ocean: return "深海"
        case .blossom: return "樱云"
        case .night: return "夜色"
        case .none: return "无壁纸"
        }
    }
}

enum VideoCardStyle: String, CaseIterable, Identifiable {
    case double, single, compactSingle

    var id: String { rawValue }
    var label: String {
        switch self {
        case .double: return "双列卡片"
        case .single: return "单列卡片"
        case .compactSingle: return "紧凑型单列"
        }
    }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case simplified, traditional, english

    var id: String { rawValue }
    var label: String {
        switch self {
        case .simplified: return "简体中文"
        case .traditional: return "繁體中文"
        case .english: return "English"
        }
    }
}

enum PlayerMode: String, CaseIterable, Identifiable {
    case mini, classic

    var id: String { rawValue }
    var label: String {
        switch self {
        case .mini: return "Mini 播放器"
        case .classic: return "经典播放器"
        }
    }
}

enum SkipSegment: String, CaseIterable, Identifiable {
    case sponsor = "恰饭广告"
    case intro = "片头"
    case outro = "片尾"
    case endingCTA = "求三连"
    case recap = "回顾"
    case offTopic = "离题闲聊"

    var id: String { rawValue }
}

// MARK: - 设置存储

@MainActor
@Observable
final class SettingsStore {
    static let shared = SettingsStore()

    var accent: AccentTheme {
        didSet { save() }
    }
    var glassStyle: GlassStyle {
        didSet { save() }
    }
    var lightWallpaper: WallpaperStyle {
        didSet { save() }
    }
    var darkWallpaper: WallpaperStyle {
        didSet { save() }
    }
    var cardStyle: VideoCardStyle {
        didSet { save() }
    }
    var language: AppLanguage {
        didSet { save() }
    }
    var incognito: Bool {
        didSet { save() }
    }
    var resumeOnReturn: Bool {
        didSet { save() }
    }
    var swipeVolume: Bool {
        didSet { save() }
    }
    var autoPlayNext: Bool {
        didSet { save() }
    }
    var danmakuEnabled: Bool {
        didSet { save() }
    }
    var danmakuTapEnabled: Bool {
        didSet { save() }
    }
    var collapsePlayerOnScroll: Bool {
        didSet { save() }
    }
    var skipSegments: Set<String> {
        didSet { save() }
    }
    var customCDN: String {
        didSet { save() }
    }
    var skipServer: String {
        didSet { save() }
    }
    var showDanmakuCount: Bool {
        didSet { save() }
    }
    var showViewCount: Bool {
        didSet { save() }
    }
    var rememberSearchHistory: Bool {
        didSet { save() }
    }
    var searchHistory: [String] {
        didSet { save() }
    }
    /// 底部导航启用的标签；底栏宽度会按启用数量自适应
    var enabledTabs: Set<String> {
        didSet { save() }
    }
    var playerMode: PlayerMode {
        didSet { save() }
    }
    /// 已下载视频边播边存，画中画恢复后接着上次进度
    var autoSaveDownloadedProgress: Bool {
        didSet { save() }
    }

    private let defaults = UserDefaults.standard

    private init() {
        accent = AccentTheme(rawValue: defaults.string(forKey: "accent") ?? "") ?? .blue
        glassStyle = GlassStyle(rawValue: defaults.string(forKey: "glassStyle") ?? "") ?? .regular
        lightWallpaper = WallpaperStyle(rawValue: defaults.string(forKey: "lightWallpaper") ?? "") ?? .sky
        darkWallpaper = WallpaperStyle(rawValue: defaults.string(forKey: "darkWallpaper") ?? "") ?? .night
        cardStyle = VideoCardStyle(rawValue: defaults.string(forKey: "cardStyle") ?? "") ?? .double
        language = AppLanguage(rawValue: defaults.string(forKey: "language") ?? "") ?? .simplified
        incognito = defaults.object(forKey: "incognito") as? Bool ?? false
        resumeOnReturn = defaults.object(forKey: "resumeOnReturn") as? Bool ?? false
        swipeVolume = defaults.object(forKey: "swipeVolume") as? Bool ?? true
        autoPlayNext = defaults.object(forKey: "autoPlayNext") as? Bool ?? true
        danmakuEnabled = defaults.object(forKey: "danmakuEnabled") as? Bool ?? true
        danmakuTapEnabled = defaults.object(forKey: "danmakuTapEnabled") as? Bool ?? true
        collapsePlayerOnScroll = defaults.object(forKey: "collapsePlayerOnScroll") as? Bool ?? true
        skipSegments = Set(defaults.stringArray(forKey: "skipSegments") ?? [SkipSegment.sponsor.rawValue])
        customCDN = defaults.string(forKey: "customCDN") ?? ""
        skipServer = defaults.string(forKey: "skipServer") ?? ""
        showDanmakuCount = defaults.object(forKey: "showDanmakuCount") as? Bool ?? true
        showViewCount = defaults.object(forKey: "showViewCount") as? Bool ?? true
        rememberSearchHistory = defaults.object(forKey: "rememberSearchHistory") as? Bool ?? true
        searchHistory = defaults.stringArray(forKey: "searchHistory") ?? ["影视飓风", "iPhone 评测", "原神"]
        let savedTabs = defaults.stringArray(forKey: "enabledTabs") ?? []
        enabledTabs = Set(savedTabs.isEmpty ? AppTab.allKeys : savedTabs)
        playerMode = PlayerMode(rawValue: defaults.string(forKey: "playerMode") ?? "") ?? .mini
        autoSaveDownloadedProgress = defaults.object(forKey: "autoSaveDownloadedProgress") as? Bool ?? true
    }

    func isTabEnabled(_ tab: AppTab) -> Bool { enabledTabs.contains(tab.key) }

    /// 至少保留一个标签，避免底部导航完全消失
    func setTab(_ tab: AppTab, enabled: Bool) {
        if !enabled, enabledTabs.count == 1, enabledTabs.contains(tab.key) { return }
        if enabled {
            enabledTabs.insert(tab.key)
        } else {
            enabledTabs.remove(tab.key)
        }
        save()
    }

    private func save() {
        defaults.set(accent.rawValue, forKey: "accent")
        defaults.set(glassStyle.rawValue, forKey: "glassStyle")
        defaults.set(lightWallpaper.rawValue, forKey: "lightWallpaper")
        defaults.set(darkWallpaper.rawValue, forKey: "darkWallpaper")
        defaults.set(cardStyle.rawValue, forKey: "cardStyle")
        defaults.set(language.rawValue, forKey: "language")
        defaults.set(incognito, forKey: "incognito")
        defaults.set(resumeOnReturn, forKey: "resumeOnReturn")
        defaults.set(swipeVolume, forKey: "swipeVolume")
        defaults.set(autoPlayNext, forKey: "autoPlayNext")
        defaults.set(danmakuEnabled, forKey: "danmakuEnabled")
        defaults.set(danmakuTapEnabled, forKey: "danmakuTapEnabled")
        defaults.set(collapsePlayerOnScroll, forKey: "collapsePlayerOnScroll")
        defaults.set(Array(skipSegments), forKey: "skipSegments")
        defaults.set(customCDN, forKey: "customCDN")
        defaults.set(skipServer, forKey: "skipServer")
        defaults.set(showDanmakuCount, forKey: "showDanmakuCount")
        defaults.set(showViewCount, forKey: "showViewCount")
        defaults.set(rememberSearchHistory, forKey: "rememberSearchHistory")
        defaults.set(searchHistory, forKey: "searchHistory")
        defaults.set(Array(enabledTabs), forKey: "enabledTabs")
        defaults.set(playerMode.rawValue, forKey: "playerMode")
        defaults.set(autoSaveDownloadedProgress, forKey: "autoSaveDownloadedProgress")
    }

    func currentGlass() -> Glass { glassStyle.glass(accent: accent.color) }

    func addSearch(_ keyword: String) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard rememberSearchHistory else {
            // 官网 1068 修复：关闭「记录历史搜索」时同步清掉旧记录
            searchHistory.removeAll()
            save()
            return
        }
        searchHistory.removeAll { $0 == trimmed }
        searchHistory.insert(trimmed, at: 0)
        if searchHistory.count > 12 { searchHistory.removeLast(searchHistory.count - 12) }
        save()
    }

    func clearSearchHistory() {
        searchHistory.removeAll()
        save()
    }
}
