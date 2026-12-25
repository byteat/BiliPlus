import SwiftUI

enum Route: Hashable {
    case video(Video)
    case search
    case settings
    case settingsEntry(String)
    case about
    case webDAV
    case downloads
    case live(LiveRoomItem)
    case category(Category)
    case user(Uploader)
    case history
    case watchLater
    case favorites
    case favoriteFolder(id: Int, title: String)
    case bangumi(BangumiItem)
    case messages
    case chat(IMSession)
    case dynamic(DynamicItem)
    case dynamicVote(DynamicVoteInfo)
    case followingPGC
}


private struct BiliPushPathKey: EnvironmentKey {
    static let defaultValue: Binding<NavigationPath>? = nil
}

extension EnvironmentValues {
    /// 由 RootTabView 注入的路径绑定，供动态页卡片用 Button 显式导航并在横滑时拒绝触发
    var biliPushPath: Binding<NavigationPath>? {
        get { self[BiliPushPathKey.self] }
        set { self[BiliPushPathKey.self] = newValue }
    }
}
