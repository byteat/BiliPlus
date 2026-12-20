import SwiftUI
import UIKit

// MARK: - 外观枚举

enum AccentTheme: String, CaseIterable, Identifiable {
    case pili, blue, pink, indigo, green, orange

    var id: String { rawValue }
    var label: String {
        switch self {
        case .pili: return "Pili 绿"
        case .blue: return "B 站蓝"
        case .pink: return "樱花粉"
        case .indigo: return "靛紫"
        case .green: return "青竹绿"
        case .orange: return "暖橙"
        }
    }
    /// 原始品牌色，仅用于色板展示与装饰性渐变。
    var swatchColor: Color {
        switch self {
        case .pili: return Color(red: 0.247, green: 0.682, blue: 0.424)
        case .blue: return Color(red: 0.0, green: 0.478, blue: 1.0)
        case .pink: return Color(red: 1.0, green: 0.176, blue: 0.333)
        case .indigo: return Color(red: 0.345, green: 0.337, blue: 0.839)
        case .green: return Color(red: 0.204, green: 0.78, blue: 0.349)
        case .orange: return Color(red: 1.0, green: 0.584, blue: 0.0)
        }
    }

    /// 浅底上的强调色文字/图标（对白色 ≥5.79:1、对 #F2F2F7 ≥5.19:1、对 #E9E9EB ≥4.77:1）。
    private var lightHex: UInt32 {
        switch self {
        case .pili: return 0x297247
        case .blue: return 0x0062CD
        case .pink: return 0xC22241
        case .indigo: return 0x5654D2
        case .green: return 0x1E7434
        case .orange: return 0x945600
        }
    }

    /// 深底上的强调色文字/图标（对 #1C1C1E ≥5.00:1、对黑色 ≥6.17:1）。
    private var darkHex: UInt32 {
        switch self {
        case .pili: return 0x3FAE6C
        case .blue: return 0x208BFF
        case .pink: return 0xFF4065
        case .indigo: return 0x8281E0
        case .green: return 0x34C759
        case .orange: return 0xFF9500
        }
    }

    /// 随深浅色自动切换的高对比强调色（用于文字、图标、tint）。
    var color: Color {
        Color(uiColor: UIColor { traits in
            UIColor(rgbHex: traits.userInterfaceStyle == .dark ? self.darkHex : self.lightHex)
        })
    }

    /// 白字填充背景（选中胶囊、borderedProminent 主按钮）：对白色 ≥5.79:1。
    var fillColor: Color {
        Color(uiColor: UIColor(rgbHex: lightHex))
    }
}

extension UIColor {
    convenience init(rgbHex: UInt32) {
        self.init(
            red: CGFloat((rgbHex >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgbHex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgbHex & 0xFF) / 255.0,
            alpha: 1
        )
    }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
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
    case none, soft, sky, ocean, blossom, night

    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: return "无壁纸"
        case .soft: return "柔和"
        case .sky: return "晴空"
        case .ocean: return "深海"
        case .blossom: return "樱云"
        case .night: return "夜色"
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

enum DanmakuArea: String, CaseIterable, Identifiable {
    case full, half, quarter
    var id: String { rawValue }
    var label: String {
        switch self {
        case .full: return "全屏"
        case .half: return "半屏"
        case .quarter: return "1/4 屏"
        }
    }
}

enum StreamCodec: Int, CaseIterable, Identifiable {
    case automatic = 0
    case avc = 7
    case hevc = 12
    case av1 = 13

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .automatic: return "自动"
        case .avc: return "H.264 / AVC"
        case .hevc: return "H.265 / HEVC"
        case .av1: return "AV1"
        }
    }
}

// MARK: - 设置存储（覆盖 PiliPlus 的设置项）

@MainActor
@Observable
final class SettingsStore {
    static let shared = SettingsStore()

    // 外观
    var appearance: AppearanceMode { didSet { save() } }
    var accent: AccentTheme { didSet { save() } }
    var glassStyle: GlassStyle { didSet { save() } }
    var lightWallpaper: WallpaperStyle { didSet { save() } }
    var darkWallpaper: WallpaperStyle { didSet { save() } }
    var cardStyle: VideoCardStyle { didSet { save() } }
    var language: AppLanguage { didSet { save() } }
    var pureBlackTheme: Bool { didSet { save() } }
    var interfaceScale: Double { didSet { save() } }

