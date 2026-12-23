import SwiftUI
import UIKit
import Foundation

/// 弹幕层：由 AVPlayer 当前时间驱动——暂停即停、拖动/切 P 自动同步，不使用系统时间循环。
/// 轨道按贪心分配并保证同轨前后弹幕不重叠；Reduce Motion 时改为固定位置的静态列表。
/// 排班结果按「弹幕集合 + 画面尺寸 + 字号/行高/速度/轨道数/合并开关」缓存，30Hz 刷新只做二分区间过滤。
/// 不使用 DemoData 或编造的发送者，只渲染接口返回的真实弹幕。
struct DanmakuOverlay: View {
    let items: [DanmakuItem]
    /// 由 PlayerView 的 AVPlayer 周期时间回调（addPeriodicTimeObserver）更新，暂停时不再前进。
    let time: Double

    @State private var selected: DanmakuItem?
    @State private var cache = ScheduleCache()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Scheduled: Identifiable {
        let id: Int64
        let item: DanmakuItem
        let lane: Int
        let width: CGFloat
        let start: Double
        let duration: Double
    }

    /// 预排班缓存：只有输入签名变化时才重新排序与分配轨道。
    private final class ScheduleCache {
        struct Key: Equatable {
            let count: Int
            let idSum: Int64
            let width: Int
            let height: Int
            let fontSize: Double
            let lineHeight: Double
            let speed: Double
            let lanes: Int
            let merge: Bool
            let blockKey: String
        }

        private var key: Key?
        private(set) var entries: [Scheduled] = []
        private(set) var maxDuration: Double = 10

        func entries(
            items: [DanmakuItem],
            size: CGSize,
            fontSize: Double,
            lineHeight: Double,
            speed: Double,
            lanes: Int,
            merge: Bool,
            blockKey: String,
            topInset: CGFloat,
            scrollingTop: CGFloat,
            bottomCenterY: CGFloat
        ) -> [Scheduled] {
            var idSum: Int64 = 0
            for item in items { idSum = idSum &+ item.id }
            let newKey = Key(
                count: items.count,
                idSum: idSum,
                width: Int(size.width.rounded()),
                height: Int(size.height.rounded()),
                fontSize: fontSize,
                lineHeight: lineHeight,
                speed: speed,
                lanes: lanes,
                merge: merge,
                blockKey: blockKey
            )
            if newKey == key { return entries }

            let sorted = items.sorted { $0.time < $1.time }
            var laneFreeAt = [Double](repeating: 0, count: max(lanes, 1))
            var topFreeAt: Double = 0
            var bottomFreeAt: Double = 0
            var seen = Set<String>()
            var result: [Scheduled] = []
            result.reserveCapacity(min(sorted.count, 400))
            let gap: Double = 24
            var longest: Double = 4

            for item in sorted {
                if merge && !seen.insert(item.content).inserted { continue }
                let width = max(48, CGFloat(item.content.count) * fontSize * 1.05 + 16)
                switch item.mode {
                case .scrolling:
                    var lane: Int?
                    for index in 0..<max(lanes, 1) where laneFreeAt[index] <= item.time {
                        lane = index
                        break
                    }
                    guard let lane else { continue }
                    laneFreeAt[lane] = item.time + (Double(width) + gap) / speed
                    let duration = (Double(size.width) + Double(width)) / speed
                    longest = max(longest, duration)
                    result.append(Scheduled(id: item.id, item: item, lane: lane, width: width, start: item.time, duration: duration))
                case .top:
                    guard topFreeAt <= item.time else { continue }
                    topFreeAt = item.time + 4
                    result.append(Scheduled(id: item.id, item: item, lane: 0, width: width, start: item.time, duration: 4))
                case .bottom:
                    guard bottomFreeAt <= item.time else { continue }
                    bottomFreeAt = item.time + 4
                    result.append(Scheduled(id: item.id, item: item, lane: 0, width: width, start: item.time, duration: 4))
                case .unsupported, .advanced:
                    continue
                }
            }
            key = newKey
            entries = result
            maxDuration = longest
            return result
        }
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

