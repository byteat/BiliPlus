import SwiftUI

extension Notification.Name {
    /// 完整备份恢复完成并同步内存账号态后发出，供「我的」等页即时刷新登录态与预览
    static let biliPlusBackupDidRestore = Notification.Name("biliPlusBackupDidRestore")
}

@MainActor
@Observable
final class AccountStore {
    static let shared = AccountStore()

    var profile: AccountProfile = .guest
    var history: [HistoryEntry] = []
    /// 已保存的账号列表（钥匙串中按账号分键）
    var savedAccounts: [BiliCredential] = CredentialStore.accounts
    /// 未读角标：消息中心（回复/@/赞/系统 + 私信会话未读）与动态新内容标记
    var messageUnread = 0
    var hasNewDynamics = false
    /// Dock「动态」角标：当前动态流里尚未看过的视频数量（按 bvid 去重，排除历史已看）
    var unseenDynamicVideoCount = 0
    private var dynamicVideoIDs: [String] = []
    /// 已进入动态页看过的视频 bvid（用于 Dock 角标清除；只对当前动态流里的候选项生效）
    private var seenDynamicVideoIDs: Set<String> = []
    private let lastSeenDynamicKey = "biliplus.lastSeenDynamicTopID"
    private let seenDynamicVideosKey = "biliplus.seenDynamicVideoIDs"
    /// 本次运行内已确认标记已读的私信会话：talkerID -> 已读时该会话最后一条消息的时间戳。
    /// ack 成功后服务端 unread_count 可能短暂滞后，本地据此立即把该会话未读清零；之后若有新消息（at_time 更大）仍照常显示未读。
    private var locallyReadIM: [Int: Int] = [:]

    /// 历史记录游标分页状态（`/x/web-interface/history/cursor`）
    var historyHasMore = false
    var isLoadingMoreHistory = false
    var isRefreshingHistory = false
    private var historyMax = 0
    private var historyViewAt = 0

    private let profileKey = "biliplus.profile"

    var isSignedIn: Bool { CredentialStore.current != nil }

    private init() {
        if let saved = UserDefaults.standard.stringArray(forKey: seenDynamicVideosKey) {
            seenDynamicVideoIDs = Set(saved)
        }
        if let credential = CredentialStore.current {
            if let data = UserDefaults.standard.data(forKey: profileKey),
               let cached = try? JSONDecoder().decode(AccountProfile.self, from: data),
               cached.mid == credential.mid {
                profile = cached
            } else {
                profile = AccountProfile(
                    mid: credential.mid,
                    name: credential.name.isEmpty ? "B 站用户" : credential.name,
                    avatar: "",
                    level: 0, coins: 0, followers: 0, following: 0
                )
            }
        }
    }

    /// 扫码登录成功后保存 Cookie，并拉取真实账号资料与历史。
    func signIn(cookie: String) async -> Bool {
        var values: [String: String] = [:]
        for pair in cookie.split(separator: ";") {
            let trimmed = pair.trimmingCharacters(in: .whitespaces)
            guard let index = trimmed.firstIndex(of: "=") else { continue }
            let key = String(trimmed[..<index])
            let value = String(trimmed[trimmed.index(after: index)...])
            values[key] = value
        }
        guard let sessdata = values["SESSDATA"], !sessdata.isEmpty,
              let csrf = values["bili_jct"], !csrf.isEmpty,
              let midString = values["DedeUserID"],
              let mid = Int(midString)
        else { return false }

        let credential = BiliCredential(
            sessdata: sessdata,
            biliJCT: csrf,
            mid: mid,
            name: "",
            dedeUserIDCkMd5: values["DedeUserID__ckMd5"],
            sid: values["sid"]
        )
        // 写入失败不得假装已登录：不继续刷新资料/历史/未读，直接返回 false 由登录页提示
        guard CredentialStore.save(credential) else {
            savedAccounts = CredentialStore.accounts
            return false
        }
        savedAccounts = CredentialStore.accounts
        await refreshProfile()
        await refreshHistory()
        await refreshUnreadCounts()
        return true
    }