    // 内容卡片
    var showUploaderName: Bool { didSet { save() } }
    var showFollowStatus: Bool { didSet { save() } }
    var showVideoStat: Bool { didSet { save() } }
    var showDanmakuCount: Bool { didSet { save() } }
    var showViewCount: Bool { didSet { save() } }

    // 首页与推荐
    var homeDefaultTab: String { didSet { save() } }
    var homeFeedOrder: String { didSet { save() } }
    var homeFeedDisabled: String { didSet { save() } }
    var recommendSource: String { didSet { save() } }
    var showLiveOnHome: Bool { didSet { save() } }
    var refreshOnLaunch: Bool { didSet { save() } }

    // 播放器与播放行为
    var playerMode: PlayerMode { didSet { save() } }
    var autoPlayOnEnter: Bool { didSet { save() } }
    var defaultQuality: Int { didSet { save() } }
    var defaultAudioQuality: String { didSet { save() } }
    var defaultCodec: Int { didSet { save() } }
    var defaultSpeed: Double { didSet { save() } }
    var longPressSpeed: Double { didSet { save() } }
    var enableHardwareDecode: Bool { didSet { save() } }
    var autoPlayNext: Bool { didSet { save() } }
    var resumeOnReturn: Bool { didSet { save() } }
    var autoSaveDownloadedProgress: Bool { didSet { save() } }
    var swipeVolume: Bool { didSet { save() } }
    var swipeBrightness: Bool { didSet { save() } }
    var collapsePlayerOnScroll: Bool { didSet { save() } }
    var rememberPosition: Bool { didSet { save() } }
    var fullScreenGesture: Bool { didSet { save() } }
    var subtitleEnabled: Bool { didSet { save() } }
    var subtitleSize: Double { didSet { save() } }
    var defaultLaunchTab: String { didSet { save() } }
    var userProfileDefaultTab: String { didSet { save() } }
    var darkPlayer: Bool { didSet { save() } }

    // 弹幕
    var danmakuEnabled: Bool { didSet { save() } }
    var danmakuTapEnabled: Bool { didSet { save() } }
    var danmakuFontSize: Double { didSet { save() } }
    var danmakuOpacity: Double { didSet { save() } }
    var danmakuSpeed: Double { didSet { save() } }
    var danmakuLineHeight: Double { didSet { save() } }
    var danmakuArea: DanmakuArea { didSet { save() } }
    var danmakuColorHex: String { didSet { save() } }
    var danmakuMerge: Bool { didSet { save() } }
    var danmakuShowVip: Bool { didSet { save() } }
    var danmakuBold: Bool { didSet { save() } }

    // 评论
    var replyDefaultSort: String { didSet { save() } }
    var replyShowLocation: Bool { didSet { save() } }
    var replyShowIP: Bool { didSet { save() } }
    var replyFoldLines: Int { didSet { save() } }
    var replyShowImages: Bool { didSet { save() } }
    var replyShowEmote: Bool { didSet { save() } }

    // 动态
    var dynamicCheckInterval: Int { didSet { save() } }
    var showDynDispute: Bool { didSet { save() } }
    var dynKeywordFilter: String { didSet { save() } }
    var antiGoodsDyn: Bool { didSet { save() } }
    var showDynActionBar: Bool { didSet { save() } }
    var showDynInteraction: Bool { didSet { save() } }
    var dynFilterTag: String { didSet { save() } }

    // 隐私与搜索
    var incognito: Bool { didSet { save() } }
    var rememberSearchHistory: Bool { didSet { save() } }
    var searchHistory: [String] { didSet { save() } }
    var searchSuggestion: Bool { didSet { save() } }
    var enableHotKey: Bool { didSet { save() } }
    var enableSearchRcmd: Bool { didSet { save() } }
    var enableSearchWord: Bool { didSet { save() } }
    var openInBrowser: Bool { didSet { save() } }
    var vibrationFeedback: Bool { didSet { save() } }
    var hideLikeMessage: Bool { didSet { save() } }

    // 下载
    var downloadQuality: String { didSet { save() } }
    var downloadAudioQuality: String { didSet { save() } }
    var downloadPathLabel: String { didSet { save() } }

    // 空降助手 / 视频源
    var skipSegments: Set<String> { didSet { save() } }
    var customCDN: String { didSet { save() } }
    var skipServer: String { didSet { save() } }
    var enableSponsorBlock: Bool { didSet { save() } }

