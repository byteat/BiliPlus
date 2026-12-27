import UIKit

/// PiliPlus 播放页滑动手势状态机的原生等价实现。
///
/// 参考源码（只读参考，未复制代码）：
/// - `lib/plugin/pl_player/view/view.dart` 895–1090 行 `_onPanStart/_onPanUpdate/_onHorizontalDrag*`
/// - `lib/plugin/pl_player/controller.dart` 489–495 行 `sliderScale`（seekLevel）
///
/// 行为规则（与 PiliPlus 一致）：
/// - 手势类型用「累计位移」一次性定型：dx > 3*dy → 横向 seek；dy > 3*dx → 按实时触摸点
///   水平位置分三区（左 1/3 亮度、中 1/3 全屏切换手势、右 1/3 音量）。
/// - seek 步进：seekLevel = sliderDuration(90s)*1000ms / 视图宽（每滑满一屏宽 = 90s）；
///   拖动中只更新预览位置（seekToPos），松手才真正 seek 并触觉反馈。
/// - 顶部取消区：竖向距顶 12.5% 高度且横向在左右 12.5% 边缘内时，横向拖动显示
///   「松开手指，取消进退」（1.5s 淡出），松手在该区取消本次 seek，离开该区恢复。
/// - 亮度满程 = 3 倍视图高；音量满程 = 0.5 倍视图高（PiliPlus 原值）；音量步进 20ms 节流。
/// - 中区竖滑：下滑退出全屏、上滑进入全屏，阈值 2.5pt，一次手势只触发一次。
@MainActor
final class PlayerPanGestureModel: ObservableObject {
    enum GestureType: Equatable {
        case undetermined
        case horizontal
        case left
        case center
        case right
        case centerDown
        case centerUp
    }

    /// 松手时提交的 seek 预览（PiliPlus seekToPos，Duration 毫秒）
    struct SeekPreview {
        let ms: Double
        let cancelZoneActive: Bool
    }

    /// 一条手势输出效果，由视图消费
    enum Effect: Equatable {
        case none
        /// 更新居中提示文本（nil = 清除）
        case hint(String?)
        /// seek 预览位置（秒）
        case seekPreview(Double)
        /// 真正 seek（松手且未在取消区）
        case seekCommit(seconds: Double)
        case brightness(CGFloat)
        case volume(Float)
        /// 中区竖滑触发的全屏开关
        case fullscreen(status: Bool)
        /// seek 提交触觉反馈
        case haptic
    }

    // MARK: - PiliPlus 常量

    /// Pref.sliderDuration 默认 90（绝对模式，秒）→ offset = 90 * 1000ms
    private static let sliderDurationMs: Double = 90 * 1000
    /// kDismissGestureHRatio = 0.125
    private static let dismissGestureHRatio: CGFloat = 0.125
    /// 中区竖滑触发阈值（pt）
    private static let centerThreshold: CGFloat = 2.5
    /// _brightnessLevel = maxHeight * 3
    private static let brightnessLevelFactor: CGFloat = 3
    /// _volumeLevel = maxHeight * 0.5
    private static let volumeLevelFactor: CGFloat = 0.5
    /// 音量步进节流（EasyThrottle 20ms）
    private static let volumeThrottle: TimeInterval = 0.02
    /// 手势定型最小累计位移平方（distanceSquared < 1 忽略）
    private static let typingMinDistanceSquared: CGFloat = 1

    // MARK: - 手势状态（PiliPlus 同名状态）

    private(set) var gestureType: GestureType = .undetermined
    private var initialFocalPoint: CGPoint = .zero
    private var seekLevel: Double = 0
    private var seekBaseMs: Double = 0
    private var topDy: CGFloat = 0
    private var topLeftDx: CGFloat = 0
    private var topRightRx: CGFloat = 0
    private var hasToasted = false
    private var brightnessLevel: CGFloat = 0
    private var brightnessBase: CGFloat = 0
    private var volumeLevel: CGFloat = 0
    private var volumeBase: Float = 0
    private var lastVolumeAt = Date.distantPast
    private var volumeLastApplied: Float = 0
    private var centerTriggered = false

