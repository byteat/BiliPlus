import SwiftUI
import UIKit
import Foundation

/// 弹幕层：正常滚动走单视图 `DanmakuCanvas`（CADisplayLink + CoreText，不触发 SwiftUI 每帧 body 重算）；
/// Reduce Motion 走静态列表。点击弹幕的操作面板仍由 SwiftUI 承载。
/// 不使用 DemoData 或编造的发送者，只渲染接口返回的真实弹幕。
struct DanmakuOverlay: View {
    let items: [DanmakuItem]

    @State private var selected: DanmakuItem?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                if reduceMotion {
                    GeometryReader { geo in
                        staticList(in: geo.size, now: PlayerStore.shared.position)
                    }
                } else {
                    DanmakuCanvas(items: items, player: PlayerStore.shared.player) { item in
                        selected = item
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            if let selected {
                actionPanel(for: selected)
            }
        }
        .animation(reduceMotion ? nil : MotionToken.ui, value: selected?.id)
    }

    private func danmakuText(_ item: DanmakuItem, fontSize: Double) -> some View {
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
        guard !items.isEmpty else { return [] }
        let speed = 76.0 * max(0.1, SettingsStore.shared.danmakuSpeed)
        let visible = DanmakuBlockFilter.apply(
            items,
            keywords: SettingsStore.shared.danmakuBlockKeywords,
            regexPattern: SettingsStore.shared.danmakuBlockRegex,
            weight: SettingsStore.shared.danmakuWeight,
            blockTypes: SettingsStore.shared.danmakuBlockTypes,
            syncedRules: SettingsStore.shared.danmakuSyncedRules,
            selfUID: AccountStore.shared.isSignedIn ? AccountStore.shared.profile.mid : 0
        )
        let sorted = visible.filter { $0.time <= now && $0.time >= now - 4 }.sorted { $0.time < $1.time }
        _ = (size, speed)
        return Array(sorted.prefix(laneCount))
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
