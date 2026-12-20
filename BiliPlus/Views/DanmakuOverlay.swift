import SwiftUI
import UIKit
import Foundation
import AVFoundation

/// 弹幕层：由 AVPlayer 当前时间驱动——暂停即停、拖动/切 P 自动同步，不使用系统时间循环。
/// 轨道按贪心分配并保证同轨前后弹幕不重叠；Reduce Motion 时改为固定位置的静态列表。
/// 不使用 DemoData 或编造的发送者，只渲染接口返回的真实弹幕。
struct DanmakuOverlay: View {
    let items: [DanmakuItem]
    /// 由 PlayerView 的 AVPlayer 周期时间回调（addPeriodicTimeObserver）更新，暂停时不再前进。
    let time: Double

    @State private var selected: DanmakuItem?
    @State private var liked: Set<Int64> = []
    @State private var hidden: Set<Int64> = []
    @State private var reported: Set<Int64> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Scheduled: Identifiable {
        let id: Int64
        let item: DanmakuItem
        let lane: Int
        let width: CGFloat
        let start: Double
        let duration: Double
    }

    private var isVisible: Bool {
        SettingsStore.shared.danmakuEnabled && PlayerStore.shared.showDanmaku
    }

    private var laneCount: Int {
        switch SettingsStore.shared.danmakuArea {
        case .full: return 5
        case .half: return 3
        case .quarter: return 2
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if isVisible {
                GeometryReader { geo in
                    if reduceMotion {
                        staticList(in: geo.size, now: time)
                    } else {
                        scrollingLayer(in: geo.size, now: time)
                    }
                }
            }

            if let selected {
                actionPanel(for: selected)
            }
        }
        .animation(reduceMotion ? nil : MotionToken.ui, value: selected?.id)
    }

    // MARK: - 轨道调度

    /// 版式：顶部工具条下方留出 1 行给顶部弹幕、底部留 1 行给底部弹幕，中间区域按行高排滚动弹幕轨道。
    private func layout(in size: CGSize) -> (topInset: CGFloat, lineHeight: CGFloat, scrollingTop: CGFloat, scrollingLanes: Int, bottomCenterY: CGFloat) {
        let fontSize = SettingsStore.shared.danmakuFontSize
        let lineHeight = CGFloat(fontSize) * CGFloat(SettingsStore.shared.danmakuLineHeight)
        let topInset: CGFloat = 52
        let bottomCenterY = size.height - 6 - lineHeight / 2
        let scrollingTop = topInset + lineHeight + 2
        let available = bottomCenterY - lineHeight / 2 - 2 - scrollingTop
        let fit = max(1, Int(available / max(lineHeight, 1)))
        return (topInset, lineHeight, scrollingTop, min(laneCount, fit), bottomCenterY)
    }

    /// 为每条弹幕分配轨道：
    /// - 滚动弹幕：同轨下一条必须等上一条完全进入画面后再出现（留 gap），因此同轨不重叠；
    /// - 顶部/底部弹幕：各自占用工具栏下方/画面底部的独立一行，4 秒内只保留一条，不与滚动轨道重叠。
    private func schedule(in size: CGSize, now: Double, window: Double = 10) -> [Scheduled] {
        guard size.width > 0, size.height > 0, !items.isEmpty else { return [] }
        let fontSize = SettingsStore.shared.danmakuFontSize
        let speed = 76.0 * max(0.1, SettingsStore.shared.danmakuSpeed)
        let gap: Double = 24
        let lanes = layout(in: size).scrollingLanes
        var laneFreeAt = [Double](repeating: 0, count: lanes)
        var topFreeAt: Double = 0
        var bottomFreeAt: Double = 0
        var seen = Set<String>()
        var result: [Scheduled] = []
        let sorted = items.sorted { $0.time < $1.time }

        for item in sorted {
            if item.time > now + window { break }
            if hidden.contains(item.id) { continue }
            if SettingsStore.shared.danmakuMerge && !seen.insert(item.content).inserted { continue }
            let width = max(48, CGFloat(item.content.count) * fontSize * 1.05 + 16)
            switch item.mode {
            case .scrolling:
                var lane: Int?
                for index in 0..<lanes where laneFreeAt[index] <= item.time {
                    lane = index
                    break
                }
                guard let lane else { continue }
                laneFreeAt[lane] = item.time + (Double(width) + gap) / speed
                let duration = (Double(size.width) + Double(width)) / speed
                if item.time + duration >= now - 0.5 {
                    result.append(Scheduled(id: item.id, item: item, lane: lane, width: width, start: item.time, duration: duration))
                }
            case .top:
                guard topFreeAt <= item.time else { continue }
                topFreeAt = item.time + 4
                if item.time + 4 >= now - 0.5 {
                    result.append(Scheduled(id: item.id, item: item, lane: 0, width: width, start: item.time, duration: 4))
                }
            case .bottom:
                guard bottomFreeAt <= item.time else { continue }
                bottomFreeAt = item.time + 4
                if item.time + 4 >= now - 0.5 {
                    result.append(Scheduled(id: item.id, item: item, lane: 0, width: width, start: item.time, duration: 4))
                }
            case .unsupported:
                continue
            }
        }
        return result
    }

