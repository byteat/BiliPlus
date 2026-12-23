import SwiftUI

/// UP 主等级 / 大会员徽标数据（来自 `/x/web-interface/card`），按 mid 缓存避免重复请求。
struct AuthorBadge: Hashable {
    let level: Int
    let isVip: Bool
}

@MainActor
@Observable
final class AuthorBadgeStore {
    static let shared = AuthorBadgeStore()

    private(set) var badges: [Int: AuthorBadge] = [:]
    private var loading: Set<Int> = []

    private init() {}

    func badge(for mid: Int) -> AuthorBadge? {
        badges[mid]
    }

    /// 首次遇到某个 UP 主时请求一次名片；失败不缓存，下次滚动出现时重试。
    func load(mid: Int) async {
        guard mid > 0, badges[mid] == nil, !loading.contains(mid) else { return }
        loading.insert(mid)
        defer { loading.remove(mid) }
        if let badge = await BiliService.shared.userBadge(mid: mid) {
            badges[mid] = badge
            NSLog("%@", "[AuthorBadge] mid=\(mid) level=\(badge.level) isVip=\(badge.isVip)")
        }
    }
}
