import SwiftUI
import UIKit
import QuartzCore
import AVFoundation

/// 单视图 CADisplayLink 弹幕画布。
/// - 滚动过程不触发任何 SwiftUI body 重算：唯一 UIView 在 displayLink 回调里读 AVPlayer 时间并一次绘制。
/// - 排班计算与 NSAttributedString 构建全部在后台串行队列预建（`ScheduleWorker`），
///   主线程只把不可变 `Snapshot` 引用原子替换；`draw()` / `layoutSubviews()` 绝不在主线程同步重建。
/// - 尺寸未变化时不重建；横竖屏尺寸变化时旧快照按当前 bounds 继续绘制直到新快照就绪，切换不闪断。
struct DanmakuCanvas: UIViewRepresentable {
    let items: [DanmakuItem]
    let player: AVPlayer
    let onTap: (DanmakuItem) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> DanmakuCanvasView {
        let view = DanmakuCanvasView(frame: .zero)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.contentMode = .redraw
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.update(items: items, player: player, onTap: onTap)
        return view
    }

    func updateUIView(_ uiView: DanmakuCanvasView, context: Context) {
        uiView.update(items: items, player: player, onTap: onTap)
    }

    final class Coordinator {}
}

private struct DanmakuScheduleKey: Equatable {
    let count: Int
    let idSum: Int64
    let width: Int
    let height: Int
    let fontSize: Double
    let lineHeight: Double
    let speed: Double
    let lanes: Int
    let merge: Bool
    let styleKey: String
    let blockKey: String
}

/// 从 SettingsStore 在主线程一次性读出的纯值设置快照，供后台排班安全使用。
private struct DanmakuSettingsSnapshot {
    let fontSize: CGFloat
    let bold: Bool
    let colorHex: String
    let opacity: Double
    let lineHeightFactor: Double
    let speed: Double
    let areaLanes: Int
    let merge: Bool
    let keywords: String
    let regex: String
    let weight: Int
    let blockTypes: Set<Int>
    let syncedRules: [DanmakuFilterRule]
    let selfUID: Int

    var styleKey: String { "\(fontSize)|\(bold)|\(colorHex)|\(opacity)" }

    var blockKey: String {
        [
            keywords, regex, "\(weight)",
            blockTypes.sorted().map(String.init).joined(separator: ","),
            syncedRules.map { "\($0.type):\($0.filter)" }.joined(separator: "|"),
            "\(selfUID)",
        ].joined(separator: "\u{1F}")
    }
}

/// 后台排班器：只在专用串行队列上调用。按字体/颜色/透明度缓存属性串，尺寸变化只重算轨道。
private final class DanmakuScheduleWorker {
    struct CachedText {
        let text: NSAttributedString
        let width: CGFloat
        let height: CGFloat
    }

    struct Snapshot {
        let key: DanmakuScheduleKey
        let entries: [Entry]
        let maxDurationAtBuiltWidth: Double
        let maxItemWidth: Double
        let builtWidth: CGFloat
    }

    struct Entry {
        let item: DanmakuItem
        let lane: Int
        let width: CGFloat
        let start: Double
        let fixedDuration: Double
        let text: NSAttributedString
        let height: CGFloat
        let isScrolling: Bool
    }

    private var textCache: [Int64: CachedText] = [:]
    private var cacheStyleKey = ""

