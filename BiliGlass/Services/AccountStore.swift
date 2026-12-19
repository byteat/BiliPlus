import SwiftUI

@MainActor
@Observable
final class AccountStore {
    static let shared = AccountStore()

    var profile: AccountProfile = .guest
    var history: [HistoryEntry] = []

    var isSignedIn: Bool { CredentialStore.current != nil }

    /// 演示登录：真实 App 应在此处调用短信/扫码接口并保存返回的 SESSDATA
    func signIn(name: String = "玻璃观察者", mid: Int = 12345678) {
        let credential = BiliCredential(
            sessdata: "demo-sessdata-\(mid)",
            biliJCT: "demo-bili-jct",
            mid: mid,
            name: name
        )
        CredentialStore.save(credential)
        profile = AccountProfile(
            mid: mid, name: name, avatar: "",
            level: 6, coins: 214, followers: 1280, following: 342
        )
        seedHistory()
    }

    /// 官网 1068 修复：退出登录或换账号后不再残留上一账号的收藏、动态、推荐
    func signOut() {
        CredentialStore.clear()
        profile = .guest
        history.removeAll()
        SearchCache.shared.clear()
    }

    func record(_ video: Video, progress: Double) {
        guard !SettingsStore.shared.incognito else { return }
        history.removeAll { $0.id == video.id }
        history.insert(
            HistoryEntry(
                id: video.id,
                video: video,
                watchedAt: Date(),
                progress: progress,
                duration: Double(video.duration)
            ),
            at: 0
        )
    }

    private func seedHistory() {
        let videos = DemoData.videos
        let calendar = Calendar.current
        history = [
            HistoryEntry(id: videos[0].id, video: videos[0], watchedAt: Date(), progress: 0.34, duration: Double(videos[0].duration)),
            HistoryEntry(id: videos[1].id, video: videos[1], watchedAt: Date(), progress: 0.82, duration: Double(videos[1].duration)),
            HistoryEntry(id: videos[2].id, video: videos[2], watchedAt: calendar.date(byAdding: .day, value: -1, to: Date())!, progress: 0.12, duration: Double(videos[2].duration)),
            HistoryEntry(id: videos[4].id, video: videos[4], watchedAt: calendar.date(byAdding: .day, value: -4, to: Date())!, progress: 0.56, duration: Double(videos[4].duration)),
        ]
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
