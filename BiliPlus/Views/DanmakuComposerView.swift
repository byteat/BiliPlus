import SwiftUI
import UIKit

/// 发送弹幕面板：支持滚动/顶部/底部弹幕与颜色
struct DanmakuComposerView: View {
    let bvid: String
    let cid: Int
    let position: Double
    var onSent: (DanmakuItem?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var mode = 1
    @State private var colorHex = "#FFFFFF"
    @State private var sending = false
    @State private var errorText = ""
    @State private var sentFeedbackCount = 0
    @FocusState private var draftFocused: Bool

    private let colors = ["#FFFFFF", "#FE0302", "#FFD302", "#00CD00", "#4266BE", "#CC0273"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 显式标题行：取消按钮与标题各占独立空间，不与下方弹幕预览区重叠
            HStack(spacing: 12) {
                Button("取消") { dismiss() }
                    .font(.body)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .tint(.primary)
                Spacer(minLength: 0)
                Text("发弹幕")
                    .font(.headline)
                Spacer(minLength: 0)
                Color.clear.frame(width: 70, height: 44)
            }

            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.black.opacity(0.88))
                Text(draft.isEmpty ? "弹幕预览" : draft)
                    .font(.system(size: SettingsStore.shared.danmakuFontSize,
                                  weight: SettingsStore.shared.danmakuBold ? .bold : .semibold))
                    .foregroundStyle(draft.isEmpty ? .white.opacity(0.5) : colorFromHex(colorHex))
                    .lineLimit(2)
                    .padding(.horizontal, 16)
            }
            .frame(height: 110)
            .appSurfaceBorder(cornerRadius: 14)

                TextField("发个友善的弹幕见证当下", text: $draft)
                    .textFieldStyle(.plain)
                    .focused($draftFocused)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    // 输入框：可交互玻璃胶囊，聚焦时描边转为强调色
                    .glassField(.capsule, focused: draftFocused)
                    .onChange(of: draft) { _, newValue in
                        if newValue.count > 100 {
                            draft = String(newValue.prefix(100))
                        }
                    }

                // 弹幕位置分段：原生玻璃按钮组（选中=prominent 强调色玻璃，未选中=中性玻璃，按下由系统放大融合）
                HStack(spacing: 10) {
                    GlassEffectContainer(spacing: 4) {
                        HStack(spacing: 4) {
                            ForEach([(1, "滚动"), (5, "顶部"), (4, "底部")], id: \.0) { item in
                                GlassTabButton(selected: mode == item.0, action: { mode = item.0 }) {
                                    Text(item.1)
                                        .font(.caption.weight(.medium))
                                        .multilineTextAlignment(.center)
                                        .lineLimit(nil)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 2)
                                        .contentShape(Capsule())
                                }
                                .accessibilityAddTraits(mode == item.0 ? .isSelected : [])
                            }
                        }
                    }
                    Spacer()
                }

                // 颜色选择：每枚色点外裹 44pt 玻璃圆形命中区，选中时强调色玻璃胶囊与对勾同时标示
                HStack(spacing: 6) {
                    ForEach(colors, id: \.self) { hex in
                        Button {
                            colorHex = hex
                        } label: {
                            ZStack {
                                Circle().fill(colorFromHex(hex)).frame(width: 26, height: 26)
                                    .overlay(Circle().stroke(Color(uiColor: .separator), lineWidth: 1))
                                if colorHex == hex {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(hex == "#FFFFFF" || hex == "#FFD302" ? .black : .white)
                                }
                            }
                            .frame(width: 40, height: 40)
                            .contentShape(Circle())
                            .liquidGlassButton(.circle, selected: colorHex == hex, accent: colorFromHex(hex))
                            .frame(width: 44, height: 44)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel("弹幕颜色 \(hex)")
                        .accessibilityAddTraits(colorHex == hex ? .isSelected : [])
                    }
                    Spacer()
                }

                HStack {
                    Text("出现在 \(timeText(Int(position)))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(draft.count)/100")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                if !errorText.isEmpty {
                    Text(errorText).font(.caption).foregroundStyle(.orange)
                }

                Button {
                    send()
                } label: {
                    HStack {
                        if sending { ProgressView().controlSize(.small) }
                        Text(sending ? "发送中…" : "发送弹幕")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.glassProminent)
                .disabled(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()
            }
            .padding(18)
            .background(WallpaperBackground())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .edgeSwipeBack()
        .sensoryFeedback(.success, trigger: sentFeedbackCount) { _, _ in
            SettingsStore.shared.vibrationFeedback
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }
        sending = true
        errorText = ""
        Task {
            let result = await BiliService.shared.sendDanmaku(
                bvid: bvid,
                cid: cid,
                message: text,
                progress: position,
                mode: mode,
                colorHex: colorHex,
                fontSize: Int(SettingsStore.shared.danmakuFontSize)
            )
            sending = false
            if result.ok {
                let clean = colorHex.replacingOccurrences(of: "#", with: "")
                let colorValue = UInt32(Int(clean, radix: 16) ?? 0xFFFFFF)
                let item = DanmakuItem(
                    id: Int64(Date().timeIntervalSince1970 * 1_000_000),
                    time: position,
                    mode: mode == 5 ? .top : (mode == 4 ? .bottom : .scrolling),
                    fontScale: 25,
                    color: colorValue,
                    content: text
                )
                sentFeedbackCount += 1
                onSent(item)
                dismiss()
            } else {
                errorText = result.message
            }
        }
    }
}
