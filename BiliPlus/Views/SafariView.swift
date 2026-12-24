import SwiftUI
import SafariServices

struct SafariURL: Identifiable {
    let id = UUID()
    let url: URL
}

/// 应用内浏览器：所有 http/https 网页链接统一走 SFSafariViewController，不跳出 App
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
