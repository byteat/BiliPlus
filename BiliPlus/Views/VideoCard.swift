import SwiftUI

/// 沉浸式视频卡片：封面铺满整卡，标题与信息叠在底部渐变上（参考用户提供的 PiliPlus 沉浸式布局）。
struct VideoCard: View {
    let video: Video
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        NavigationLink(value: Route.video(video)) {
            cardContent
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }

    @ViewBuilder
    private var cardContent: some View {
        switch SettingsStore.shared.cardStyle {
        case .double:
            immersiveCard
        case .single:
            singleLayout
        case .compactSingle:
            compactLayout
        }
    }

    // MARK: - 沉浸式双列卡片

    private var immersiveCard: some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear
                .aspectRatio(3 / 4, contentMode: .fit)
                .overlay(
                    CoverImage(url: video.coverURL, cornerRadius: 22, expand: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                )
                .clipped()

            LinearGradient(
                colors: [
                    Color.black.opacity(0.0),
                    Color.black.opacity(0.35),
                    Color.black.opacity(0.88),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 4) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(isAX ? 3 : 1)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)

                // 参考图元数据行：UP 名 + ▶播放量 + · 时长；辅助功能大字号下隐藏次要统计
                if !isAX {
                    HStack(spacing: 5) {
                        if SettingsStore.shared.showUploaderName {
                            Text(video.uploader.name)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        if SettingsStore.shared.showViewCount {
                            HStack(spacing: 2) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 8, weight: .bold))
                                Text(video.viewLabel)
                            }
                            .fixedSize()
                        }
                        if video.duration > 0 {
                            Text("· \(video.durationLabel)")
                                .fixedSize()
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.94))
                    .lineLimit(1)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    // MARK: - 单列

    private var singleLayout: some View {
        HStack(alignment: .top, spacing: 12) {
            CoverImage(url: video.coverURL, cornerRadius: 10)
                .frame(width: 148, height: 92)
                .clipped()
                .overlay(alignment: .bottomTrailing) {
                    badge(video.durationLabel).padding(5)
                }
            VStack(alignment: .leading, spacing: 7) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if SettingsStore.shared.showUploaderName {
                    uploaderRow(size: 20)
                }
                if SettingsStore.shared.showVideoStat && !isAX {
                    statsLine
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }

    /// 紧凑单列：所有统计收在同一行，不折行。
    private var compactLayout: some View {
        HStack(spacing: 10) {
            CoverImage(url: video.coverURL, cornerRadius: 8)
                .frame(width: 120, height: 74)
                .clipped()
                .overlay(alignment: .bottomTrailing) {
                    badge(video.durationLabel).padding(5)
                }
            VStack(alignment: .leading, spacing: 5) {
                Text(video.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 8) {
                    if SettingsStore.shared.showUploaderName {
                        Text(video.uploader.name).lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    if !isAX {
                        if SettingsStore.shared.showViewCount {
                            Label(video.viewLabel, systemImage: "play.fill").lineLimit(1)
                        }
                        if SettingsStore.shared.showDanmakuCount {
                            Label(video.danmakuLabel, systemImage: "text.bubble").lineLimit(1)
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(isAX ? 1 : 0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }

    // MARK: - 零件

    private func badge(_ text: String, symbol: String? = nil) -> some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).font(.caption2.weight(.semibold)) }
            Text(text).font(.caption2.weight(.semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(.black.opacity(0.58), in: Capsule())
    }

    private func uploaderRow(size: CGFloat) -> some View {
        HStack(spacing: 5) {
            AsyncAvatar(url: video.uploader.face, size: size)
            Text(video.uploader.name)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    private var statsLine: some View {
        HStack(spacing: 10) {
            if SettingsStore.shared.showViewCount {
                Label(video.viewLabel, systemImage: "play.fill")
            }
            if SettingsStore.shared.showDanmakuCount {
                Label(video.danmakuLabel, systemImage: "text.bubble")
            }
            if !video.relativeDate.isEmpty {
                Text(video.relativeDate)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}
