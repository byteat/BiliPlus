import SwiftUI
import UIKit
import Foundation

/// 弹幕层：TimelineView 驱动从右向左飘动，点击弹出操作小面板（官网 1065）
struct DanmakuOverlay: View {
    let items: [DanmakuItem]

    init(items: [DanmakuItem] = []) {
        self.items = items
    }

    private struct DanmakuLine: Identifiable, Hashable {
        let id: Int64
        let text: String
        let sender: String
        let lane: Int
        let phase: Double
        let speed: Double
    }

    @State private var selected: DanmakuLine?
    @State private var liked: Set<Int64> = []
    @State private var blockedSenders: Set<String> = []
    @State private var hidden: Set<Int64> = []
    @State private var reported: Set<Int64> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var lines: [DanmakuLine] {
        if items.isEmpty {
            return DemoData.danmakuTexts.enumerated().map { index, text in
                DanmakuLine(
                    id: Int64(1_000_000 + index),
                    text: text,
                    sender: "观众\(index + 1)",
                    lane: index % 5,
                    phase: Double(index) * 0.23,
                    speed: 60 + Double(index % 4) * 10
                )
            }
        }
        let source: [String]
        if SettingsStore.shared.danmakuMerge {
            var seen = Set<String>()
            source = items.compactMap { seen.insert($0.content).inserted ? $0.content : nil }
        } else {
            source = items.map(\.content)
        }
        return source.prefix(140).enumerated().map { index, text in
            DanmakuLine(
                id: items.indices.contains(index) ? items[index].id : Int64(2_000_000 + index),
                text: text,
                sender: "观众\(index + 1)",
                lane: index % 5,
                phase: Double(index) * 0.19,
                speed: 60 + Double(index % 4) * 10
            )
        }
    }

    private var isVisible: Bool {
        SettingsStore.shared.danmakuEnabled && PlayerStore.shared.showDanmaku
    }

    private var maxLanes: Int {
        switch SettingsStore.shared.danmakuArea {
        case .full: return 5
        case .half: return 3
        case .quarter: return 2
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if isVisible {
                if reduceMotion {
                    // Reduce Motion：停止横向滚动，改为静态弹幕列表（最多显示当前轨道数）
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(lines.filter { !hidden.contains($0.id) && !blockedSenders.contains($0.sender) }.prefix(maxLanes))) { line in
                            staticDanmakuText(line)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.top, 46)
                } else {
                    TimelineView(.animation) { timeline in
                        GeometryReader { geo in
                            ForEach(lines) { line in
                                if !hidden.contains(line.id), !blockedSenders.contains(line.sender), line.lane < maxLanes {
                                    danmakuText(
                                        line,
                                        in: geo.size,
                                        at: timeline.date.timeIntervalSinceReferenceDate
                                    )
                                }
                            }
                        }
                    }
                }
            }

            if let selected {
                actionPanel(for: selected)
            }
        }
        .animation(reduceMotion ? nil : MotionToken.ui, value: selected?.id)
    }

    @ViewBuilder
    private func staticDanmakuText(_ line: DanmakuLine) -> some View {
        let fontSize = SettingsStore.shared.danmakuFontSize
        let color = colorFromHex(SettingsStore.shared.danmakuColorHex)
            .opacity(SettingsStore.shared.danmakuOpacity)
        Text(line.text)
            .font(.system(size: fontSize, weight: SettingsStore.shared.danmakuBold ? .bold : .semibold))
            .foregroundStyle(color)
            .shadow(color: .black.opacity(0.85), radius: 2, y: 1)
            .lineLimit(1)
            .onTapGesture {
                if SettingsStore.shared.danmakuTapEnabled {
                    selected = line
                }
            }
    }

    @ViewBuilder
    private func danmakuText(_ line: DanmakuLine, in size: CGSize, at time: Double) -> some View {
        let fontSize = SettingsStore.shared.danmakuFontSize
        let speedScale = SettingsStore.shared.danmakuSpeed
        let lineHeight = SettingsStore.shared.danmakuLineHeight
        let estimatedWidth: CGFloat = max(80, CGFloat(line.text.count) * CGFloat(fontSize))
        let travel = size.width + estimatedWidth
        let progress = (((time * line.speed * speedScale) / Double(travel)) + line.phase)
            .truncatingRemainder(dividingBy: 1)
        let x = size.width - progress * travel
        let color = colorFromHex(SettingsStore.shared.danmakuColorHex)
            .opacity(SettingsStore.shared.danmakuOpacity)

        Text(line.text)
            .font(.system(size: fontSize, weight: SettingsStore.shared.danmakuBold ? .bold : .semibold))
            .foregroundStyle(color)
            .shadow(color: .black.opacity(0.85), radius: 2, y: 1)
            .lineLimit(1)
            .fixedSize()
            .offset(x: x, y: 46 + CGFloat(line.lane) * CGFloat(fontSize * lineHeight))
            .onTapGesture {
                if SettingsStore.shared.danmakuTapEnabled {
                    selected = line
                }
            }
    }

    @ViewBuilder
    private func actionPanel(for line: DanmakuLine) -> some View {
        GlassCard(cornerRadius: 18) {
            VStack(spacing: 8) {
                Text(reported.contains(line.id) ? "\(line.text)（已举报）" : line.text)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    panelButton("点赞", systemImage: liked.contains(line.id)
                                ? "hand.thumbsup.fill" : "hand.thumbsup") {
                        liked.insert(line.id)
                        selected = nil
                    }
                    panelButton("复制", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = line.text
                        selected = nil
                    }
                    panelButton("屏蔽", systemImage: "hand.raised") {
                        blockedSenders.insert(line.sender)
                        selected = nil
                    }
                    panelButton("举报", systemImage: "flag") {
                        reported.insert(line.id)
                        selected = nil
                    }
                    panelButton("撤回", systemImage: "arrow.uturn.backward") {
                        hidden.insert(line.id)
                        selected = nil
                    }
                }

                Button("关闭") { selected = nil }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .padding(10)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
    }

    private func panelButton(_ title: String, systemImage: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 16))
                Text(title)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .padding(.vertical, 4)
            .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