    func build(items: [DanmakuItem], size: CGSize, settings: DanmakuSettingsSnapshot, key: DanmakuScheduleKey) -> Snapshot {
        if cacheStyleKey != settings.styleKey {
            textCache.removeAll()
            cacheStyleKey = settings.styleKey
        }
        let font = UIFont.systemFont(ofSize: settings.fontSize, weight: settings.bold ? .bold : .semibold)

        let visible = DanmakuBlockFilter.apply(
            items,
            keywords: settings.keywords,
            regexPattern: settings.regex,
            weight: settings.weight,
            blockTypes: settings.blockTypes,
            syncedRules: settings.syncedRules,
            selfUID: settings.selfUID
        )
        let sorted = visible.sorted { $0.time < $1.time }
        let laneCount = max(settings.areaLanes, 1)
        var laneFreeAt = [Double](repeating: 0, count: laneCount)
        var topFreeAt: Double = 0
        var bottomFreeAt: Double = 0
        var seen = Set<String>()
        var result: [Entry] = []
        result.reserveCapacity(min(sorted.count, 400))
        let gap: Double = 24
        let builtWidth = max(size.width, 1)
        var longest: Double = 4
        var maxItemWidth: Double = 48

        for item in sorted {
            if settings.merge && !seen.insert(item.content).inserted { continue }
            let cached: CachedText
            if let hit = textCache[item.id], hit.text.string == item.content {
                cached = hit
            } else {
                let overrideHex = settings.colorHex.uppercased()
                let uiColor: UIColor
                if overrideHex.isEmpty || overrideHex == "#FFFFFF" {
                    uiColor = UIColor(
                        red: CGFloat((item.color >> 16) & 0xFF) / 255,
                        green: CGFloat((item.color >> 8) & 0xFF) / 255,
                        blue: CGFloat(item.color & 0xFF) / 255,
                        alpha: CGFloat(settings.opacity)
                    )
                } else {
                    uiColor = UIColor(colorFromHex(overrideHex)).withAlphaComponent(CGFloat(settings.opacity))
                }
                let text = NSAttributedString(string: item.content, attributes: [
                    .font: font, .foregroundColor: uiColor,
                ])
                let measured = text.size()
                let built = CachedText(text: text, width: measured.width, height: measured.height)
                textCache[item.id] = built
                cached = built
            }
            let width = max(48, cached.width + 8)
            maxItemWidth = max(maxItemWidth, Double(width))
            switch item.mode {
            case .scrolling:
                guard let lane = (0..<laneCount).first(where: { laneFreeAt[$0] <= item.time }) else { continue }
                laneFreeAt[lane] = item.time + (Double(width) + gap) / settings.speed
                let duration = (Double(builtWidth) + Double(width)) / settings.speed
                longest = max(longest, duration)
                result.append(Entry(item: item, lane: lane, width: width, start: item.time, fixedDuration: 0, text: cached.text, height: cached.height, isScrolling: true))
            case .top:
                guard topFreeAt <= item.time else { continue }
                topFreeAt = item.time + 4
                result.append(Entry(item: item, lane: 0, width: width, start: item.time, fixedDuration: 4, text: cached.text, height: cached.height, isScrolling: false))
            case .bottom:
                guard bottomFreeAt <= item.time else { continue }
                bottomFreeAt = item.time + 4
                result.append(Entry(item: item, lane: 0, width: width, start: item.time, fixedDuration: 4, text: cached.text, height: cached.height, isScrolling: false))
            case .unsupported, .advanced:
                continue
            }
        }
        return Snapshot(
            key: key,
            entries: result,
            maxDurationAtBuiltWidth: longest,
            maxItemWidth: maxItemWidth,
            builtWidth: builtWidth
        )
    }
}

private final class WeakBox<T: AnyObject> {
    weak var value: T?
    init(_ value: T) { self.value = value }
}

final class DanmakuCanvasView: UIView {
    private typealias Entry = DanmakuScheduleWorker.Entry
    private typealias Snapshot = DanmakuScheduleWorker.Snapshot

    private var items: [DanmakuItem] = []
    private var player: AVPlayer?
    private var timeObserver: Any?
    /// AVPlayer 时钟缓存：周期观察者写入，displayLink 内按播放速率插值；
    /// draw() 只读插值结果，绝不在 CoreAnimation display 提交期调用 player.currentTime()（旋转重配置时会阻塞 ~58ms）
    private var clockSeconds: Double = 0
    private var clockWall: CFTimeInterval = 0
    private var renderTime: Double = 0
    private var rateObservation: NSKeyValueObservation?
    private var onTap: ((DanmakuItem) -> Void)?
    private var displayLink: CADisplayLink?

