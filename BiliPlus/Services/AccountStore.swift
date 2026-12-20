import SwiftUI

@MainActor
@Observable
final class AccountStore {
    static let shared = AccountStore()

    var profile: AccountProfile = .guest
    var history: [HistoryEntry] = []
    /// 历史记录游标分页状态（`/x/web-interface/history/cursor`）
    var historyHasMore = false
    var isLoadingMoreHistory = false
    var isRefreshingHistory = false
    private var historyMax = 0
    private var historyViewAt = 0

    private let profileKey = "biliplus.profile"

    var isSignedIn: Bool { CredentialStore.current != nil }

    private init() {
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
        CredentialStore.save(credential)
        await refreshProfile()
        await refreshHistory()
        return true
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
                CredentialStore.save(credential)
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
    }

    /// App 启动 / 进入我的页时调用
    func bootstrap() async {
        guard isSignedIn else { return }
        if profile.mid == 0 || profile.name.isEmpty || profile.name == "B 站用户" {
            await refreshProfile()
        }
        await refreshHistory()
    }

    /// 官网 1068 修复：退出登录或换账号后不再残留上一账号的收藏、动态、推荐
    func signOut() {
        CredentialStore.clear()
        profile = .guest
        history.removeAll()
        historyHasMore = false
        historyMax = 0
        historyViewAt = 0
        UserDefaults.standard.removeObject(forKey: profileKey)
        SearchCache.clear()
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
