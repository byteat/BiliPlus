import SwiftUI

/// 字幕层：根据当前播放时间在画面底部显示对应字幕行
struct SubtitleOverlay: View {
    let lines: [SubtitleLine]
    let position: Double

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var current: SubtitleLine? {
        lines.first { position >= $0.from && position <= $0.to }
    }

    var body: some View {
        Group {
            if let current {
                Text(current.text)
                    .font(.system(size: SettingsStore.shared.subtitleSize, weight: .semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .shadow(color: .black.opacity(0.7), radius: 3, y: 1)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
                    .animation(reduceMotion ? MotionToken.fade : .easeInOut(duration: 0.18), value: current.id)
            }
        }
        .allowsHitTesting(false)
    }
}
