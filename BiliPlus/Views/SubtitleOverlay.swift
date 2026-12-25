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

/// 字幕设置面板：显示开关、字幕轨道（自动优先中文 / 具体语言或 AI 字幕）、字号。
/// 由视频详情页与全屏播放器的「更多」菜单共同打开；轨道列表来自当前分 P 的 player/v2 字幕信息。
struct SubtitleSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("显示字幕", isOn: settingsBinding(\.subtitleEnabled))
                        .tint(SettingsStore.shared.accent.color)
                } footer: {
                    Text("开启后，视频有字幕轨道时在画面底部显示")
                }

                Section {
                    trackRow(title: "自动（优先中文）", selected: PlayerStore.shared.subtitleTrackID == nil) {
                        PlayerStore.shared.subtitleTrackID = nil
                    }
                    ForEach(PlayerStore.shared.subtitleTracks) { track in
                        trackRow(
                            title: track.label + (track.isAIGenerated ? "（AI 生成）" : ""),
                            selected: PlayerStore.shared.subtitleTrackID == track.id
                        ) {
                            PlayerStore.shared.subtitleTrackID = track.id
                        }
                    }
                    if PlayerStore.shared.subtitleTracks.isEmpty {
                        Text("该视频暂无可用字幕轨道")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("字幕轨道")
                }

                Section {
                    HStack {
                        Text("字幕字号")
                        Spacer()
                        Text("\(Int(SettingsStore.shared.subtitleSize)) pt")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Slider(value: settingsBinding(\.subtitleSize), in: 12...28, step: 1)
                        .tint(SettingsStore.shared.accent.color)
                        .accessibilityLabel("字幕字号")
                } header: {
                    Text("字幕大小")
                }
            }
            .navigationTitle("字幕设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("subtitle-settings-sheet")
    }

    private func trackRow(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