    /// seek 预览（秒）：视图的进度条与 displayedPosition 读取
    @Published private(set) var seekPreviewSeconds: Double?

    // MARK: - 输入（视图把 UIKit pan 事件转成这三个调用）

    /// pan 开始（PiliPlus _onPanStart）
    func panBegan(location: CGPoint) {
        gestureType = .undetermined
        initialFocalPoint = location
    }

    struct Snapshot {
        /// 播放器视图尺寸（maxWidth/maxHeight）
        let size: CGSize
        let durationMs: Double
        let currentPositionMs: Double
        let volume: Float
        let brightness: CGFloat
        let isFullScreen: Bool
        let volumeGestureEnabled: Bool
        let brightnessGestureEnabled: Bool
    }

    /// pan 过程（PiliPlus _onPanUpdate）。translation 为累计位移，location 为实时触摸点。
    func panChanged(translation: CGSize, location: CGPoint, snapshot: Snapshot) -> Effect {
        if gestureType == .undetermined {
            let dx = translation.width
            let dy = translation.height
            NSLog("%@", "[GestureType] typing dx=\(String(format: "%.1f", dx)) dy=\(String(format: "%.1f", dy))")
            if dx * dx + dy * dy < Self.typingMinDistanceSquared { return .none }

            if abs(dx) > 3 * abs(dy) {
                // 横向 seek：记录取消区与 seekLevel（PiliPlus _onHorizontalDragStart）
                topDy = snapshot.size.height * Self.dismissGestureHRatio
                topLeftDx = snapshot.size.width * Self.dismissGestureHRatio
                topRightRx = snapshot.size.width - topLeftDx
                seekLevel = Self.sliderDurationMs / max(snapshot.size.width, 1)
                seekBaseMs = snapshot.currentPositionMs
                gestureType = .horizontal
            } else if abs(dy) > 3 * abs(dx) {
                let sectionWidth = snapshot.size.width / 3
                if location.x < sectionWidth {
                    guard snapshot.brightnessGestureEnabled else { return .none }
                    // 左区：亮度（PiliPlus _setBrightnessGesture）
                    brightnessLevel = snapshot.size.height * Self.brightnessLevelFactor
                    brightnessBase = snapshot.brightness
                    gestureType = .left
                } else if location.x < sectionWidth * 2 {
                    // 中区：全屏切换手势
                    gestureType = .center
                } else {
                    guard snapshot.volumeGestureEnabled else { return .none }
                    // 右区：音量（PiliPlus _setVolumeGesture）
                    volumeLevel = snapshot.size.height * Self.volumeLevelFactor
                    volumeBase = snapshot.volume
                    gestureType = .right
                }
            }
            if gestureType == .undetermined { return .none }
            if gestureType == .horizontal {
                // onSeekStart：预览从当前位置起算
                seekPreviewSeconds = seekBaseMs / 1000
                return .seekPreview(seekPreviewSeconds ?? 0)
            }
            return panChanged(translation: translation, location: location, snapshot: snapshot)
        }

        let dy = translation.height
        switch gestureType {
        case .horizontal:
            // live 模式禁用（BiliPlus 无直播滑动 seek，等价跳过）
            // 顶部取消区：竖向距顶 ≤ 12.5% 且横向在左右 12.5% 边缘内 → 取消本次 seek
            if location.y <= topDy && (location.x >= topRightRx || location.x <= topLeftDx) {
                if !hasToasted {
                    hasToasted = true
                    seekPreviewSeconds = nil
                    return .hint("松开手指，取消进退")
                }
                return .none
            } else if hasToasted {
                hasToasted = false
            }
            // _onHorizontalDragUpdate：posDelta = dx * seekLevel，clamp 到 [0, duration]
            let posDelta = translation.width * seekLevel
            let newPos = min(max(seekBaseMs + posDelta, 0), snapshot.durationMs)
            seekPreviewSeconds = newPos / 1000
            NSLog("%@", "[GestureSeek] type=horizontal dx=\(Int(translation.width)) level=\(String(format: "%.1f", seekLevel)) targetMs=\(Int(newPos))")
            return .seekPreview(newPos / 1000)
        case .left:
            // 亮度：clamp(brightness - dy / level)（上滑变亮）
            let brightness = min(max(brightnessBase - dy / max(brightnessLevel, 1), 0.05), 1)
            NSLog("%@", "[GestureBrightness] level=\(String(format: "%.0f", brightnessLevel)) value=\(Int((brightness * 100).rounded()))%")
            return .brightness(brightness)
        case .right:
            // 音量：clamp(volume - dy / level)（上滑变响），20ms 节流（PiliPlus EasyThrottle）
            let now = Date()
            guard now.timeIntervalSince(lastVolumeAt) >= Self.volumeThrottle else { return .none }
            lastVolumeAt = now
            let volume = min(max(volumeBase - Float(dy / max(volumeLevel, 1)), 0), 1)
            volumeLastApplied = volume
            NSLog("%@", "[GestureVolume] level=\(String(format: "%.0f", volumeLevel)) value=\(Int((volume * 100).rounded()))%")
            return .volume(volume)
        case .center:
            // 全屏切换手势：累计 dy 越过 2.5pt 阈值即触发一次
            guard !centerTriggered else { return .none }
            if dy > Self.centerThreshold {
                centerTriggered = true
                gestureType = .centerDown
                NSLog("%@", "[GestureCenter] down threshold crossed isFullScreen=\(snapshot.isFullScreen)")
                // isFullScreen ^ fullScreenGestureReverse（reverse 默认 false）
                if snapshot.isFullScreen { return .fullscreen(status: false) }
            } else if dy < -Self.centerThreshold {
                centerTriggered = true
                gestureType = .centerUp
                NSLog("%@", "[GestureCenter] up threshold crossed isFullScreen=\(snapshot.isFullScreen)")
                if !snapshot.isFullScreen { return .fullscreen(status: true) }
            }
            return .none
        default:
            return .none
        }
    }

