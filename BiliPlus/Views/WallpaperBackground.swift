import SwiftUI
import UIKit

/// 默认浅色为纯白 / iOS 系统浅灰 #EFEFF4，深色为系统黑；
/// 设置自定义壁纸后显示照片，并按「背景模糊强度」实时高斯模糊 + 中性蒙层保证前景文字与玻璃可读。
struct WallpaperBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var customImage: UIImage?
    @State private var loadedPath = ""

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if colorScheme == .dark {
                    Color.black
                } else {
                    Color(red: 239.0 / 255.0, green: 239.0 / 255.0, blue: 244.0 / 255.0)
                }
                if let customImage {
                    let radius = CGFloat(max(0, min(1, SettingsStore.shared.wallpaperBlur))) * 32
                    Image(uiImage: customImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(radius > 0 ? 1.08 : 1.0)
                        .blur(radius: radius, opaque: true)
                        .saturation(colorScheme == .dark ? 0.7 : 1.0)
                        .clipped()
                        .overlay(
                            // 深色模式必须压暗壁纸，不能叠白色提亮，否则二级页面与浅色几乎无差别
                            colorScheme == .dark
                                ? AnyShapeStyle(Color.black.opacity(0.62))
                                : AnyShapeStyle(Color.white.opacity(0.30))
                        )
                        .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .task(id: SettingsStore.shared.customWallpaperPath) {
            let path = SettingsStore.shared.customWallpaperPath
            guard !path.isEmpty, let url = SettingsStore.shared.customWallpaperURL else {
                customImage = nil
                loadedPath = ""
                return
            }
            if loadedPath != path || customImage == nil {
                customImage = await Task.detached(priority: .utility) { UIImage(contentsOfFile: url.path) }.value
                loadedPath = path
            }
        }
    }
}