    /// 只在主线程读写的已就绪快照；后台构建完成后通过 DispatchQueue.main.async 原子替换
    private var currentSnapshot: Snapshot?
    private var lastRequestedKey: DanmakuScheduleKey?
    private var generation: Int = 0
    private var pendingBuildWork: DispatchWorkItem?
    private let buildQueue = DispatchQueue(label: "com.byteat.biliplus.danmaku.schedule", qos: .userInitiated)
    private let worker = DanmakuScheduleWorker()
    private var lastAppliedRange: CAFrameRateRange?

#if DEBUG
    // 帧率/绘制耗时统计（仅 Debug + --perf-probe 输出）
    private var frameCount = 0
    private var fpsWindowStart: CFTimeInterval = 0
    private var lastLinkTimestamp: CFTimeInterval = 0
    private var drawCalls = 0
    private var drawTotalMs: Double = 0
    private var maxDrawMs: Double = 0
    private var activeCount = 0
#endif

    private var isDanmakuVisible: Bool {
        SettingsStore.shared.danmakuEnabled && PlayerStore.shared.showDanmaku && !items.isEmpty
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.cancelsTouchesInView = false
        addGestureRecognizer(tap)
        NotificationCenter.default.addObserver(
            self, selector: #selector(frameRateDidChange),
            name: .biliPlusDanmakuFrameRateDidChange, object: nil
        )
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let timeObserver, let player { player.removeTimeObserver(timeObserver) }
        rateObservation?.invalidate()
        displayLink?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    func update(items: [DanmakuItem], player: AVPlayer, onTap: @escaping (DanmakuItem) -> Void) {
        let itemsChanged = self.items.count != items.count || self.items.first?.id != items.first?.id
            || self.items.last?.id != items.last?.id
        self.items = items
        self.onTap = onTap
        if self.player !== player {
            if let timeObserver, let old = self.player { old.removeTimeObserver(timeObserver) }
            rateObservation?.invalidate()
            self.player = player
            // 新建画布立即读取当前播放位置作为首帧时钟；暂停时 displayLink 不会启动，
            // 不能把 renderTime 留在 0（否则切换横竖屏后弹幕消失）
            let current = player.currentTime().seconds
            clockSeconds = current.isFinite ? current : 0
            renderTime = clockSeconds
            clockWall = CFAbsoluteTimeGetCurrent()
            timeObserver = player.addPeriodicTimeObserver(
                forInterval: CMTime(value: 1, timescale: 4),
                queue: .main
            ) { [weak self] time in
                guard let self, time.seconds.isFinite, time.seconds >= 0 else { return }
                self.clockSeconds = time.seconds
                self.clockWall = CFAbsoluteTimeGetCurrent()
            }
            rateObservation = player.observe(\.rate, options: [.new]) { [weak self] _, _ in
                DispatchQueue.main.async { self?.syncDisplayLink() }
            }
        }
        if itemsChanged { lastRequestedKey = nil }
        requestScheduleBuildIfNeeded()
        syncDisplayLink()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // 只防抖请求后台预建（尺寸未变直接返回），不同步构建、不额外触发非帧对齐重绘（重绘完全交给 displayLink）
        requestScheduleBuildIfNeeded()
        syncDisplayLink()
    }

    // MARK: - CADisplayLink 与帧率区间

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // 被 fullScreenCover 覆盖时从 window 移除：立即暂停 displayLink，避免底层详情页弹幕白跑耗电
        if window != nil { requestScheduleBuildIfNeeded() }
        syncDisplayLink()
    }

