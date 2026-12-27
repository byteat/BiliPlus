import SwiftUI

/// 动态页本次启动周期内的会话缓存。
/// 点击底部 Dock 切回动态页不重新请求；只有主动下拉刷新（或点击「有新动态」提示）才重新拉取。
@MainActor
@Observable
final class DynamicFeedStore {
    static let shared = DynamicFeedStore()

    var items: [DynamicItem] = []
    /// items 内容版本号：用于视图侧缓存过滤结果，避免每次 body 重算整份筛选
    var itemsVersion = 0
    var nextOffset = ""
    var hasMore = false
    var isLoading = false
    var isLoadingMore = false
    var loadFailed = false
    /// 本次启动周期内是否已经加载过首页动态
    var loaded = false
    /// 追番分段当前周期没有可展示动态时，兜底使用「已订阅番剧/影视的最近更新」
    var bangumiFallback: [FollowedBangumiUpdate] = []
    var bangumiFallbackLoaded = false
    var isLoadingBangumiFallback = false

    private var accountMid = 0

    private init() {}

    /// 账号切换或退出登录时清空会话缓存
    func resetIfAccountChanged(mid: Int) {
        guard accountMid != mid else { return }
        accountMid = mid
        items.removeAll()
        itemsVersion += 1
        nextOffset = ""
        hasMore = false
        loaded = false
        loadFailed = false
        isLoading = false
        isLoadingMore = false
        bangumiFallback = []
        bangumiFallbackLoaded = false
        isLoadingBangumiFallback = false
    }

    /// 追番分段没有动态更新时，拉取已订阅番剧/影视的最近更新作为兜底（每账号会话只拉一次）
    func loadBangumiFallbackIfNeeded() async {
        guard !bangumiFallbackLoaded, !isLoadingBangumiFallback else { return }
        isLoadingBangumiFallback = true
        defer { isLoadingBangumiFallback = false }
        let items = await BiliService.shared.followedBangumiUpdates()
        bangumiFallback = items
        bangumiFallbackLoaded = true
        NSLog("%@", "[FollowPGC] fallback loaded count=\(items.count)")
    }

    /// 仅在尚未加载时请求首页；切 tab 重复调用直接返回
    func loadIfNeeded() async {
        guard !loaded, items.isEmpty, !isLoading else {
            NSLog("%@", "[DynamicFeed] skip loadIfNeeded loaded=\(loaded) items=\(items.count)")
            return
        }
        await load(reset: true, markSeen: false)
    }

    /// 刷新最新动态：下拉刷新、点击提示、进入动态页、切换综合/视频/追番都走这里，
    /// 重新拉取首页并把最新动态 ID 记为已读基线，同时立即撤掉「有新动态」提示。
    func refresh() async {
        guard !isLoading else {
            NSLog("%@", "[DynamicFeed] refresh skipped: already loading")
            return
        }
        AccountStore.shared.hasNewDynamics = false
        NSLog("%@", "[DynamicFeed] refresh triggered")
        await load(reset: true, markSeen: true)
    }

    @MainActor
    func load(reset: Bool, markSeen: Bool = false) async {
        if reset {
            isLoading = true
            nextOffset = ""
            hasMore = false
        } else {
            guard !isLoadingMore, hasMore, !nextOffset.isEmpty else { return }
            isLoadingMore = true
        }
        defer {
            isLoading = false
            isLoadingMore = false
        }

        // 仅 UI 测试探针：未登录时用本地示例动态验证卡片操作栏布局（不写入任何真实数据）
        // --inject-long-author-name 允许在已登录模拟器上用虚构数据复现长昵称布局，不接触真实账号
        let args = ProcessInfo.processInfo.arguments
        if (!AccountStore.shared.isSignedIn && (args.contains("--demo-dynamics") || DemoData.isScreenshotDemoMode))
            || args.contains("--inject-long-author-name") {
            if reset {
                items = DemoData.isScreenshotDemoMode ? DemoData.screenshotDynamics : DemoData.dynamics
                itemsVersion += 1
            }
            #if DEBUG
            // UI 测试探针：注入虚构长昵称与 mid，验证关注胶囊不被挤压成竖排（不写入真实数据）
            if args.contains("--inject-long-author-name") {
                items = items.enumerated().map { index, item in
                    var copy = item
                    copy.authorMid = 9000001 + index
                    if index == 1 { copy.author = "示例UP主·名字很长很长很长很长官方账号" }
                    return copy
                }
            }
            #endif
            loadFailed = false
            hasMore = false
            loaded = true
            AccountStore.shared.unseenDynamicVideoCount = 0
            return
        }

        let page = await BiliService.shared.dynamicsFeed(offset: reset ? "" : nextOffset)
        loadFailed = page.failed
        if reset {
            items = page.items
            itemsVersion += 1
            if markSeen, let topID = page.items.first?.id {
                AccountStore.shared.markDynamicsSeen(topID: topID)
            }
        } else {
            let existing = Set(items.map(\.id))
            let fresh = page.items.filter { !existing.contains($0.id) }
            if !fresh.isEmpty {
                items.append(contentsOf: fresh)
                itemsVersion += 1
            }
        }
        nextOffset = page.offset
        hasMore = page.hasMore && !page.offset.isEmpty
        if !page.failed { loaded = true }
        // 动态流变化时同步 Dock「动态」角标（当前未看视频数量）；
        // 此方法只在用户位于动态页（加载/刷新/翻页）时调用，当前加载到的视频即视为已看，角标随即消退。
        AccountStore.shared.updateDynamicVideos(items)
        AccountStore.shared.markDynamicVideosSeen()
        NSLog("%@", "[DynamicFeed] load reset=\(reset) fetched=\(page.items.count) total=\(items.count) hasMore=\(hasMore) failed=\(page.failed)")
    }

    /// 快滑到底时由列表预取触发；重复调用由 isLoadingMore 拦截
    func loadMore() async {
        guard !isLoading, !isLoadingMore, hasMore, !nextOffset.isEmpty else { return }
        await load(reset: false)
    }
}
