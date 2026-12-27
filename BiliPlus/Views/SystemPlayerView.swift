import SwiftUI
import AVFoundation
import AVKit
import CoreImage

/// 只负责渲染的播放器视图：同一个 AVPlayerLayer 在详情页与全屏之间交接，不重复创建图层；
/// 画中画由 AVPictureInPictureController 接管；交互全部由自定义叠层控件提供（参考 ref_6235）。
struct SystemPlayerView: UIViewRepresentable {
    let player: AVPlayer
    var allowsPiP: Bool = true
    /// 听视频模式：底层不挂载播放层与 PiP 控制器，避免后台自动画中画
    var audioOnly: Bool = false
    /// 兼容旧调用保留；渲染层不再显示系统控件
    var showsControls: Bool = true
    /// 为 true 时请求进入系统画中画
    var pipRequested: Bool = false
    /// 兼容旧调用保留；全屏交接由共享图层宿主完成，不再摘除 AVPlayerLayer.player
    var suspendRendering: Bool = false
    /// 当前容器角色：全屏容器优先持有共享图层
    var role: PlayerLayerHost.Role = .detail

    final class Coordinator {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PlayerLayerContainerView {
        let view = PlayerLayerContainerView()
        view.backgroundColor = .black
        PlayerLayerHost.shared.register(view, role: role)
        return view
    }

    func updateUIView(_ uiView: PlayerLayerContainerView, context: Context) {
        PlayerLayerHost.shared.update(
            container: uiView,
            role: role,
            audioOnly: audioOnly,
            pipRequested: pipRequested,
            allowsPiP: allowsPiP
        )
    }

    static func dismantleUIView(_ uiView: PlayerLayerContainerView, coordinator: Coordinator) {
        PlayerLayerHost.shared.unregister(uiView)
    }
}

/// 单一共享 AVPlayerLayer 的宿主：详情页与全屏 cover 共用同一个播放层实例，
/// 通过把同一 UIView 移到当前可见容器完成交接，避免新建 AVPlayerLayer 带来的黑帧与约 1s 延迟
/// （暂停时没有新视频帧可解码，第二层会一直黑到恢复播放）。
@MainActor
final class PlayerLayerHost {
    enum Role {
        case detail
        case fullscreen
    }

    static let shared = PlayerLayerHost()

    let layerView = PlayerLayerView()
    private var pip: AVPictureInPictureController?
    private var didStartPiP = false
    private weak var detailContainer: UIView?
    private weak var fullscreenContainer: UIView?
    private var handoffImageView: UIImageView?
    private var handoffAt: Date = .distantPast
    private var readyObservation: NSKeyValueObservation?
    private var rateObservation: NSKeyValueObservation?
    private var itemObservation: NSKeyValueObservation?
    private var stillFrameTimer: Timer?
    private let videoOutput = AVPlayerItemVideoOutput(pixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
    ])
    private let player = PlayerStore.shared.player
    /// 交接瞬间从 AVPlayerItemVideoOutput 取到的最后一帧，用于覆盖 AVPlayerLayer 重挂载期间的黑帧
    private var lastStillImage: UIImage?
    private let ciContext = CIContext(options: nil)
    /// 最近一次承载共享图层的容器：交接瞬间新容器可能尚未注册，先留在旧容器上显示静帧而不摘除图层
    private var lastContainer: UIView?
    private var handoffClearTask: Task<Void, Never>?