    private func syncDisplayLink() {
        let shouldRun = isDanmakuVisible && (player?.rate != 0) && window != nil
        if !shouldRun {
            displayLink?.isPaused = true
            // 暂停状态下新建/重新挂载的画布也要画出当前时间点的弹幕：
            // 同步一次时钟并主动触发一次绘制，不依赖 displayLink 回调
            if isDanmakuVisible, window != nil, let player, player.rate == 0 {
                let current = player.currentTime().seconds
                if current.isFinite { renderTime = current }
                setNeedsDisplay()
            }
            return
        }
        if displayLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
            link.preferredFrameRateRange = DanmakuFrameRate.shared.range
            lastAppliedRange = link.preferredFrameRateRange
            link.add(to: .main, forMode: .common)
            displayLink = link
#if DEBUG
            fpsWindowStart = 0
            lastLinkTimestamp = 0
            frameCount = 0
            if ProcessInfo.processInfo.arguments.contains("--perf-probe") {
                NSLog("%@", "[DanmakuFPS] displayLink started maxScreenFPS=\(window?.windowScene?.screen.maximumFramesPerSecond ?? 60)")
            }
#endif
        }
        applyFrameRatePolicy()
        displayLink?.isPaused = false
    }

    private func applyFrameRatePolicy() {
        guard let link = displayLink else { return }
        let range = DanmakuFrameRate.shared.range
        let preferred = range.preferred ?? 0
        if lastAppliedRange?.preferred != preferred || lastAppliedRange?.maximum != range.maximum {
            link.preferredFrameRateRange = range
            lastAppliedRange = range
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--perf-probe") {
                NSLog("%@", "[DanmakuFPS] preferredRange=\(Int(range.minimum))..\(Int(range.maximum)) pref=\(Int(preferred))")
            }
#endif
        }
    }

    @objc private func frameRateDidChange() {
        Task { @MainActor in
            self.applyFrameRatePolicy()
            self.syncDisplayLink()
        }
    }

    @objc private func tick(_ link: CADisplayLink) {
        applyFrameRatePolicy()
        // 直接读取 AVPlayer 的帧级时间：此前每 66.7ms 一次的 periodic observer 会把
        // clockSeconds 台阶式重置，插值在采样点之间反复微跳，肉眼看到弹幕一顿一顿。
        // 在 displayLink 回调（非 CoreAnimation display 提交期）读取 currentTime 不会阻塞旋转合成。
        if let player {
            let exact = player.currentTime().seconds
            if exact.isFinite, exact >= 0 {
                clockSeconds = exact
                clockWall = CFAbsoluteTimeGetCurrent()
                renderTime = exact
            } else if clockWall > 0 {
                let rate = max(Double(player.rate), 0)
                renderTime = clockSeconds + (CFAbsoluteTimeGetCurrent() - clockWall) * rate
            }
        }
        setNeedsDisplay()
#if DEBUG
        if fpsWindowStart == 0 {
            fpsWindowStart = link.timestamp
            lastLinkTimestamp = link.timestamp
        }
        frameCount += 1
        if ProcessInfo.processInfo.arguments.contains("--perf-probe") {
            let dt = link.timestamp - fpsWindowStart
            if dt >= 1.0 {
                let fps = Double(frameCount) / dt
                let avgDraw = drawCalls > 0 ? drawTotalMs / Double(drawCalls) : 0
                let stepMs = link.timestamp - lastLinkTimestamp
                NSLog("%@", "[DanmakuFPS] fps=\(String(format: "%.1f", fps)) stepMs=\(String(format: "%.1f", stepMs * 1000)) pref=\(Int(link.preferredFrameRateRange.preferred ?? 0)) active=\(activeCount) drawAvgMs=\(String(format: "%.2f", avgDraw)) drawMaxMs=\(String(format: "%.2f", maxDrawMs)) main=\(Thread.isMainThread)")
                frameCount = 0
                fpsWindowStart = link.timestamp
                drawCalls = 0
                drawTotalMs = 0
                maxDrawMs = 0
            }
            lastLinkTimestamp = link.timestamp
        }
#endif
    }

    // MARK: - 后台排班预建（主线程只换引用）

    private func metrics(for size: CGSize, fontSize: CGFloat) -> (topInset: CGFloat, lineHeight: CGFloat, scrollingTop: CGFloat, lanes: Int, bottomCenterY: CGFloat) {
        let s = SettingsStore.shared
        let lineHeight = fontSize * CGFloat(s.danmakuLineHeight)
        // 横向滚动弹幕从画面顶部附近开始，弹幕很少时也不落在中部
        let topInset: CGFloat = 10
        let bottomCenterY = size.height - 6 - lineHeight / 2
        let scrollingTop = topInset + 4
        let areaLanes: Int
        switch s.danmakuArea {
        case .full: areaLanes = 5
        case .half: areaLanes = 3
        case .quarter: areaLanes = 2
        }
        let fit = max(1, Int((bottomCenterY - lineHeight / 2 - 2 - scrollingTop) / max(lineHeight, 1)))
        return (topInset, lineHeight, scrollingTop, min(areaLanes, fit), bottomCenterY)
    }

    private func requestScheduleBuildIfNeeded() {
        guard isDanmakuVisible, bounds.width > 0, bounds.height > 0, !items.isEmpty else { return }
        let s = SettingsStore.shared
        let settings = DanmakuSettingsSnapshot(
            fontSize: CGFloat(s.danmakuFontSize),
            bold: s.danmakuBold,
            colorHex: s.danmakuColorHex,
            opacity: s.danmakuOpacity,
            lineHeightFactor: s.danmakuLineHeight,
            speed: 76.0 * max(0.1, s.danmakuSpeed),
            areaLanes: metrics(for: bounds.size, fontSize: CGFloat(s.danmakuFontSize)).lanes,
            merge: s.danmakuMerge,
            keywords: s.danmakuBlockKeywords,
            regex: s.danmakuBlockRegex,
            weight: s.danmakuWeight,
            blockTypes: s.danmakuBlockTypes,
            syncedRules: s.danmakuSyncedRules,
            selfUID: AccountStore.shared.isSignedIn ? AccountStore.shared.profile.mid : 0
        )
        let m = metrics(for: bounds.size, fontSize: settings.fontSize)
        var idSum: Int64 = 0
        for item in items { idSum = idSum &+ item.id }
        let key = DanmakuScheduleKey(
            count: items.count, idSum: idSum,
            width: Int(bounds.width.rounded()), height: Int(bounds.height.rounded()),
            fontSize: Double(settings.fontSize), lineHeight: Double(m.lineHeight), speed: settings.speed,
            lanes: m.lanes, merge: settings.merge, styleKey: settings.styleKey, blockKey: settings.blockKey
        )
        if key == lastRequestedKey { return }
        // 若当前已就绪快照对应同一 key（如后台刚回来过），也不再重复排班
        if let snap = currentSnapshot, snap.key == key {
            lastRequestedKey = key
            return
        }
        pendingBuildWork?.cancel()
        lastRequestedKey = key
        generation &+= 1
        let gen = generation
        let snapshotItems = items
        let size = CGSize(width: key.width, height: key.height)
        let worker = self.worker
        let weakSelf = WeakBox(self)
        let work = DispatchWorkItem { [worker] in
            let t0 = CFAbsoluteTimeGetCurrent()
            let built = worker.build(items: snapshotItems, size: size, settings: settings, key: key)
            let buildMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000
            DispatchQueue.main.async {
                guard let self = weakSelf.value, self.generation == gen else { return }
                self.currentSnapshot = built
                if self.player?.rate == 0, self.isDanmakuVisible, self.window != nil {
                    let current = self.player?.currentTime().seconds ?? self.renderTime
                    self.renderTime = current.isFinite ? current : self.renderTime
                    self.setNeedsDisplay()
                }
#if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--perf-probe") {
                    NSLog("%@", "[DanmakuBuild] backgroundDone key=\(key.width)x\(key.height) entries=\(built.entries.count) buildMs=\(String(format: "%.1f", buildMs))")
                }
#endif
            }
        }
        pendingBuildWork = work
        // 60ms 防抖：横竖屏连续尺寸过渡只构建稳定后的最终尺寸，跳过中间态
        buildQueue.asyncAfter(deadline: .now() + 0.06, execute: work)
    }

    private func lowerBound(_ entries: [Entry], _ value: Double) -> Int {
        var low = 0
        var high = entries.count
        while low < high {
            let mid = (low + high) / 2
            if entries[mid].start < value { low = mid + 1 } else { high = mid }
        }
        return low
    }

    /// 主线程纯读取：不做排序、不建属性串；滚动持续时长按当前 bounds.width 实时换算，尺寸过渡连续。
    private func activeEntries(now: Double, in size: CGSize) -> [Entry] {
        guard let snap = currentSnapshot else { return [] }
        let speed = max(1, (snap.key.speed))
        let maxDurationNow = max(snap.maxDurationAtBuiltWidth, (Double(size.width) + snap.maxItemWidth) / speed)
        var index = lowerBound(snap.entries, now - maxDurationNow - 0.01)
        var active: [Entry] = []
        while index < snap.entries.count {
            let entry = snap.entries[index]
            if entry.start > now { break }
            let duration = entry.isScrolling ? (Double(size.width) + Double(entry.width)) / speed : entry.fixedDuration
            if now <= entry.start + duration { active.append(entry) }
            index += 1
        }
        return active
    }

    private typealias LayoutMetrics = (topInset: CGFloat, lineHeight: CGFloat, scrollingTop: CGFloat, lanes: Int, bottomCenterY: CGFloat)

    private func frameOf(_ entry: Entry, now: Double, in size: CGSize, metrics m: LayoutMetrics) -> CGRect {
        let top: CGFloat
        let x: CGFloat
        switch entry.item.mode {
        case .top:
            top = m.topInset
            x = (size.width - entry.width) / 2
        case .bottom:
            top = m.bottomCenterY - entry.height / 2
            x = (size.width - entry.width) / 2
        default:
            let speed = max(1, currentSnapshot?.key.speed ?? 76)
            let duration = (Double(size.width) + Double(entry.width)) / speed
            let progress = (now - entry.start) / max(duration, 0.1)
            let travel = Double(size.width) + Double(entry.width)
            x = size.width - CGFloat(progress) * CGFloat(travel)
            top = min(m.scrollingTop + CGFloat(entry.lane) * m.lineHeight, size.height - m.lineHeight - 2)
        }
        return CGRect(x: x, y: top, width: entry.width, height: max(entry.height, m.lineHeight))
    }

    // MARK: - 逐帧绘制（零重建）

    override func draw(_ rect: CGRect) {
        let drawStart = CFAbsoluteTimeGetCurrent()
#if DEBUG
        defer {
            if ProcessInfo.processInfo.arguments.contains("--perf-probe") {
                let ms = (CFAbsoluteTimeGetCurrent() - drawStart) * 1000
                drawCalls += 1
                drawTotalMs += ms
                if ms > maxDrawMs { maxDrawMs = ms }
            }
        }
#endif
        _ = drawStart
        guard isDanmakuVisible, bounds.width > 0, bounds.height > 0,
              let ctx = UIGraphicsGetCurrentContext(),
              currentSnapshot != nil else { return }
        let seconds = renderTime
        guard seconds.isFinite, seconds >= 0 else { return }
        let active = activeEntries(now: seconds, in: bounds.size)
#if DEBUG
        activeCount = active.count
#endif
        guard !active.isEmpty else { return }
        // 整层只设置一次阴影，避免逐条离屏阴影合成
        ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: UIColor.black.withAlphaComponent(0.85).cgColor)
        let fontSize = CGFloat(currentSnapshot?.key.fontSize ?? Double(SettingsStore.shared.danmakuFontSize))
        let m = metrics(for: bounds.size, fontSize: fontSize)
        for entry in active {
            entry.text.draw(at: frameOf(entry, now: seconds, in: bounds.size, metrics: m).origin)
        }
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard SettingsStore.shared.danmakuTapEnabled,
              recognizer.state == .ended else { return }
        let seconds = renderTime
        guard seconds.isFinite else { return }
        let point = recognizer.location(in: self)
        let fontSize = CGFloat(currentSnapshot?.key.fontSize ?? Double(SettingsStore.shared.danmakuFontSize))
        let m = metrics(for: bounds.size, fontSize: fontSize)
        for entry in activeEntries(now: seconds, in: bounds.size).reversed() {
            if frameOf(entry, now: seconds, in: bounds.size, metrics: m).contains(point) {
                onTap?(entry.item)
                return
            }
        }
    }
}