    // 个性与导航
    var enabledTabs: Set<String> { didSet { save() } }
    var centerTabs: Bool { didSet { save() } }
    var dockSize: String { didSet { save() } }
    var glassNavBar: Bool { didSet { save() } }
    var commentSheet: Bool { didSet { save() } }

    // 其他
    var http2Enabled: Bool { didSet { save() } }
    var retryCount: Int { didSet { save() } }
    var retryInterval: Int { didSet { save() } }
    var proxyHost: String { didSet { save() } }
    var maxCacheSizeMB: Int { didSet { save() } }
    var autoUpdate: Bool { didSet { save() } }
    var silentDownImg: Bool { didSet { save() } }
    var enableImgMenu: Bool { didSet { save() } }
    var enableLivePhoto: Bool { didSet { save() } }
    var slideDismiss: Bool { didSet { save() } }
    var showPgcTimeline: Bool { didSet { save() } }
    var enableQuickFav: Bool { didSet { save() } }
    var enableAI: Bool { didSet { save() } }

    private let defaults = UserDefaults.standard

    private init() {
        let store = UserDefaults.standard
        func string(_ key: String) -> String { store.string(forKey: key) ?? "" }
        func bool(_ key: String, _ fallback: Bool) -> Bool {
            store.object(forKey: key) as? Bool ?? fallback
        }
        func int(_ key: String, _ fallback: Int) -> Int {
            store.object(forKey: key) as? Int ?? fallback
        }
        func double(_ key: String, _ fallback: Double) -> Double {
            store.object(forKey: key) as? Double ?? fallback
        }

        appearance = AppearanceMode(rawValue: string("appearance")) ?? .system
        accent = AccentTheme(rawValue: string("accent")) ?? .pili
        glassStyle = GlassStyle(rawValue: string("glassStyle")) ?? .regular
        lightWallpaper = WallpaperStyle(rawValue: string("lightWallpaper")) ?? .none
        darkWallpaper = WallpaperStyle(rawValue: string("darkWallpaper")) ?? .none
        cardStyle = VideoCardStyle(rawValue: string("cardStyle")) ?? .double
        language = AppLanguage(rawValue: string("language")) ?? .simplified
        pureBlackTheme = bool("pureBlackTheme", false)
        interfaceScale = double("interfaceScale", 1.0)

        showUploaderName = bool("showUploaderName", true)
        showFollowStatus = bool("showFollowStatus", true)
        showVideoStat = bool("showVideoStat", true)
        showDanmakuCount = bool("showDanmakuCount", true)
        showViewCount = bool("showViewCount", true)

        let storedDefaultTab = string("homeDefaultTab")
        homeDefaultTab = storedDefaultTab.isEmpty
            ? "推荐"
            : storedDefaultTab.replacingOccurrences(of: "排行", with: "分区")
        let storedOrder = string("homeFeedOrder")
        if storedOrder.isEmpty || storedOrder == "推荐,热门,排行,直播,影视" {
            homeFeedOrder = "直播,推荐,热门,分区,番剧,影视"
        } else {
            homeFeedOrder = storedOrder.replacingOccurrences(of: "排行", with: "分区")
        }
        homeFeedDisabled = string("homeFeedDisabled").replacingOccurrences(of: "排行", with: "分区")
        recommendSource = string("recommendSource").isEmpty ? "app" : string("recommendSource")
        showLiveOnHome = bool("showLiveOnHome", true)
        refreshOnLaunch = bool("refreshOnLaunch", false)

        playerMode = PlayerMode(rawValue: string("playerMode")) ?? .mini
        autoPlayOnEnter = bool("autoPlayOnEnter", true)
        defaultQuality = int("defaultQuality", 80)
        defaultAudioQuality = string("defaultAudioQuality").isEmpty ? "highest" : string("defaultAudioQuality")
        defaultCodec = int("defaultCodec", 0)
        defaultSpeed = double("defaultSpeed", 1.0)
        longPressSpeed = double("longPressSpeed", 2.0)
        enableHardwareDecode = bool("enableHardwareDecode", true)
        autoPlayNext = bool("autoPlayNext", true)
        resumeOnReturn = bool("resumeOnReturn", false)
        autoSaveDownloadedProgress = bool("autoSaveDownloadedProgress", true)
        swipeVolume = bool("swipeVolume", true)
        swipeBrightness = bool("swipeBrightness", true)
        collapsePlayerOnScroll = bool("collapsePlayerOnScroll", true)
        rememberPosition = bool("rememberPosition", true)
        fullScreenGesture = bool("fullScreenGesture", true)
        subtitleEnabled = bool("subtitleEnabled", true)
        subtitleSize = double("subtitleSize", 16)
        defaultLaunchTab = string("defaultLaunchTab").isEmpty ? "home" : string("defaultLaunchTab")
        userProfileDefaultTab = string("userProfileDefaultTab").isEmpty ? "uploads" : string("userProfileDefaultTab")
        darkPlayer = bool("darkPlayer", false)

        danmakuEnabled = bool("danmakuEnabled", true)
        danmakuTapEnabled = bool("danmakuTapEnabled", true)
        danmakuFontSize = double("danmakuFontSize", 16)
        danmakuOpacity = double("danmakuOpacity", 0.9)
        danmakuSpeed = double("danmakuSpeed", 1.0)
        danmakuLineHeight = double("danmakuLineHeight", 1.6)
        danmakuArea = DanmakuArea(rawValue: string("danmakuArea")) ?? .full
        danmakuColorHex = string("danmakuColorHex").isEmpty ? "#FFFFFF" : string("danmakuColorHex")
        danmakuMerge = bool("danmakuMerge", false)
        danmakuShowVip = bool("danmakuShowVip", true)
        danmakuBold = bool("danmakuBold", true)

        replyDefaultSort = string("replyDefaultSort").isEmpty ? "hot" : string("replyDefaultSort")
        replyShowLocation = bool("replyShowLocation", true)
        replyShowIP = bool("replyShowIP", true)
        replyFoldLines = int("replyFoldLines", 8)
        replyShowImages = bool("replyShowImages", true)
        replyShowEmote = bool("replyShowEmote", true)

        dynamicCheckInterval = int("dynamicCheckInterval", 5)
        showDynDispute = bool("showDynDispute", true)
        dynKeywordFilter = string("dynKeywordFilter")
        antiGoodsDyn = bool("antiGoodsDyn", false)
        showDynActionBar = bool("showDynActionBar", true)
        showDynInteraction = bool("showDynInteraction", true)
        dynFilterTag = string("dynFilterTag").isEmpty ? "all" : string("dynFilterTag")

        incognito = bool("incognito", false)
        rememberSearchHistory = bool("rememberSearchHistory", true)
        searchHistory = store.stringArray(forKey: "searchHistory") ?? ["影视飓风", "iPhone 评测", "原神"]
        searchSuggestion = bool("searchSuggestion", true)
        enableHotKey = bool("enableHotKey", true)
        enableSearchRcmd = bool("enableSearchRcmd", true)
        enableSearchWord = bool("enableSearchWord", true)
        openInBrowser = bool("openInBrowser", false)
        vibrationFeedback = bool("vibrationFeedback", true)
        hideLikeMessage = bool("hideLikeMessage", false)

        downloadQuality = string("downloadQuality").isEmpty ? "720P" : string("downloadQuality")
        downloadAudioQuality = string("downloadAudioQuality").isEmpty ? "highest" : string("downloadAudioQuality")
        downloadPathLabel = string("downloadPathLabel").isEmpty ? "App 文稿 / Downloads" : string("downloadPathLabel")

        skipSegments = Set(store.stringArray(forKey: "skipSegments") ?? [SkipSegment.sponsor.rawValue])
        customCDN = string("customCDN")
        skipServer = string("skipServer")
        enableSponsorBlock = bool("enableSponsorBlock", true)

        let savedTabs = store.stringArray(forKey: "enabledTabs") ?? []
        let legacyDefaultTabs: Set<String> = ["0", "1", "2", "3"]
        let savedSet = Set(savedTabs)
        // 新默认：首页 / 动态 / 我的；旧默认（含分区）迁移一次，其余用户自定义保持不变。
        // AppTab.follow 的 key 仍为 "1"，旧「关注」开关继续生效。
        if savedSet.isEmpty || savedSet == legacyDefaultTabs {
            enabledTabs = AppTab.defaultEnabledKeys
        } else {
            enabledTabs = savedSet
        }
        centerTabs = bool("centerTabs", true)
        dockSize = string("dockSize").isEmpty ? "medium" : string("dockSize")
        glassNavBar = bool("glassNavBar", true)
        commentSheet = bool("commentSheet", false)

        http2Enabled = bool("http2Enabled", true)
        retryCount = int("retryCount", 2)
        retryInterval = int("retryInterval", 1)
        proxyHost = string("proxyHost")
        maxCacheSizeMB = int("maxCacheSizeMB", 512)
        autoUpdate = bool("autoUpdate", true)
        silentDownImg = bool("silentDownImg", true)
        enableImgMenu = bool("enableImgMenu", true)
        enableLivePhoto = bool("enableLivePhoto", false)
        slideDismiss = bool("slideDismiss", true)
        showPgcTimeline = bool("showPgcTimeline", true)
        enableQuickFav = bool("enableQuickFav", false)
        enableAI = bool("enableAI", false)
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
        defaults.set(appearance.rawValue, forKey: "appearance")
        defaults.set(accent.rawValue, forKey: "accent")
        defaults.set(glassStyle.rawValue, forKey: "glassStyle")
        defaults.set(lightWallpaper.rawValue, forKey: "lightWallpaper")
        defaults.set(darkWallpaper.rawValue, forKey: "darkWallpaper")
        defaults.set(cardStyle.rawValue, forKey: "cardStyle")
        defaults.set(language.rawValue, forKey: "language")
        defaults.set(pureBlackTheme, forKey: "pureBlackTheme")
        defaults.set(interfaceScale, forKey: "interfaceScale")

        defaults.set(showUploaderName, forKey: "showUploaderName")
        defaults.set(showFollowStatus, forKey: "showFollowStatus")
        defaults.set(showVideoStat, forKey: "showVideoStat")
        defaults.set(showDanmakuCount, forKey: "showDanmakuCount")
        defaults.set(showViewCount, forKey: "showViewCount")

        defaults.set(homeDefaultTab, forKey: "homeDefaultTab")
        defaults.set(homeFeedOrder, forKey: "homeFeedOrder")
        defaults.set(homeFeedDisabled, forKey: "homeFeedDisabled")
        defaults.set(recommendSource, forKey: "recommendSource")
        defaults.set(showLiveOnHome, forKey: "showLiveOnHome")
        defaults.set(refreshOnLaunch, forKey: "refreshOnLaunch")

        defaults.set(playerMode.rawValue, forKey: "playerMode")
        defaults.set(autoPlayOnEnter, forKey: "autoPlayOnEnter")
        defaults.set(defaultQuality, forKey: "defaultQuality")
        defaults.set(defaultAudioQuality, forKey: "defaultAudioQuality")
        defaults.set(defaultCodec, forKey: "defaultCodec")
        defaults.set(defaultSpeed, forKey: "defaultSpeed")
        defaults.set(longPressSpeed, forKey: "longPressSpeed")
        defaults.set(enableHardwareDecode, forKey: "enableHardwareDecode")
        defaults.set(autoPlayNext, forKey: "autoPlayNext")
        defaults.set(resumeOnReturn, forKey: "resumeOnReturn")
        defaults.set(autoSaveDownloadedProgress, forKey: "autoSaveDownloadedProgress")
        defaults.set(swipeVolume, forKey: "swipeVolume")
        defaults.set(swipeBrightness, forKey: "swipeBrightness")
        defaults.set(collapsePlayerOnScroll, forKey: "collapsePlayerOnScroll")
        defaults.set(rememberPosition, forKey: "rememberPosition")
        defaults.set(fullScreenGesture, forKey: "fullScreenGesture")
        defaults.set(subtitleEnabled, forKey: "subtitleEnabled")
        defaults.set(subtitleSize, forKey: "subtitleSize")
        defaults.set(defaultLaunchTab, forKey: "defaultLaunchTab")
        defaults.set(userProfileDefaultTab, forKey: "userProfileDefaultTab")
        defaults.set(darkPlayer, forKey: "darkPlayer")

        defaults.set(danmakuEnabled, forKey: "danmakuEnabled")
        defaults.set(danmakuTapEnabled, forKey: "danmakuTapEnabled")
        defaults.set(danmakuFontSize, forKey: "danmakuFontSize")
        defaults.set(danmakuOpacity, forKey: "danmakuOpacity")
        defaults.set(danmakuSpeed, forKey: "danmakuSpeed")
        defaults.set(danmakuLineHeight, forKey: "danmakuLineHeight")
        defaults.set(danmakuArea.rawValue, forKey: "danmakuArea")
        defaults.set(danmakuColorHex, forKey: "danmakuColorHex")
        defaults.set(danmakuMerge, forKey: "danmakuMerge")
        defaults.set(danmakuShowVip, forKey: "danmakuShowVip")
        defaults.set(danmakuBold, forKey: "danmakuBold")

        defaults.set(replyDefaultSort, forKey: "replyDefaultSort")
        defaults.set(replyShowLocation, forKey: "replyShowLocation")
        defaults.set(replyShowIP, forKey: "replyShowIP")
        defaults.set(replyFoldLines, forKey: "replyFoldLines")
        defaults.set(replyShowImages, forKey: "replyShowImages")
        defaults.set(replyShowEmote, forKey: "replyShowEmote")

        defaults.set(dynamicCheckInterval, forKey: "dynamicCheckInterval")
        defaults.set(showDynDispute, forKey: "showDynDispute")
        defaults.set(dynKeywordFilter, forKey: "dynKeywordFilter")
        defaults.set(antiGoodsDyn, forKey: "antiGoodsDyn")
        defaults.set(showDynActionBar, forKey: "showDynActionBar")
        defaults.set(showDynInteraction, forKey: "showDynInteraction")
        defaults.set(dynFilterTag, forKey: "dynFilterTag")

        defaults.set(incognito, forKey: "incognito")
        defaults.set(rememberSearchHistory, forKey: "rememberSearchHistory")
        defaults.set(searchHistory, forKey: "searchHistory")
        defaults.set(searchSuggestion, forKey: "searchSuggestion")
        defaults.set(enableHotKey, forKey: "enableHotKey")
        defaults.set(enableSearchRcmd, forKey: "enableSearchRcmd")
        defaults.set(enableSearchWord, forKey: "enableSearchWord")
        defaults.set(openInBrowser, forKey: "openInBrowser")
        defaults.set(vibrationFeedback, forKey: "vibrationFeedback")
        defaults.set(hideLikeMessage, forKey: "hideLikeMessage")

        defaults.set(downloadQuality, forKey: "downloadQuality")
        defaults.set(downloadAudioQuality, forKey: "downloadAudioQuality")
        defaults.set(downloadPathLabel, forKey: "downloadPathLabel")

        defaults.set(Array(skipSegments), forKey: "skipSegments")
        defaults.set(customCDN, forKey: "customCDN")
        defaults.set(skipServer, forKey: "skipServer")
        defaults.set(enableSponsorBlock, forKey: "enableSponsorBlock")

        defaults.set(Array(enabledTabs), forKey: "enabledTabs")
        defaults.set(centerTabs, forKey: "centerTabs")
        defaults.set(dockSize, forKey: "dockSize")
        defaults.set(glassNavBar, forKey: "glassNavBar")
        defaults.set(commentSheet, forKey: "commentSheet")

        defaults.set(http2Enabled, forKey: "http2Enabled")
        defaults.set(retryCount, forKey: "retryCount")
        defaults.set(retryInterval, forKey: "retryInterval")
        defaults.set(proxyHost, forKey: "proxyHost")
        defaults.set(maxCacheSizeMB, forKey: "maxCacheSizeMB")
        defaults.set(autoUpdate, forKey: "autoUpdate")
        defaults.set(silentDownImg, forKey: "silentDownImg")
        defaults.set(enableImgMenu, forKey: "enableImgMenu")
        defaults.set(enableLivePhoto, forKey: "enableLivePhoto")
        defaults.set(slideDismiss, forKey: "slideDismiss")
        defaults.set(showPgcTimeline, forKey: "showPgcTimeline")
        defaults.set(enableQuickFav, forKey: "enableQuickFav")
        defaults.set(enableAI, forKey: "enableAI")
    }

    /// 当前是否启用了液态玻璃材质（用于 Reduce Transparency 回退判断）
    var usesGlassMaterial: Bool {
        glassNavBar && glassStyle != .identity
    }

    func currentGlass() -> Glass {
        glassNavBar ? glassStyle.glass(accent: accent.color) : .identity
    }

    func addSearch(_ keyword: String) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard rememberSearchHistory else {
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

    /// 轻量震动反馈（设置可关闭）
    func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard vibrationFeedback else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}