    private init() {
        layerView.playerLayer.videoGravity = .resizeAspect
        layerView.backgroundColor = .black
        layerView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        layerView.playerLayer.player = player
        if AVPictureInPictureController.isPictureInPictureSupported(),
           let controller = AVPictureInPictureController(playerLayer: layerView.playerLayer) {
            pip = controller
            PlayerPictureInPictureRef.shared.controller = controller
        }
        itemObservation = player.observe(\.currentItem, options: [.initial, .new]) { [weak self] player, _ in
            Task { @MainActor in
                guard let self else { return }
                if let item = player.currentItem, !item.outputs.contains(where: { $0 === self.videoOutput }) {
                    item.add(self.videoOutput)
                }
            }
        }
        rateObservation = player.observe(\.rate, options: [.new]) { [weak self] player, _ in
            guard player.rate != 0 else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(650))
                guard let self, Date().timeIntervalSince(self.handoffAt) >= 0.6 else { return }
                self.clearHandoffImage()
            }
        }
        // 播放期间低频缓存真实帧，暂停后交接时无需等待新帧解码即可显示最后一帧
        stillFrameTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.captureStillFrame()
            if self.player.rate != 0, self.handoffImageView != nil,
               Date().timeIntervalSince(self.handoffAt) >= 0.6 {
                self.clearHandoffImage()
            }
        }
    }

    func register(_ container: UIView, role: Role) {
        switch role {
        case .detail: detailContainer = container
        case .fullscreen: fullscreenContainer = container
        }
        attachIfNeeded()
    }

    func unregister(_ container: UIView) {
        if detailContainer === container { detailContainer = nil }
        if fullscreenContainer === container {
            // 全屏 cover 退场动画尚未完成时，共享图层将移回详情页；
            // 先在退场容器上留一帧静态画面，避免退场期间全屏画面变黑
            captureStillFrame()
            if let image = lastStillImage {
                let overlay = UIImageView(image: image)
                overlay.contentMode = .scaleAspectFit
                overlay.backgroundColor = .black
                overlay.frame = container.bounds
                overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                container.addSubview(overlay)
            }
            fullscreenContainer = nil
        }
        attachIfNeeded()
    }

    func update(container: UIView, role: Role, audioOnly: Bool, pipRequested: Bool, allowsPiP: Bool) {
        register(container, role: role)
        let suppressed = audioOnly || PlayerPictureInPictureRef.shared.autoPiPSuppressed
        let pipActive = pip?.isPictureInPictureActive ?? false
        if suppressed {
            layerView.removeFromSuperview()
            clearHandoffImage()
            if let pip, pip.isPictureInPictureActive { pip.stopPictureInPicture() }
            PlayerPictureInPictureRef.shared.controller = pip
            didStartPiP = false
            return
        }
        PlayerPictureInPictureRef.shared.controller = pip
        attachIfNeeded()
        if !pipRequested {
            didStartPiP = false
            return
        }
        if !didStartPiP, let pip, pip.isPictureInPicturePossible, !pipActive {
            didStartPiP = true
            pip.startPictureInPicture()
        }
    }

    /// 退出全屏时先把共享播放层从全屏容器移回详情页容器（两侧静帧覆盖）。
    ///
    /// 为什么需要：全屏 cover 的渐隐退场动画期间，cover 自身仍持有共享层，
    /// 其下方详情页的播放器容器是黑底——渐隐一旦开始，透过 cover 看到的就是
    /// 详情页的黑底而不是画面（横→竖重力退出「黑一下」的根因之一）。
    /// PiliPlus 没有独立全屏视图、共享层从不换容器，故无此问题；这里在退出
    /// 状态切换的同一拍主动完成移交，两侧都用静帧覆盖。
    func eagerlyDetachFullscreen() {
        guard let container = fullscreenContainer else { return }
        captureStillFrame()
        if let image = lastStillImage {
            let overlay = UIImageView(image: image)
            overlay.contentMode = .scaleAspectFit
            overlay.backgroundColor = .black
            overlay.frame = container.bounds
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            container.addSubview(overlay)
        }
        fullscreenContainer = nil
        attachIfNeeded()
    }

    private func attachIfNeeded() {
        let target = fullscreenContainer ?? detailContainer
        // 横→竖交接时旧 cover 先注销、新详情页容器随后才注册：这段时间不要摘除
        // AVPlayerLayer，否则图层从窗口树消失会直接黑一帧；留在旧容器并用静帧覆盖。
        guard let target else {
            if let lastContainer, handoffImageView == nil, let image = lastStillImage {
                let overlay = UIImageView(image: image)
                overlay.contentMode = .scaleAspectFit
                overlay.backgroundColor = .black
                overlay.frame = lastContainer.bounds
                overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                lastContainer.addSubview(overlay)
                handoffImageView = overlay
            }
            return
        }
        if layerView.superview !== target {
            // 抓取最后一帧作为交接占位，覆盖 AVPlayerLayer 重挂载期间（尤其暂停时）的黑帧
            captureStillFrame()
            handoffAt = Date()
            target.layoutIfNeeded()
            let frame = target.bounds
            layerView.removeFromSuperview()
            target.addSubview(layerView)
            layerView.frame = frame
            if let image = lastStillImage {
                let overlay = UIImageView(image: image)
                overlay.contentMode = .scaleAspectFit
                overlay.backgroundColor = .black
                overlay.frame = frame
                overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                target.addSubview(overlay)
                handoffImageView = overlay
                scheduleHandoffClear()
            }
        } else {
            // 界面方向原地旋转（重力横→竖、cover 未退场时 geometry 先变）：AVPlayerLayer
            // 在新几何下渲染出第一帧之前会显示黑帧，暂停时更是持续黑到底。与容器交接
            // 同一策略：用最后一次真实帧静帧覆盖过渡间隙，新帧渲染后淡出。
            let newSize = target.bounds.size
            if newSize.width > 0, newSize.height > 0,
               abs(newSize.width - layerView.frame.width) > 0.5 || abs(newSize.height - layerView.frame.height) > 0.5 {
                captureStillFrame()
                handoffAt = Date()
                if let image = lastStillImage {
                    let overlay = UIImageView(image: image)
                    overlay.contentMode = .scaleAspectFit
                    overlay.backgroundColor = .black
                    overlay.frame = target.bounds
                    overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                    target.addSubview(overlay)
                    handoffImageView = overlay
                    scheduleHandoffClear()
                }
            }
            layerView.frame = target.bounds
        }
        lastContainer = target
    }

    private func scheduleHandoffClear() {
        handoffClearTask?.cancel()
        handoffClearTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(650))
            guard let self, !Task.isCancelled, Date().timeIntervalSince(self.handoffAt) >= 0.6 else { return }
            UIView.animate(withDuration: 0.18, delay: 0, options: [.beginFromCurrentState]) {
                self.handoffImageView?.alpha = 0
            } completion: { [weak self] _ in
                self?.clearHandoffImage()
            }
        }
    }

    private func captureStillFrame() {
        guard player.currentItem != nil else { return }
        let current = player.currentTime()
        let hostTime = videoOutput.itemTime(forHostTime: CACurrentMediaTime())
        guard let pixelBuffer = videoOutput.copyPixelBuffer(forItemTime: current, itemTimeForDisplay: nil)
                ?? videoOutput.copyPixelBuffer(forItemTime: hostTime, itemTimeForDisplay: nil) else { return }
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return }
        lastStillImage = UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }

    private func clearHandoffImage() {
        handoffClearTask?.cancel()
        handoffClearTask = nil
        handoffImageView?.removeFromSuperview()
        handoffImageView = nil
    }

}

