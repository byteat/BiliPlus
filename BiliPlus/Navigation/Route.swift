import SwiftUI

enum Route: Hashable {
    case video(Video)
    case search
    case settings
    case downloads
    case live(title: String, viewers: Int)
    case category(Category)
    case user(Uploader)
    case history
    case watchLater
    case favorites
    case favoriteFolder(id: Int, title: String)
}