    // MARK: - 滚动渲染

    private func scrollingLayer(in size: CGSize, now: Double) -> some View {
        let fontSize = SettingsStore.shared.danmakuFontSize
        let metrics = layout(in: size)
        let active = schedule(in: size, now: now).filter { now >= $0.start && now <= $0.start + $0.duration }
        return ZStack(alignment: .topLeading) {
            ForEach(active) { entry in
                entryView(entry, in: size, now: now, fontSize: fontSize, metrics: metrics)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    @ViewBuilder
    private func entryView(
        _ entry: Scheduled,
        in size: CGSize,
        now: Double,
        fontSize: Double,
        metrics: (topInset: CGFloat, lineHeight: CGFloat, scrollingTop: CGFloat, scrollingLanes: Int, bottomCenterY: CGFloat)
    ) -> some View {
        let text = danmakuText(entry.item, fontSize: fontSize)
        switch entry.item.mode {
        case .top:
            text.position(x: size.width / 2, y: metrics.topInset + metrics.lineHeight / 2)
        case .bottom:
            text.position(x: size.width / 2, y: metrics.bottomCenterY)
        default:
            let progress = (now - entry.start) / max(entry.duration, 0.1)
            let travel = Double(size.width) + Double(entry.width)
            let x = size.width - CGFloat(progress) * CGFloat(travel)
            text.offset(x: x, y: metrics.scrollingTop + CGFloat(entry.lane) * metrics.lineHeight)
        }
    }

    private func danmakuText(_ item: DanmakuItem, fontSize: Double) -> some View {
        let color = colorFromHex(String(format: "#%06X", item.color))
            .opacity(SettingsStore.shared.danmakuOpacity)
        return Text(item.content)
            .font(.system(size: fontSize, weight: SettingsStore.shared.danmakuBold ? .bold : .semibold))
            .foregroundStyle(color)
            .shadow(color: .black.opacity(0.85), radius: 2, y: 1)
            .lineLimit(1)
            .fixedSize()
            .onTapGesture {
                if SettingsStore.shared.danmakuTapEnabled {
                    selected = item
                }
            }
    }

    // MARK: - Reduce Motion：静态列表

    @ViewBuilder
    private func staticList(in size: CGSize, now: Double) -> some View {
        let active = items
            .filter { $0.time <= now && $0.time + 4.0 > now && !hidden.contains($0.id) }
            .sorted { $0.time < $1.time }
        let visible = Array(active.prefix(laneCount))
        VStack(alignment: .leading, spacing: 4) {
            ForEach(visible) { item in
                danmakuText(item, fontSize: SettingsStore.shared.danmakuFontSize)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.top, 52)
    }

    // MARK: - 点击面板（本地操作）

    @ViewBuilder
    private func actionPanel(for item: DanmakuItem) -> some View {
        GlassCard(cornerRadius: 18) {
            VStack(spacing: 8) {
                Text(reported.contains(item.id) ? "\(item.content)（已举报）" : item.content)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    panelButton("点赞", systemImage: liked.contains(item.id)
                                ? "hand.thumbsup.fill" : "hand.thumbsup") {
                        liked.insert(item.id)
                        selected = nil
                    }
                    panelButton("复制", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = item.content
                        selected = nil
                    }
                    panelButton("举报", systemImage: "flag") {
                        reported.insert(item.id)
                        selected = nil
                    }
                    panelButton("撤回", systemImage: "arrow.uturn.backward") {
                        hidden.insert(item.id)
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