/// 共享播放层的容器视图：只承载 PlayerLayerHost.layerView，本身不创建 AVPlayerLayer。
final class PlayerLayerContainerView: UIView {}

/// 承载视频画面的 UIView，其 backing layer 为 AVPlayerLayer。
final class PlayerLayerView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

/// 持有当前 AVPictureInPictureController 的弱引用，便于其他控件查询/停止画中画。
@MainActor
final class PlayerPictureInPictureRef {
    static let shared = PlayerPictureInPictureRef()
    weak var controller: AVPictureInPictureController?
    /// 内存态自动 PiP 抑制（听视频页为 true，退出或冷启动自动恢复）
    private(set) var autoPiPSuppressed = false
    private var savedAutoPiP: Bool?

    func setAutoPiPSuppressed(_ suppressed: Bool) {
        guard autoPiPSuppressed != suppressed else { return }
        autoPiPSuppressed = suppressed
        guard let controller else { return }
        if suppressed {
            savedAutoPiP = controller.canStartPictureInPictureAutomaticallyFromInline
            controller.canStartPictureInPictureAutomaticallyFromInline = false
            if controller.isPictureInPictureActive { controller.stopPictureInPicture() }
        } else {
            controller.canStartPictureInPictureAutomaticallyFromInline = savedAutoPiP ?? true
            savedAutoPiP = nil
        }
    }

    /// 进后台兜底：听视频期间即使系统重新触发自动 PiP 也立即停止
    func suppressPiPIfNeeded() {
        guard autoPiPSuppressed, let controller else { return }
        controller.canStartPictureInPictureAutomaticallyFromInline = false
        if controller.isPictureInPictureActive { controller.stopPictureInPicture() }
    }
}