    /// pan 结束（PiliPlus _onHorizontalDragEnd / 手势收尾）
    func panEnded(snapshot: Snapshot) -> Effect {
        defer { reset() }
        switch gestureType {
        case .horizontal:
            // seekToPos 存在且未在取消区 → feedback + seekTo
            if let preview = seekPreviewSeconds, !hasToasted {
                NSLog("%@", "[GestureSeek] commit=\(Int(preview * 1000))ms haptic=true")
                return .seekCommit(seconds: preview)
            }
            if hasToasted {
                NSLog("%@", "[GestureSeek] cancelled in dismiss zone")
            }
            seekPreviewSeconds = nil
            return .hint(nil)
        default:
            return .hint(nil)
        }
    }

    /// pan 取消/失败
    func panCancelled() -> Effect {
        defer { reset() }
        return .hint(nil)
    }

    private func reset() {
        gestureType = .undetermined
        seekPreviewSeconds = nil
        hasToasted = false
        centerTriggered = false
        seekLevel = 0
        seekBaseMs = 0
    }

    // MARK: - 提示文本（PiliPlus 样式：居中小胶囊 + 百分比/时间）

    static func seekHint(previewSeconds: Double, cancel: Bool) -> String {
        if cancel { return "松开手指，取消进退" }
        let total = Int(previewSeconds.rounded())
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "快进至 %02d:%02d", minutes, seconds)
    }

    static func brightnessHint(_ value: CGFloat) -> String {
        "亮度 \(Int((value * 100).rounded()))%"
    }

    static func volumeHint(_ value: Float) -> String {
        "音量 \(Int((value * 100).rounded()))%"
    }
}