    /// 切换已保存的账号并刷新资料、历史、未读角标
    @discardableResult
    func switchAccount(mid: Int) async -> Bool {
        guard CredentialStore.switchTo(mid: mid), let credential = CredentialStore.current else { return false }
        savedAccounts = CredentialStore.accounts
        if let data = UserDefaults.standard.data(forKey: profileKey),
           let cached = try? JSONDecoder().decode(AccountProfile.self, from: data),
           cached.mid == credential.mid {
            profile = cached
        } else {
            profile = AccountProfile(
                mid: credential.mid,
                name: credential.name.isEmpty ? "B 站用户" : credential.name,
                avatar: "", level: 0, coins: 0, followers: 0, following: 0
            )
        }
        history.removeAll()
        historyHasMore = false
        historyMax = 0
        historyViewAt = 0
        dynamicVideoIDs = []
        seenDynamicVideoIDs = []
        UserDefaults.standard.removeObject(forKey: seenDynamicVideosKey)
        unseenDynamicVideoCount = 0
        hasNewDynamics = false
        SearchCache.clear()
        locallyReadIM.removeAll()
        await refreshProfile()
        await refreshHistory()
        await refreshUnreadCounts()
        return true
    }

    /// 完整备份恢复后同步内存态：账号列表、激活账号资料、历史与未读角标。
    /// 凭据已由 CredentialStore.restoreBackup 写回钥匙串；此处不重复写钥匙串。
    func reloadAfterRestore() async {
        savedAccounts = CredentialStore.accounts
        history.removeAll()
        historyHasMore = false
        historyMax = 0
        historyViewAt = 0
        dynamicVideoIDs = []
        seenDynamicVideoIDs = []
        UserDefaults.standard.removeObject(forKey: seenDynamicVideosKey)
        unseenDynamicVideoCount = 0
        hasNewDynamics = false
        messageUnread = 0
        SearchCache.clear()
        locallyReadIM.removeAll()
        guard let credential = CredentialStore.current else {
            profile = .guest
            return
        }
        if let data = UserDefaults.standard.data(forKey: profileKey),
           let cached = try? JSONDecoder().decode(AccountProfile.self, from: data),
           cached.mid == credential.mid {
            profile = cached
        } else {
            profile = AccountProfile(
                mid: credential.mid,
                name: credential.name.isEmpty ? "B 站用户" : credential.name,
                avatar: "", level: 0, coins: 0, followers: 0, following: 0
            )
        }
        await refreshProfile()
        await refreshHistory()
        await refreshUnreadCounts()
    }

    func refreshProfile() async {
        guard isSignedIn else { return }
        if let fresh = await BiliService.shared.fetchProfile() {
            profile = fresh
            if let data = try? JSONEncoder().encode(fresh) {
                UserDefaults.standard.set(data, forKey: profileKey)
            }
            if var credential = CredentialStore.current, credential.name != fresh.name {
                credential.name = fresh.name
                if !CredentialStore.save(credential) {
                    NSLog("%@", "[Keychain] refreshProfile name update save failed for mid=\(credential.mid); keeping cached profile name")
                }
            }
        }
    }

    func refreshHistory() async {
        guard isSignedIn else { return }
        isRefreshingHistory = true
        defer { isRefreshingHistory = false }
        let page = await BiliService.shared.historyPage(max: 0, viewAt: 0)
        historyMax = page.max
        historyViewAt = page.viewAt
        historyHasMore = page.hasMore
        guard !page.entries.isEmpty else {
            historyHasMore = false
            return
        }
        let remoteIDs = Set(page.entries.map(\.id))
        let localOnly = history.filter { !remoteIDs.contains($0.id) }
        history = page.entries + localOnly
        recomputeUnseenDynamicVideoCount()
    }

    /// 刷新未读角标：消息中心未读数（`/x/msgfeed/unread`）+ 私信会话未读之和。
    func refreshUnreadCounts() async {
        guard isSignedIn else {
            messageUnread = 0
            hasNewDynamics = false
            unseenDynamicVideoCount = 0
            dynamicVideoIDs = []
            return
        }
        let feed = await BiliService.shared.msgFeedUnread()
        let sessions = await BiliService.shared.imSessions()
        let imUnread = sessions.reduce(0) { $0 + effectiveIMUnread(talkerID: $1.talkerID, timestamp: $1.timestamp, unread: $1.unread) }
        let likeCount = SettingsStore.shared.hideLikeMessage ? 0 : feed.like
        messageUnread = max(0, feed.reply + feed.at + likeCount + feed.sysMsg) + imUnread
        NSLog("%@", "[Badge] messageUnread=\(messageUnread) reply=\(feed.reply) at=\(feed.at) like=\(likeCount) sys=\(feed.sysMsg) im=\(imUnread)")
    }

