import SwiftUI

/// 浅色 / 深色可分别设置壁纸，效果由 MeshGradient 绘制，不依赖任何图片资源
struct WallpaperBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    private var style: WallpaperStyle {
        colorScheme == .dark
            ? SettingsStore.shared.darkWallpaper
            : SettingsStore.shared.lightWallpaper
    }

    var body: some View {
        ZStack {
            switch style {
            case .sky:
                MeshGradient(
                    width: 3, height: 3,
                    points: [
                        SIMD2<Float>(0, 0), SIMD2<Float>(0.5, 0), SIMD2<Float>(1, 0),
                        SIMD2<Float>(0, 0.5), SIMD2<Float>(0.5, 0.5), SIMD2<Float>(1, 0.5),
                        SIMD2<Float>(0, 1), SIMD2<Float>(0.5, 1), SIMD2<Float>(1, 1),
                    ],
                    colors: [
                        .blue.opacity(0.75), .cyan.opacity(0.55), .mint.opacity(0.45),
                        .white.opacity(0.55), .blue.opacity(0.35), .teal.opacity(0.45),
                        .white.opacity(0.75), .blue.opacity(0.25), .indigo.opacity(0.45),
                    ]
                )
            case .ocean:
                MeshGradient(
                    width: 3, height: 3,
                    points: [
                        SIMD2<Float>(0, 0), SIMD2<Float>(0.5, 0), SIMD2<Float>(1, 0),
                        SIMD2<Float>(0, 0.5), SIMD2<Float>(0.5, 0.5), SIMD2<Float>(1, 0.5),
                        SIMD2<Float>(0, 1), SIMD2<Float>(0.5, 1), SIMD2<Float>(1, 1),
                    ],
                    colors: [
                        .teal.opacity(0.65), .blue.opacity(0.75), .indigo.opacity(0.6),
                        .cyan.opacity(0.5), .blue.opacity(0.5), .purple.opacity(0.45),
                        .mint.opacity(0.55), .teal.opacity(0.55), .black.opacity(0.35),
                    ]
                )
            case .blossom:
                MeshGradient(
                    width: 3, height: 3,
                    points: [
                        SIMD2<Float>(0, 0), SIMD2<Float>(0.5, 0), SIMD2<Float>(1, 0),
                        SIMD2<Float>(0, 0.5), SIMD2<Float>(0.5, 0.5), SIMD2<Float>(1, 0.5),
                        SIMD2<Float>(0, 1), SIMD2<Float>(0.5, 1), SIMD2<Float>(1, 1),
                    ],
                    colors: [
                        .pink.opacity(0.55), .white.opacity(0.7), .purple.opacity(0.4),
                        .pink.opacity(0.4), .white.opacity(0.5), .pink.opacity(0.5),
                        .orange.opacity(0.3), .pink.opacity(0.35), .white.opacity(0.65),
                    ]
                )
            case .night:
                MeshGradient(
                    width: 3, height: 3,
                    points: [
                        SIMD2<Float>(0, 0), SIMD2<Float>(0.5, 0), SIMD2<Float>(1, 0),
                        SIMD2<Float>(0, 0.5), SIMD2<Float>(0.5, 0.5), SIMD2<Float>(1, 0.5),
                        SIMD2<Float>(0, 1), SIMD2<Float>(0.5, 1), SIMD2<Float>(1, 1),
                    ],
                    colors: [
                        .indigo.opacity(0.8), .black.opacity(0.7), .purple.opacity(0.7),
                        .blue.opacity(0.6), .indigo.opacity(0.5), .black.opacity(0.75),
                        .purple.opacity(0.55), .blue.opacity(0.5), .black.opacity(0.85),
                    ]
                )
            case .none:
                Color(uiColor: .systemGroupedBackground)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
