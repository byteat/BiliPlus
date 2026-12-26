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
        // 染色玻璃：降低 tint 强度（accent 0.55），避免颜色过艳、对比度过高
        case .tinted: return .regular.tint(accent.opacity(0.55)).interactive(true)
        // 清澈/标准：导航 chrome 走 clearGlassForChrome，这里保留材质本身
        case .regular: return .regular.interactive(true)
        case .clear: return .clear.interactive(true)
        case .identity: return .identity
        }
    }

    /// 导航 chrome（顶部 tabs / 底部 Dock）在四种玻璃样式下的自适应底色。
    /// 清澈玻璃太透 → 补一层系统底色；标准玻璃太白 → 降低底色浓度；
    /// 染色玻璃已由 tint 着色 → 轻微底色；无玻璃 → 系统分组底色 + 描边。
    func chromeFill(isDark: Bool) -> Color {
        switch self {
        // 清澈：最通透，仅少量底色，靠玻璃折射显形
        case .clear:
            return Color(uiColor: .systemBackground).opacity(isDark ? 0.06 : 0.10)
        // 标准：低底色，靠 clear 玻璃折射显形，不再过白
        case .regular:
            return Color(uiColor: .systemBackground).opacity(isDark ? 0.10 : 0.16)
        // 染色：低底色 + 轻微 tint
        case .tinted:
            return Color(uiColor: .systemBackground).opacity(isDark ? 0.08 : 0.12)
        // 无玻璃：系统分组底色 + 描边
        case .identity:
            return Color(uiColor: .secondarySystemGroupedBackground).opacity(isDark ? 0.82 : 0.9)
        }
    }

    /// 导航 chrome 用的玻璃材质：四种样式返回不同的 Glass，保证可见差异与折射效果。
    func chromeGlass(accent: Color) -> Glass {
        switch self {
        // 清澈/标准都用 clear：折射明显、底色由 chromeFill 控制，避免过白
        case .clear: return .clear.interactive(true)
        case .regular: return .clear.interactive(true)
        // 染色：轻微 tint，避免颜色过艳、对比度过高
        case .tinted: return .clear.tint(accent.opacity(0.35)).interactive(true)
        case .identity: return .identity
        }
    }

    /// 无玻璃样式下导航 chrome 也需要描边，保证按钮有外部胶囊轮廓。
    var needsChromeOutline: Bool { self == .identity }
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
    /// 用户自定义壁纸在 App 文稿目录中的文件名（空 = 未设置）
    var customWallpaperPath: String { didSet { save() } }
    /// 自定义壁纸模糊强度 0...1（映射到 0...32pt 高斯模糊）
    var wallpaperBlur: Double { didSet { save() } }
    var cardStyle: VideoCardStyle { didSet { save() } }
    var language: AppLanguage { didSet { save() } }
    var pureBlackTheme: Bool { didSet { save() } }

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
    // 推荐流过滤（参考上游 recommend_settings）
    var recommendTitleKeywords: String { didSet { save() } }
    var recommendMinDurationSec: Int { didSet { save() } }
    var recommendMaxDurationSec: Int { didSet { save() } }
    var recommendMinViews: Int { didSet { save() } }
    /// 分区关键词屏蔽（按视频分区名 tname 匹配）
    var recommendPartitionKeywords: String { didSet { save() } }
    /// 已关注 UP 主豁免全部推荐过滤（需登录）
    var recommendExemptFollowed: Bool { didSet { save() } }
    /// 下拉刷新时保留上一批推荐、把新内容插到顶部并显示「上次看到这里」
    var recommendKeepRefresh: Bool { didSet { save() } }

    // 播放器与播放行为
    var playerMode: PlayerMode { didSet { save() } }
    var autoPlayOnEnter: Bool { didSet { save() } }
    var defaultQuality: Int { didSet { save() } }
    var defaultAudioQuality: String { didSet { save() } }
    var defaultCodec: Int { didSet { save() } }
    var defaultSpeed: Double { didSet { save() } }
    var longPressSpeed: Double { didSet { save() } }
    var autoPlayNext: Bool { didSet { save() } }
    /// 播放器手势：双击快进/快退、左右滑调音量、上下滑调亮度
    var doubleTapSeekEnabled: Bool { didSet { save() } }
    /// 显示高能进度条（看点片段高亮）
    var showViewPoints: Bool { didSet { save() } }
    /// 点击/拖动进度条时显示对应时间点的画面预览（videoshot 缩略图，默认开启）
    var showSeekPreview: Bool { didSet { save() } }
    var swipeVolumeEnabled: Bool { didSet { save() } }
    var swipeBrightnessEnabled: Bool { didSet { save() } }
    var autoSaveDownloadedProgress: Bool { didSet { save() } }
    var rememberPosition: Bool { didSet { save() } }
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
    var danmakuBold: Bool { didSet { save() } }
    /// 弹幕关键词屏蔽（逗号/空格/换行分隔）
    var danmakuBlockKeywords: String { didSet { save() } }
    /// 弹幕正则屏蔽（每行一个正则，非法正则忽略）
    var danmakuBlockRegex: String { didSet { save() } }
    /// 智能云屏蔽等级 0–11：屏蔽 weight 低于该值的弹幕
    var danmakuWeight: Int { didSet { save() } }
    /// 按弹幕类型屏蔽：2 滚动、5 顶部、4 底部、6 彩色、7 高级
    var danmakuBlockTypes: Set<Int> { didSet { save() } }
    /// 从 B 站账号同步的云端屏蔽规则（与本地关键词/正则合并生效）
    var danmakuSyncedRules: [DanmakuFilterRule] { didSet { save() } }

    // 评论
    var replyDefaultSort: String { didSet { save() } }
    var replyShowLocation: Bool { didSet { save() } }
    var replyShowIP: Bool { didSet { save() } }
    var replyFoldLines: Int { didSet { save() } }
    var replyShowImages: Bool { didSet { save() } }
    var replyShowEmote: Bool { didSet { save() } }
    // 评论过滤
    var replyKeywordFilter: String { didSet { save() } }
    var replyAtHideThreshold: Int { didSet { save() } }

    // 动态
    var dynamicCheckInterval: Int { didSet { save() } }
    var dynKeywordFilter: String { didSet { save() } }
    var antiGoodsDyn: Bool { didSet { save() } }
    var showDynActionBar: Bool { didSet { save() } }
    var showDynInteraction: Bool { didSet { save() } }
    var dynFilterTag: String { didSet { save() } }
    /// 动态页默认显示的分段（综合 / 视频 / 追番）
    var dynDefaultKind: String { didSet { save() } }

    // 隐私与搜索
    var incognito: Bool { didSet { save() } }
    var rememberSearchHistory: Bool { didSet { save() } }
    var searchHistory: [String] { didSet { save() } }
    var searchSuggestion: Bool { didSet { save() } }
    var enableHotKey: Bool { didSet { save() } }
    var enableSearchRcmd: Bool { didSet { save() } }
    var enableSearchWord: Bool { didSet { save() } }
    var vibrationFeedback: Bool { didSet { save() } }
    var hideLikeMessage: Bool { didSet { save() } }

    // 下载
    var downloadQuality: String { didSet { save() } }
    var downloadAudioQuality: String { didSet { save() } }
    var downloadPathLabel: String { didSet { save() } }

    // 空降助手 / 视频源
    var skipSegments: Set<String> { didSet { save() } }
    var customCDN: String { didSet { save() } }
    /// CDN 选择模式：auto=使用自动测速结果，manual=使用 selectedCDN
    var cdnMode: String { didSet { save() } }
    /// 手动选择的 CDN 域名
    var selectedCDN: String { didSet { save() } }
    /// 自动测速选出的最快 CDN 域名
    var cdnBestHost: String { didSet { save() } }
    /// 最近一次测速结果（JSON：host -> 毫秒，-1 表示不可达）
    var cdnLatencies: String { didSet { save() } }
    var skipServer: String { didSet { save() } }
    var enableSponsorBlock: Bool { didSet { save() } }

    // 个性与导航
    var enabledTabs: Set<String> { didSet { save() } }
    var glassNavBar: Bool { didSet { save() } }
    /// 详情页卡片玻璃透明度（0.2–1.0，越高越不透明）。用户阶段 6 要求：卡片玻璃、背景图透出、可调。
    var detailCardGlassOpacity: Double { didSet { save() } }
    var commentSheet: Bool { didSet { save() } }

    // 其他
    var retryCount: Int { didSet { save() } }
    var retryInterval: Int { didSet { save() } }
    var proxyHost: String { didSet { save() } }
    var maxCacheSizeMB: Int { didSet { save() } }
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
        accent = AccentTheme(rawValue: string("accent")) ?? .pink
        glassStyle = GlassStyle(rawValue: string("glassStyle")) ?? .regular
        lightWallpaper = WallpaperStyle(rawValue: string("lightWallpaper")) ?? .soft
        darkWallpaper = WallpaperStyle(rawValue: string("darkWallpaper")) ?? .soft
        customWallpaperPath = string("customWallpaperPath")
        wallpaperBlur = double("wallpaperBlur", 0.35)
        cardStyle = VideoCardStyle(rawValue: string("cardStyle")) ?? .double
        language = AppLanguage(rawValue: string("language")) ?? .simplified
        pureBlackTheme = bool("pureBlackTheme", false)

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
        recommendTitleKeywords = string("recommendTitleKeywords")
        recommendMinDurationSec = int("recommendMinDurationSec", 0)
        recommendMaxDurationSec = int("recommendMaxDurationSec", 0)
        recommendMinViews = int("recommendMinViews", 0)
        recommendPartitionKeywords = string("recommendPartitionKeywords")
        recommendExemptFollowed = bool("recommendExemptFollowed", false)
        recommendKeepRefresh = bool("recommendKeepRefresh", true)

        playerMode = PlayerMode(rawValue: string("playerMode")) ?? .mini
        autoPlayOnEnter = bool("autoPlayOnEnter", true)
        defaultQuality = int("defaultQuality", 80)
        defaultAudioQuality = string("defaultAudioQuality").isEmpty ? "highest" : string("defaultAudioQuality")
        defaultCodec = int("defaultCodec", 0)
        defaultSpeed = double("defaultSpeed", 1.0)
        longPressSpeed = double("longPressSpeed", 2.5)
        autoPlayNext = bool("autoPlayNext", true)
        doubleTapSeekEnabled = bool("doubleTapSeekEnabled", true)
        showViewPoints = bool("showViewPoints", true)
        showSeekPreview = bool("showSeekPreview", true)
        swipeVolumeEnabled = bool("swipeVolumeEnabled", true)
        swipeBrightnessEnabled = bool("swipeBrightnessEnabled", true)
        autoSaveDownloadedProgress = bool("autoSaveDownloadedProgress", true)
        rememberPosition = bool("rememberPosition", true)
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
        danmakuBold = bool("danmakuBold", true)
        danmakuBlockKeywords = string("danmakuBlockKeywords")
        danmakuBlockRegex = string("danmakuBlockRegex")
        danmakuWeight = int("danmakuWeight", 0)
        danmakuBlockTypes = Set(defaults.array(forKey: "danmakuBlockTypes") as? [Int] ?? [])
        danmakuSyncedRules = Self.decodeRules(defaults.data(forKey: "danmakuSyncedRules"))

        replyDefaultSort = string("replyDefaultSort").isEmpty ? "hot" : string("replyDefaultSort")
        replyShowLocation = bool("replyShowLocation", true)
        replyShowIP = bool("replyShowIP", true)
        replyFoldLines = int("replyFoldLines", 8)
        replyShowImages = bool("replyShowImages", true)
        replyShowEmote = bool("replyShowEmote", true)
        replyKeywordFilter = string("replyKeywordFilter")
        replyAtHideThreshold = int("replyAtHideThreshold", 0)

        dynamicCheckInterval = int("dynamicCheckInterval", 5)
        dynKeywordFilter = string("dynKeywordFilter")
        antiGoodsDyn = bool("antiGoodsDyn", false)
        showDynActionBar = bool("showDynActionBar", true)
        showDynInteraction = bool("showDynInteraction", true)
        dynFilterTag = string("dynFilterTag").isEmpty ? "all" : string("dynFilterTag")
        let storedDynKind = string("dynDefaultKind")
        dynDefaultKind = ["综合", "视频", "追番"].contains(storedDynKind) ? storedDynKind : "综合"

        incognito = bool("incognito", false)
        rememberSearchHistory = bool("rememberSearchHistory", true)
        searchHistory = store.stringArray(forKey: "searchHistory") ?? ["影视飓风", "iPhone 评测", "原神"]
        searchSuggestion = bool("searchSuggestion", true)
        enableHotKey = bool("enableHotKey", true)
        enableSearchRcmd = bool("enableSearchRcmd", true)
        enableSearchWord = bool("enableSearchWord", true)
        vibrationFeedback = bool("vibrationFeedback", true)
        hideLikeMessage = bool("hideLikeMessage", false)

        downloadQuality = string("downloadQuality").isEmpty ? "720P" : string("downloadQuality")
        downloadAudioQuality = string("downloadAudioQuality").isEmpty ? "highest" : string("downloadAudioQuality")
        downloadPathLabel = string("downloadPathLabel").isEmpty ? "App 文稿 / Downloads" : string("downloadPathLabel")

        skipSegments = Set(store.stringArray(forKey: "skipSegments") ?? [SkipSegment.sponsor.rawValue])
        customCDN = string("customCDN")
        cdnMode = string("cdnMode").isEmpty ? "auto" : string("cdnMode")
        selectedCDN = string("selectedCDN")
        cdnBestHost = string("cdnBestHost")
        cdnLatencies = string("cdnLatencies").isEmpty ? "{}" : string("cdnLatencies")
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
        glassNavBar = bool("glassNavBar", true)
        detailCardGlassOpacity = double("detailCardGlassOpacity", 0.55)
        commentSheet = bool("commentSheet", false)

        retryCount = int("retryCount", 2)
        retryInterval = int("retryInterval", 1)
        proxyHost = string("proxyHost")
        maxCacheSizeMB = int("maxCacheSizeMB", 512)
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
        // 恢复备份时正在批量重载属性：逐个赋值的 didSet 若立即 save() 会把尚未重载的旧内存值写回，必须跳过
        if isReloading { return }
        defaults.set(appearance.rawValue, forKey: "appearance")
        defaults.set(accent.rawValue, forKey: "accent")
        defaults.set(glassStyle.rawValue, forKey: "glassStyle")
        defaults.set(lightWallpaper.rawValue, forKey: "lightWallpaper")
        defaults.set(darkWallpaper.rawValue, forKey: "darkWallpaper")
        defaults.set(customWallpaperPath, forKey: "customWallpaperPath")
        defaults.set(wallpaperBlur, forKey: "wallpaperBlur")
        defaults.set(cardStyle.rawValue, forKey: "cardStyle")
        defaults.set(language.rawValue, forKey: "language")
        defaults.set(pureBlackTheme, forKey: "pureBlackTheme")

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
        defaults.set(recommendTitleKeywords, forKey: "recommendTitleKeywords")
        defaults.set(recommendMinDurationSec, forKey: "recommendMinDurationSec")
        defaults.set(recommendMaxDurationSec, forKey: "recommendMaxDurationSec")
        defaults.set(recommendMinViews, forKey: "recommendMinViews")
        defaults.set(recommendPartitionKeywords, forKey: "recommendPartitionKeywords")
        defaults.set(recommendExemptFollowed, forKey: "recommendExemptFollowed")
        defaults.set(recommendKeepRefresh, forKey: "recommendKeepRefresh")

        defaults.set(playerMode.rawValue, forKey: "playerMode")
        defaults.set(autoPlayOnEnter, forKey: "autoPlayOnEnter")
        defaults.set(defaultQuality, forKey: "defaultQuality")
        defaults.set(defaultAudioQuality, forKey: "defaultAudioQuality")
        defaults.set(defaultCodec, forKey: "defaultCodec")
        defaults.set(defaultSpeed, forKey: "defaultSpeed")
        defaults.set(longPressSpeed, forKey: "longPressSpeed")
        defaults.set(autoPlayNext, forKey: "autoPlayNext")
        defaults.set(doubleTapSeekEnabled, forKey: "doubleTapSeekEnabled")
        defaults.set(showViewPoints, forKey: "showViewPoints")
        defaults.set(showSeekPreview, forKey: "showSeekPreview")
        defaults.set(swipeVolumeEnabled, forKey: "swipeVolumeEnabled")
        defaults.set(swipeBrightnessEnabled, forKey: "swipeBrightnessEnabled")
        defaults.set(autoSaveDownloadedProgress, forKey: "autoSaveDownloadedProgress")
        defaults.set(rememberPosition, forKey: "rememberPosition")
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
        defaults.set(danmakuBold, forKey: "danmakuBold")
        defaults.set(danmakuBlockKeywords, forKey: "danmakuBlockKeywords")
        defaults.set(danmakuBlockRegex, forKey: "danmakuBlockRegex")
        defaults.set(danmakuWeight, forKey: "danmakuWeight")
        defaults.set(Array(danmakuBlockTypes), forKey: "danmakuBlockTypes")
        defaults.set(Self.encodeRules(danmakuSyncedRules), forKey: "danmakuSyncedRules")

        defaults.set(replyDefaultSort, forKey: "replyDefaultSort")
        defaults.set(replyShowLocation, forKey: "replyShowLocation")
        defaults.set(replyShowIP, forKey: "replyShowIP")
        defaults.set(replyFoldLines, forKey: "replyFoldLines")
        defaults.set(replyKeywordFilter, forKey: "replyKeywordFilter")
        defaults.set(replyAtHideThreshold, forKey: "replyAtHideThreshold")
        defaults.set(replyShowImages, forKey: "replyShowImages")
        defaults.set(replyShowEmote, forKey: "replyShowEmote")

        defaults.set(dynamicCheckInterval, forKey: "dynamicCheckInterval")
        defaults.set(dynKeywordFilter, forKey: "dynKeywordFilter")
        defaults.set(antiGoodsDyn, forKey: "antiGoodsDyn")
        defaults.set(showDynActionBar, forKey: "showDynActionBar")
        defaults.set(showDynInteraction, forKey: "showDynInteraction")
        defaults.set(dynFilterTag, forKey: "dynFilterTag")
        defaults.set(dynDefaultKind, forKey: "dynDefaultKind")

        defaults.set(incognito, forKey: "incognito")
        defaults.set(rememberSearchHistory, forKey: "rememberSearchHistory")
        defaults.set(searchHistory, forKey: "searchHistory")
        defaults.set(searchSuggestion, forKey: "searchSuggestion")
        defaults.set(enableHotKey, forKey: "enableHotKey")
        defaults.set(enableSearchRcmd, forKey: "enableSearchRcmd")
        defaults.set(enableSearchWord, forKey: "enableSearchWord")
        defaults.set(vibrationFeedback, forKey: "vibrationFeedback")
        defaults.set(hideLikeMessage, forKey: "hideLikeMessage")

        defaults.set(downloadQuality, forKey: "downloadQuality")
        defaults.set(downloadAudioQuality, forKey: "downloadAudioQuality")
        defaults.set(downloadPathLabel, forKey: "downloadPathLabel")

        defaults.set(Array(skipSegments), forKey: "skipSegments")
        defaults.set(customCDN, forKey: "customCDN")
        defaults.set(cdnMode, forKey: "cdnMode")
        defaults.set(selectedCDN, forKey: "selectedCDN")
        defaults.set(cdnBestHost, forKey: "cdnBestHost")
        defaults.set(cdnLatencies, forKey: "cdnLatencies")
        defaults.set(skipServer, forKey: "skipServer")
        defaults.set(enableSponsorBlock, forKey: "enableSponsorBlock")

        defaults.set(Array(enabledTabs), forKey: "enabledTabs")
        defaults.set(glassNavBar, forKey: "glassNavBar")
        defaults.set(detailCardGlassOpacity, forKey: "detailCardGlassOpacity")
        defaults.set(commentSheet, forKey: "commentSheet")

        defaults.set(retryCount, forKey: "retryCount")
        defaults.set(retryInterval, forKey: "retryInterval")
        defaults.set(proxyHost, forKey: "proxyHost")
        defaults.set(maxCacheSizeMB, forKey: "maxCacheSizeMB")
        defaults.set(enableQuickFav, forKey: "enableQuickFav")
        defaults.set(enableAI, forKey: "enableAI")
    }

    /// 备份包含的设置键（与 save() 写入的键一一对应；不包含凭证、下载任务、播放记录）
    static let backupKeys: [String] = [
        "appearance", "accent", "glassStyle", "lightWallpaper", "darkWallpaper", "customWallpaperPath", "wallpaperBlur", "cardStyle", "language", "pureBlackTheme",
        "showUploaderName", "showFollowStatus", "showVideoStat", "showDanmakuCount", "showViewCount",
        "homeDefaultTab", "homeFeedOrder", "homeFeedDisabled", "recommendSource", "showLiveOnHome", "refreshOnLaunch",
        "recommendTitleKeywords", "recommendMinDurationSec", "recommendMaxDurationSec", "recommendMinViews",
        "recommendPartitionKeywords", "recommendExemptFollowed", "recommendKeepRefresh",
        "playerMode", "autoPlayOnEnter", "defaultQuality", "defaultAudioQuality", "defaultCodec", "defaultSpeed", "longPressSpeed",
        "autoPlayNext", "doubleTapSeekEnabled", "showViewPoints", "showSeekPreview", "swipeVolumeEnabled", "swipeBrightnessEnabled", "autoSaveDownloadedProgress", "rememberPosition", "subtitleEnabled", "subtitleSize", "defaultLaunchTab",
        "userProfileDefaultTab", "darkPlayer",
        "danmakuEnabled", "danmakuTapEnabled", "danmakuFontSize", "danmakuOpacity", "danmakuSpeed", "danmakuLineHeight",
        "danmakuArea", "danmakuColorHex", "danmakuMerge", "danmakuBold", "danmakuBlockKeywords", "danmakuBlockRegex",
        "replyDefaultSort", "replyShowLocation", "replyShowIP", "replyFoldLines", "replyKeywordFilter", "replyAtHideThreshold",
        "replyShowImages", "replyShowEmote",
        "dynamicCheckInterval", "dynKeywordFilter", "antiGoodsDyn", "showDynActionBar", "showDynInteraction", "dynFilterTag", "dynDefaultKind",
        "incognito", "rememberSearchHistory", "searchHistory", "searchSuggestion", "enableHotKey", "enableSearchRcmd",
        "enableSearchWord", "vibrationFeedback", "hideLikeMessage",
        "downloadQuality", "downloadAudioQuality", "downloadPathLabel",
        "skipSegments", "customCDN", "cdnMode", "selectedCDN", "cdnBestHost", "cdnLatencies", "skipServer", "enableSponsorBlock",
        "enabledTabs", "glassNavBar", "detailCardGlassOpacity", "commentSheet",
        "retryCount", "retryInterval", "proxyHost", "maxCacheSizeMB", "enableQuickFav", "enableAI"
    ]

    /// 导出设置备份（JSON，格式 biliplus.settings.v1）。只含设置键，不含登录凭证/下载任务/播放记录。
    func exportSettingsBackup() -> Data? {
        // 先把内存中的全部设置写入 UserDefaults（新安装时部分键只有内存默认值），保证全部设置项都能导出
        save()
        var dict: [String: Any] = [:]
        for key in Self.backupKeys {
            if let value = defaults.object(forKey: key) { dict[key] = value }
        }
        let payload: [String: Any] = [
            "format": WebDAVClient.backupFormat,
            "exportedAt": ISO8601DateFormatter().string(from: Date()),
            "settings": dict,
        ]
        return try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
    }

    /// 从备份恢复设置：只应用白名单内、类型合法的键，忽略其它未知字段；应用后立即重载内存中的设置。
    @discardableResult
    func importSettingsBackup(_ data: Data) throws -> Int {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let format = root["format"] as? String, format == WebDAVClient.backupFormat,
              let settings = root["settings"] as? [String: Any] else {
            throw SettingsBackupError.invalidFormat
        }
        return applySettingsBackupDictionary(settings)
    }

    /// 应用备份中的设置字典（仅白名单键、仅 String/Number/Array 类型），立即重载内存状态。
    /// 供旧版设置备份与新版完整备份（含账号）共用；不接收/写入账号凭据。
    @discardableResult
    func applySettingsBackupDictionary(_ settings: [String: Any]) -> Int {
        var applied = 0
        let allowed = Set(Self.backupKeys)
        for (key, value) in settings where allowed.contains(key) {
            if value is String || value is NSNumber || value is [Any] {
                defaults.set(value, forKey: key)
                applied += 1
            }
        }
        reloadFromStore()
        NSLog("%@", "[Backup] settings imported keys=\(applied)")
        return applied
    }

    @ObservationIgnored private var isReloading = false

    // MARK: - 自定义壁纸

    /// 保存用户选择的壁纸：最长边压到 2400px，JPEG 写入 App 文稿目录，避免 UserDefaults 膨胀。
    @MainActor
    func saveCustomWallpaper(_ image: UIImage) {
        let maxSide: CGFloat = 2400
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let target = CGSize(width: max(image.size.width * scale, 1), height: max(image.size.height * scale, 1))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        guard let data = resized.jpegData(compressionQuality: 0.9) else { return }
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("custom-wallpaper.jpg")
        do {
            try data.write(to: url, options: .atomic)
            customWallpaperPath = url.lastPathComponent
            NSLog("%@", "[Wallpaper] saved bytes=\(data.count) size=\(Int(target.width))x\(Int(target.height))")
        } catch {
            NSLog("%@", "[Wallpaper] save failed: \(error.localizedDescription)")
        }
    }

    @MainActor
    func removeCustomWallpaper() {
        if !customWallpaperPath.isEmpty {
            let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent(customWallpaperPath)
            try? FileManager.default.removeItem(at: url)
        }
        customWallpaperPath = ""
    }

    /// 自定义壁纸完整路径；未设置或文件不存在返回 nil。
    var customWallpaperURL: URL? {
        guard !customWallpaperPath.isEmpty else { return nil }
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(customWallpaperPath)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// 从 UserDefaults 重新载入全部设置（恢复备份后调用，使内存中的 @Observable 属性立即生效）。
    func reloadFromStore() {
        isReloading = true
        defer {
            isReloading = false
            save()
        }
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
        accent = AccentTheme(rawValue: string("accent")) ?? .pink
        glassStyle = GlassStyle(rawValue: string("glassStyle")) ?? .regular
        lightWallpaper = WallpaperStyle(rawValue: string("lightWallpaper")) ?? .soft
        darkWallpaper = WallpaperStyle(rawValue: string("darkWallpaper")) ?? .soft
        customWallpaperPath = string("customWallpaperPath")
        wallpaperBlur = double("wallpaperBlur", 0.35)
        cardStyle = VideoCardStyle(rawValue: string("cardStyle")) ?? .double
        language = AppLanguage(rawValue: string("language")) ?? .simplified
        pureBlackTheme = bool("pureBlackTheme", false)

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
        recommendTitleKeywords = string("recommendTitleKeywords")
        recommendMinDurationSec = int("recommendMinDurationSec", 0)
        recommendMaxDurationSec = int("recommendMaxDurationSec", 0)
        recommendMinViews = int("recommendMinViews", 0)
        recommendPartitionKeywords = string("recommendPartitionKeywords")
        recommendExemptFollowed = bool("recommendExemptFollowed", false)
        recommendKeepRefresh = bool("recommendKeepRefresh", true)

        playerMode = PlayerMode(rawValue: string("playerMode")) ?? .mini
        autoPlayOnEnter = bool("autoPlayOnEnter", true)
        defaultQuality = int("defaultQuality", 80)
        defaultAudioQuality = string("defaultAudioQuality").isEmpty ? "highest" : string("defaultAudioQuality")
        defaultCodec = int("defaultCodec", 0)
        defaultSpeed = double("defaultSpeed", 1.0)
        longPressSpeed = double("longPressSpeed", 2.5)
        autoPlayNext = bool("autoPlayNext", true)
        doubleTapSeekEnabled = bool("doubleTapSeekEnabled", true)
        showViewPoints = bool("showViewPoints", true)
        showSeekPreview = bool("showSeekPreview", true)
        swipeVolumeEnabled = bool("swipeVolumeEnabled", true)
        swipeBrightnessEnabled = bool("swipeBrightnessEnabled", true)
        autoSaveDownloadedProgress = bool("autoSaveDownloadedProgress", true)
        rememberPosition = bool("rememberPosition", true)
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
        danmakuBold = bool("danmakuBold", true)
        danmakuBlockKeywords = string("danmakuBlockKeywords")
        danmakuBlockRegex = string("danmakuBlockRegex")
        danmakuWeight = int("danmakuWeight", 0)
        danmakuBlockTypes = Set(defaults.array(forKey: "danmakuBlockTypes") as? [Int] ?? [])
        danmakuSyncedRules = Self.decodeRules(defaults.data(forKey: "danmakuSyncedRules"))

        replyDefaultSort = string("replyDefaultSort").isEmpty ? "hot" : string("replyDefaultSort")
        replyShowLocation = bool("replyShowLocation", true)
        replyShowIP = bool("replyShowIP", true)
        replyFoldLines = int("replyFoldLines", 8)
        replyShowImages = bool("replyShowImages", true)
        replyShowEmote = bool("replyShowEmote", true)
        replyKeywordFilter = string("replyKeywordFilter")
        replyAtHideThreshold = int("replyAtHideThreshold", 0)

        dynamicCheckInterval = int("dynamicCheckInterval", 5)
        dynKeywordFilter = string("dynKeywordFilter")
        antiGoodsDyn = bool("antiGoodsDyn", false)
        showDynActionBar = bool("showDynActionBar", true)
        showDynInteraction = bool("showDynInteraction", true)
        dynFilterTag = string("dynFilterTag").isEmpty ? "all" : string("dynFilterTag")
        let storedDynKind = string("dynDefaultKind")
        dynDefaultKind = ["综合", "视频", "追番"].contains(storedDynKind) ? storedDynKind : "综合"

        incognito = bool("incognito", false)
        rememberSearchHistory = bool("rememberSearchHistory", true)
        searchHistory = store.stringArray(forKey: "searchHistory") ?? ["影视飓风", "iPhone 评测", "原神"]
        searchSuggestion = bool("searchSuggestion", true)
        enableHotKey = bool("enableHotKey", true)
        enableSearchRcmd = bool("enableSearchRcmd", true)
        enableSearchWord = bool("enableSearchWord", true)
        vibrationFeedback = bool("vibrationFeedback", true)
        hideLikeMessage = bool("hideLikeMessage", false)

        downloadQuality = string("downloadQuality").isEmpty ? "720P" : string("downloadQuality")
        downloadAudioQuality = string("downloadAudioQuality").isEmpty ? "highest" : string("downloadAudioQuality")
        downloadPathLabel = string("downloadPathLabel").isEmpty ? "App 文稿 / Downloads" : string("downloadPathLabel")

        skipSegments = Set(store.stringArray(forKey: "skipSegments") ?? [SkipSegment.sponsor.rawValue])
        customCDN = string("customCDN")
        cdnMode = string("cdnMode").isEmpty ? "auto" : string("cdnMode")
        selectedCDN = string("selectedCDN")
        cdnBestHost = string("cdnBestHost")
        cdnLatencies = string("cdnLatencies").isEmpty ? "{}" : string("cdnLatencies")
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
        glassNavBar = bool("glassNavBar", true)
        detailCardGlassOpacity = double("detailCardGlassOpacity", 0.55)
        commentSheet = bool("commentSheet", false)

        retryCount = int("retryCount", 2)
        retryInterval = int("retryInterval", 1)
        proxyHost = string("proxyHost")
        maxCacheSizeMB = int("maxCacheSizeMB", 512)
        enableQuickFav = bool("enableQuickFav", false)
        enableAI = bool("enableAI", false)
    }

    /// 当前是否启用了液态玻璃材质（用于 Reduce Transparency 回退判断）
    var usesGlassMaterial: Bool {
        glassNavBar && glassStyle != .identity
    }

    func currentGlass() -> Glass {
        glassNavBar ? glassStyle.glass(accent: accent.color) : .identity
    }

    private static func encodeRules(_ rules: [DanmakuFilterRule]) -> Data? {
        try? JSONEncoder().encode(rules)
    }

    private static func decodeRules(_ data: Data?) -> [DanmakuFilterRule] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([DanmakuFilterRule].self, from: data)) ?? []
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