    /// 记录某会话已读（ack 成功时调用）。
    func markIMSessionRead(talkerID: Int, upToTimestamp timestamp: Int) {
        guard talkerID > 0 else { return }
        locallyReadIM[talkerID] = max(locallyReadIM[talkerID] ?? 0, timestamp)
    }

    /// 会话有效未读数：若本地已确认读到该会话最新一条（at_time 不晚于已读时间），直接返回 0。
    func effectiveIMUnread(talkerID: Int, timestamp: Int, unread: Int) -> Int {
        if let acked = locallyReadIM[talkerID], timestamp <= acked { return 0 }
        return max(unread, 0)
    }

    /// 从一批动态里收集视频 bvid（含转发原动态里的视频），按出现顺序去重。
    private func videoIDs(in items: [DynamicItem]) -> [String] {
        var result: [String] = []
        var seen = Set<String>()
        for item in items {
            var candidates: [Video] = []
            if let video = item.video { candidates.append(video) }
            if let originVideo = item.origin?.video { candidates.append(originVideo) }
            for video in candidates where seen.insert(video.id).inserted {
                result.append(video.id)
            }
        }
        return result
    }

    /// 用动态流当前已加载的视频刷新「未看视频」候选集合，并重算数量。
    func updateDynamicVideos(_ items: [DynamicItem]) {
        dynamicVideoIDs = videoIDs(in: items)
        // 已看集合只保留仍在当前动态流里的 bvid，避免历史 ID 无限增长
        let current = Set(dynamicVideoIDs)
        let pruned = seenDynamicVideoIDs.intersection(current)
        if pruned != seenDynamicVideoIDs {
            seenDynamicVideoIDs = pruned
            UserDefaults.standard.set(Array(pruned), forKey: seenDynamicVideosKey)
        }
        recomputeUnseenDynamicVideoCount()
    }

    /// 用户进入动态页 / 刷新动态后调用：当前动态流里的视频记为已看，Dock 动态角标清零。
    func markDynamicVideosSeen() {
        guard !dynamicVideoIDs.isEmpty else {
            if unseenDynamicVideoCount != 0 { unseenDynamicVideoCount = 0 }
            return
        }
        let before = seenDynamicVideoIDs
        seenDynamicVideoIDs.formUnion(dynamicVideoIDs)
        if before != seenDynamicVideoIDs {
            UserDefaults.standard.set(Array(seenDynamicVideoIDs), forKey: seenDynamicVideosKey)
        }
        recomputeUnseenDynamicVideoCount()
    }

    /// 重算动态 Dock 角标：动态流里出现且不在观看历史中的视频数量（部分观看/看完都记入历史）。
    func recomputeUnseenDynamicVideoCount() {
        guard isSignedIn else {
            unseenDynamicVideoCount = 0
            return
        }
        let watched = Set(history.map(\.id))
        let count = dynamicVideoIDs.filter {
            !watched.contains($0) && !PlaybackProgressStore.hasRecord(forID: $0) && !seenDynamicVideoIDs.contains($0)
        }.count
        if unseenDynamicVideoCount != count {
            unseenDynamicVideoCount = count
            NSLog("%@", "[Badge] dynamic unseen videos=\(count) candidates=\(dynamicVideoIDs.count) watchedHistory=\(watched.count) seen=\(seenDynamicVideoIDs.count)")
        }
    }

