import SwiftUI

/// 视频卡片：PiliPlus 风格的无容器卡片，玻璃只留给导航与控件层。
struct VideoCard: View {
    let video: Video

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
            doubleLayout
        case .single:
            singleLayout
        case .compactSingle:
            compactLayout
        }
    }

    // MARK: - 双列

    private var doubleLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            wideCover
            Text(video.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            if SettingsStore.shared.showUploaderName {
                uploaderRow(size: 18)
            }

            if SettingsStore.shared.showVideoStat {
                statsLine
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 单列

    private var singleLayout: some View {
        HStack(alignment: .top, spacing: 12) {
            thumbCover(width: 148, height: 92)
            VStack(alignment: .leading, spacing: 7) {
                Text(video.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if SettingsStore.shared.showUploaderName {
                    uploaderRow(size: 20)
                }
                if SettingsStore.shared.showVideoStat {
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
            thumbCover(width: 120, height: 74)
            VStack(alignment: .leading, spacing: 5) {
                Text(video.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 8) {
                    if SettingsStore.shared.showUploaderName {
                        Text(video.uploader.name)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    if SettingsStore.shared.showViewCount {
                        Label(video.viewLabel, systemImage: "play.fill")
                            .lineLimit(1)
                    }
                    if SettingsStore.shared.showDanmakuCount {
                        Label(video.danmakuLabel, systemImage: "text.bubble")
                            .lineLimit(1)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }

    // MARK: - 零件

    private var wideCover: some View {
        CoverImage(url: video.coverURL, cornerRadius: 12)
            .frame(maxWidth: .infinity)
            .aspectRatio(16 / 9, contentMode: .fill)
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if SettingsStore.shared.showDanmakuCount && !video.danmakuLabel.isEmpty {
                    badge("\(video.danmakuLabel) 弹幕", symbol: "text.bubble")
                        .padding(6)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                badge(video.durationLabel)
                    .padding(6)
            }
    }

    private func thumbCover(width: CGFloat, height: CGFloat) -> some View {
        CoverImage(url: video.coverURL, cornerRadius: 10)
            .frame(width: width, height: height)
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                badge(video.durationLabel)
                    .padding(5)
            }
    }

    private func badge(_ text: String, symbol: String? = nil) -> some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).font(.system(size: 9, weight: .semibold)) }
            Text(text).font(.system(size: 10, weight: .semibold))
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
                .font(.caption2)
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
        .font(.caption2)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}
