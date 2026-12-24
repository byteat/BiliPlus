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
    case dynamic(DynamicItem)
    case dynamicVote(DynamicVoteInfo)
    case followingPGC
}