    /// 轮询关注动态首页：① 底栏「动态」角标显示当前未看视频数量；
    /// ② 仍保留「有新动态」标记供动态页顶部提示（按首条动态 ID 变化判断）。
    func refreshDynamicBadge() async {
        guard isSignedIn else {
            hasNewDynamics = false
            unseenDynamicVideoCount = 0
            dynamicVideoIDs = []
            return
        }
        let page = await BiliService.shared.dynamicsFeed(offset: "")
        guard !page.failed, !page.items.isEmpty else { return }
        updateDynamicVideos(page.items)
        guard SettingsStore.shared.dynamicCheckInterval > 0 else {
            hasNewDynamics = false
            return
        }
        guard let top = page.items.first?.id, !top.isEmpty else { return }
        let seen = UserDefaults.standard.string(forKey: lastSeenDynamicKey) ?? ""
        if seen.isEmpty {
            UserDefaults.standard.set(top, forKey: lastSeenDynamicKey)
            hasNewDynamics = false
            NSLog("%@", "[Badge] dynamic baseline top=\(top)")
        } else {
            hasNewDynamics = top != seen
            NSLog("%@", "[Badge] dynamic top=\(top) seen=\(seen) hasNew=\(hasNewDynamics)")
        }
    }

    /// 进入动态页或刷新动态流后标记已看到最新一条。
    func markDynamicsSeen(topID: String) {
        guard !topID.isEmpty else { return }
        UserDefaults.standard.set(topID, forKey: lastSeenDynamicKey)
        hasNewDynamics = false
        NSLog("%@", "[Badge] dynamic markSeen top=\(topID)")
    }

    /// 加载下一页历史记录（游标来自上一页 cursor.max / cursor.view_at）。
    func loadMoreHistory() async {
        guard isSignedIn, historyHasMore, !isLoadingMoreHistory else { return }
        isLoadingMoreHistory = true
        defer { isLoadingMoreHistory = false }
        let page = await BiliService.shared.historyPage(max: historyMax, viewAt: historyViewAt)
        historyMax = page.max
        historyViewAt = page.viewAt
        historyHasMore = page.hasMore
        guard !page.entries.isEmpty else { return }
        let existing = Set(history.map(\.id))
        let fresh = page.entries.filter { !existing.contains($0.id) }
        guard !fresh.isEmpty else { return }
        history.append(contentsOf: fresh)
        history.sort { $0.watchedAt > $1.watchedAt }
        recomputeUnseenDynamicVideoCount()
    }

    /// App 启动 / 进入我的页时调用
    func bootstrap() async {
        guard isSignedIn else { return }
        // 每次进入「我的」都刷新资料：等级、经验、大会员状态与硬币以服务端为准
        await refreshProfile()
        await refreshHistory()
    }

    /// 退出当前账号：仅移除当前账号凭证；若还有已保存账号则自动切到下一个并刷新数据
    func signOut() {
        CredentialStore.clear()
        savedAccounts = CredentialStore.accounts
        history.removeAll()
        messageUnread = 0
        hasNewDynamics = false
        unseenDynamicVideoCount = 0
        dynamicVideoIDs = []
        seenDynamicVideoIDs = []
        UserDefaults.standard.removeObject(forKey: seenDynamicVideosKey)
        historyHasMore = false
        historyMax = 0
        historyViewAt = 0
        SearchCache.clear()
        if let next = CredentialStore.current {
            profile = AccountProfile(
                mid: next.mid,
                name: next.name.isEmpty ? "B 站用户" : next.name,
                avatar: "", level: 0, coins: 0, followers: 0, following: 0
            )
            Task {
                await refreshProfile()
                await refreshHistory()
                await refreshUnreadCounts()
            }
        } else {
            profile = .guest
            UserDefaults.standard.removeObject(forKey: profileKey)
        }
    }

    func record(_ video: Video, progress: Double) {
        guard !SettingsStore.shared.incognito else { return }
        history.removeAll { $0.id == video.id }
        history.insert(
            HistoryEntry(
                id: video.id,
                video: video,
                watchedAt: Date(),
                progress: min(max(progress, 0), 1),
                duration: Double(max(video.duration, 1))
            ),
            at: 0
        )
        recomputeUnseenDynamicVideoCount()
    }
}

enum SearchCache {
    static var videos: [Video] = []
    static var dynamics: [DynamicItem] = []
    static var comments: [String: [Comment]] = [:]

    static func clear() {
        videos.removeAll()
        dynamics.removeAll()
        comments.removeAll()
    }
}
