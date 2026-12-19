import SwiftUI

/// 视频卡片：三种布局跟随 SettingsStore.shared.cardStyle 实时切换。
struct VideoCard: View {
    let video: Video

    var body: some View {
        NavigationLink(value: Route.video(video)) {
            GlassCard(cornerRadius: 16) {
                cardContent
            }
        }
        .buttonStyle(PressableButtonStyle())
    }

    // MARK: - 布局分支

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

    private var doubleLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            wideCover
            VStack(alignment: .leading, spacing: 6) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                uploaderRow(size: 18)
                statsLine
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(8)
    }

    private var singleLayout: some View {
        HStack(alignment: .top, spacing: 12) {
            thumbCover(width: 140, height: 88)
            VStack(alignment: .leading, spacing: 8) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                uploaderRow(size: 20)
                statsLine
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
    }

    /// 官网 1067 bugfix：紧凑单列下所有统计挤在同一行，不允许折行。
    private var compactLayout: some View {
        HStack(spacing: 10) {
            thumbCover(width: 116, height: 72)
            VStack(alignment: .leading, spacing: 5) {
                Text(video.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 8) {
                    AsyncAvatar(url: video.uploader.face, size: 16)
                    Text(video.uploader.name)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    if SettingsStore.shared.showViewCount {
                        Text("\(video.viewLabel)播放").lineLimit(1)
                    }
                    if SettingsStore.shared.showDanmakuCount {
                        Text("\(video.danmakuLabel)弹幕").lineLimit(1)
                    }
                    if !video.relativeDate.isEmpty {
                        Text(video.relativeDate).lineLimit(1)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
    }

    // MARK: - 零件

    private var wideCover: some View {
        CoverImage(url: video.coverURL, cornerRadius: 12)
            .frame(maxWidth: .infinity)
            .aspectRatio(16 / 9, contentMode: .fill)
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if SettingsStore.shared.showDanmakuCount {
                    PillLabel("\(video.danmakuLabel) 弹幕", symbol: "bubble.left")
                        .padding(.leading, 8)
                        .padding(.bottom, 8)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                PillLabel(video.durationLabel)
                    .padding(.trailing, 8)
                    .padding(.bottom, 8)
            }
    }

    private func thumbCover(width: CGFloat, height: CGFloat) -> some View {
        CoverImage(url: video.coverURL, cornerRadius: 10)
            .frame(width: width, height: height)
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                PillLabel(video.durationLabel)
                    .padding(.trailing, 5)
                    .padding(.bottom, 5)
            }
    }

    private func uploaderRow(size: CGFloat) -> some View {
        HStack(spacing: 6) {
            AsyncAvatar(url: video.uploader.face, size: size)
            Text(video.uploader.name)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var statsLine: some View {
        HStack(spacing: 10) {
            if SettingsStore.shared.showViewCount {
                Label(video.viewLabel, systemImage: "play.fill")
            }
            if SettingsStore.shared.showDanmakuCount {
                Label(video.danmakuLabel, systemImage: "bubble.left")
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