    /// 取缓存中的预排班结果（输入未变时零排序、零轨道分配）。
    private func scheduledEntries(in size: CGSize) -> [Scheduled] {
        guard size.width > 0, size.height > 0, !items.isEmpty else { return [] }
        let fontSize = SettingsStore.shared.danmakuFontSize
        let speed = 76.0 * max(0.1, SettingsStore.shared.danmakuSpeed)
        let metrics = layout(in: size)
        // 弹幕屏蔽规则（设置 → 弹幕设置）：关键词 + 正则；规则或输入变化时缓存键随之变化，立即重新排班
        let blockKeywords = SettingsStore.shared.danmakuBlockKeywords
        let blockRegex = SettingsStore.shared.danmakuBlockRegex
        let blockWeight = SettingsStore.shared.danmakuWeight
        let blockTypes = SettingsStore.shared.danmakuBlockTypes
        let syncedRules = SettingsStore.shared.danmakuSyncedRules
        let selfUID = AccountStore.shared.isSignedIn ? AccountStore.shared.profile.mid : 0
        let blockKey = [
            blockKeywords, blockRegex, "\(blockWeight)",
            blockTypes.sorted().map(String.init).joined(separator: ","),
            syncedRules.map { "\($0.type):\($0.filter)" }.joined(separator: "|"),
            "\(selfUID)",
        ].joined(separator: "\u{1F}")
        let visible = DanmakuBlockFilter.apply(
            items,
            keywords: blockKeywords,
            regexPattern: blockRegex,
            weight: blockWeight,
            blockTypes: blockTypes,
            syncedRules: syncedRules,
            selfUID: selfUID
        )
        return cache.entries(
            items: visible,
            size: size,
            fontSize: fontSize,
            lineHeight: Double(metrics.lineHeight),
            speed: speed,
            lanes: metrics.scrollingLanes,
            merge: SettingsStore.shared.danmakuMerge,
            blockKey: blockKey,
            topInset: metrics.topInset,
            scrollingTop: metrics.scrollingTop,
            bottomCenterY: metrics.bottomCenterY
        )
    }

    /// 二分定位 start >= value 的第一条
    private func lowerBound(_ entries: [Scheduled], startAtLeast value: Double) -> Int {
        var low = 0
        var high = entries.count
        while low < high {
            let mid = (low + high) / 2
            if entries[mid].start < value { low = mid + 1 } else { high = mid }
        }
        return low
    }

    /// 仅取当前时刻活跃的弹幕：按 start 二分到 [now - maxDuration, now]，再逐条检查结束时间。
    private func activeEntries(in size: CGSize, now: Double) -> [Scheduled] {
        let all = scheduledEntries(in: size)
        guard !all.isEmpty else { return [] }
        let maxDuration = cache.maxDuration
        var index = lowerBound(all, startAtLeast: now - maxDuration - 0.01)
        var active: [Scheduled] = []
        while index < all.count {
            let entry = all[index]
            if entry.start > now { break }
            if now <= entry.start + entry.duration {
                active.append(entry)
            }
            index += 1
        }
        return active
    }

    // MARK: - 滚动渲染

    private func scrollingLayer(in size: CGSize, now: Double) -> some View {
        let fontSize = SettingsStore.shared.danmakuFontSize
        let metrics = layout(in: size)
        let active = activeEntries(in: size, now: now)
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
        // 设置里的「弹幕颜色」：非默认白色时作为全局覆盖色；默认白色保留 B 站弹幕自带颜色
        let overrideHex = SettingsStore.shared.danmakuColorHex.uppercased()
        let baseColor = (overrideHex.isEmpty || overrideHex == "#FFFFFF")
            ? colorFromHex(String(format: "#%06X", item.color))
            : colorFromHex(overrideHex)
        let color = baseColor.opacity(SettingsStore.shared.danmakuOpacity)
        return Text(item.content)
            .font(.system(size: fontSize, weight: SettingsStore.shared.danmakuBold ? .bold : .semibold))
            .foregroundStyle(color)
            .shadow(color: .black.opacity(0.85), radius: 2, y: 1)
            .lineLimit(1)
            .fixedSize()
            .contentShape(Rectangle())
            .onTapGesture {
                if SettingsStore.shared.danmakuTapEnabled {
                    selected = item
                }
            }
    }

