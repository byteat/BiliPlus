import SwiftUI
import SafariServices

struct SafariURL: Identifiable {
    let id = UUID()
    let url: URL
}

/// 应用内浏览器（openInBrowser 关闭时使用）
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.preferredControlTintColor = UIColor(SettingsStore.shared.accent.color)
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
