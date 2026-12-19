import Foundation

/// 轻量本地化：主要导航、首页、媒体库与设置主页随语言设置即时切换。
enum L10n {
    private static var language: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .simplified
    }

    static func t(_ simplified: String, _ english: String, traditional: String? = nil) -> String {
        switch language {
        case .simplified:
            return simplified
        case .english:
            return english
        case .traditional:
            return traditional ?? simplified
        }
    }
}