    // MARK: - Reduce Motion：静态列表

    private func staticActive(in size: CGSize, now: Double) -> [DanmakuItem] {
        let all = scheduledEntries(in: size)
        var active: [DanmakuItem] = []
        var index = lowerBound(all, startAtLeast: now - 4.0)
        while index < all.count, active.count < laneCount {
            let entry = all[index]
            if entry.start > now { break }
            active.append(entry.item)
            index += 1
        }
        return active
    }

    @ViewBuilder
    private func staticList(in size: CGSize, now: Double) -> some View {
        let active = staticActive(in: size, now: now)
        VStack(alignment: .leading, spacing: 4) {
            ForEach(active) { item in
                danmakuText(item, fontSize: SettingsStore.shared.danmakuFontSize)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.top, 52)
    }

    // MARK: - 点击面板（仅保留真实可用的操作）

    @ViewBuilder
    private func actionPanel(for item: DanmakuItem) -> some View {
        GlassCard(cornerRadius: 18) {
            VStack(spacing: 8) {
                Text(item.content)
                    .font(.caption.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)

                HStack(spacing: 8) {
                    panelButton("复制", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = item.content
                        selected = nil
                    }
                    panelButton("关闭", systemImage: "xmark") {
                        selected = nil
                    }
                }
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
            .liquidGlassButton(.capsule, insetY: 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

/// 弹幕屏蔽规则：本地关键词/正则 + 云端同步规则 + 智能云屏蔽等级 + 按类型屏蔽 + midHash 用户屏蔽。
enum DanmakuBlockFilter {
    static func keywords(from raw: String) -> [String] {
        raw.split(whereSeparator: { $0 == "," || $0 == "，" || $0 == " " || $0 == "\n" || $0 == "、" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    static func regexes(from raw: String) -> [NSRegularExpression] {
        raw.split(separator: "\n")
            .map { String($0) }
            .filter { !$0.isEmpty }
            .compactMap { pattern in (try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])) }
    }

    static func apply(
        _ items: [DanmakuItem],
        keywords rawKeywords: String,
        regexPattern rawRegex: String,
        weight: Int = 0,
        blockTypes: Set<Int> = [],
        syncedRules: [DanmakuFilterRule] = [],
        selfUID: Int = 0
    ) -> [DanmakuItem] {
        var keywords = keywords(from: rawKeywords)
        var regexPatterns = rawRegex.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
        var blockedHashes: Set<String> = []
        for rule in syncedRules {
            switch rule.type {
            case 0: keywords.append(rule.filter)
            case 1: regexPatterns.append(rule.filter)
            case 2: blockedHashes.insert(rule.filter)
            default: break
            }
        }
        let regexes = regexPatterns.compactMap { raw -> NSRegularExpression? in
            // PiliPlus 规则格式 /pattern/（忽略大小写）
            let pattern = raw.hasPrefix("/") && raw.hasSuffix("/") && raw.count > 2
                ? String(raw.dropFirst().dropLast()) : raw
            return try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        }
        let ownHash = selfUID > 0 ? DanmakuCRC32.hex("\(selfUID)") : ""
        guard !keywords.isEmpty || !regexes.isEmpty || weight > 0 || !blockTypes.isEmpty || !blockedHashes.isEmpty else {
            return items
        }
        return items.filter { item in
            // 跳过自己发的弹幕
            if !ownHash.isEmpty, item.midHash == ownHash { return true }
            if weight > 0, item.weight < weight { return false }
            if blockTypes.contains(2), item.mode == .scrolling { return false }
            if blockTypes.contains(5), item.mode == .top { return false }
            if blockTypes.contains(4), item.mode == .bottom { return false }
            if blockTypes.contains(6), item.colorful { return false }
            if blockTypes.contains(7), item.modeRaw == 7 { return false }
            if !blockedHashes.isEmpty, blockedHashes.contains(item.midHash) { return false }
            if keywords.contains(where: { item.content.localizedCaseInsensitiveContains($0) }) { return false }
            for regex in regexes {
                let range = NSRange(location: 0, length: (item.content as NSString).length)
                if regex.firstMatch(in: item.content, options: [], range: range) != nil { return false }
            }
            return true
        }
    }
}
