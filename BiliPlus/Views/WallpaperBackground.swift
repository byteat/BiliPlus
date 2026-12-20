import SwiftUI

/// 干净的 PiliPlus 风格背景：默认系统分组背景 + 极淡品牌色氛围；可选柔和壁纸。
struct WallpaperBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    private var style: WallpaperStyle {
        colorScheme == .dark
            ? SettingsStore.shared.darkWallpaper
            : SettingsStore.shared.lightWallpaper
    }

    var body: some View {
        ZStack {
            if SettingsStore.shared.pureBlackTheme && colorScheme == .dark {
                Color.black
            } else {
                Color(uiColor: .systemGroupedBackground)
            }

            switch style {
            case .none:
                if !(SettingsStore.shared.pureBlackTheme && colorScheme == .dark) {
                    RadialGradient(
                        colors: [
                            SettingsStore.shared.accent.swatchColor.opacity(colorScheme == .dark ? 0.10 : 0.07),
                            Color.clear,
                        ],
                        center: .top,
                        startRadius: 0,
                        endRadius: 420
                    )
                }
            case .soft:
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color(red: 0.07, green: 0.08, blue: 0.09), Color(red: 0.10, green: 0.11, blue: 0.12)]
                        : [Color(red: 0.96, green: 0.97, blue: 0.98), Color(red: 0.93, green: 0.96, blue: 0.94)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            case .sky:
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color(red: 0.06, green: 0.10, blue: 0.14), Color(red: 0.08, green: 0.12, blue: 0.16)]
                        : [Color(red: 0.91, green: 0.96, blue: 0.99), Color(red: 0.95, green: 0.98, blue: 0.97)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .ocean:
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color(red: 0.05, green: 0.09, blue: 0.13), Color(red: 0.07, green: 0.13, blue: 0.16)]
                        : [Color(red: 0.90, green: 0.96, blue: 0.98), Color(red: 0.92, green: 0.97, blue: 0.96)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            case .blossom:
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color(red: 0.11, green: 0.08, blue: 0.10), Color(red: 0.13, green: 0.09, blue: 0.11)]
                        : [Color(red: 0.99, green: 0.95, blue: 0.96), Color(red: 0.98, green: 0.96, blue: 0.94)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .night:
                LinearGradient(
                    colors: [
                        Color(red: 0.04, green: 0.05, blue: 0.09),
                        Color(red: 0.08, green: 0.08, blue: 0.14),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
