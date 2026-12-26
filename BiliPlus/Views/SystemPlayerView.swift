import SwiftUI
import AVFoundation
import AVKit

/// 只负责渲染的播放器视图：AVPlayerLayer 承载画面，画中画由 AVPictureInPictureController 接管；
/// 交互全部由 PlayerView 的自定义叠层控件提供（参考 ref_6235）。
struct SystemPlayerView: UIViewRepresentable {
    let player: AVPlayer
    var allowsPiP: Bool = true
    /// 听视频模式：底层不挂载播放层与 PiP 控制器，避免后台自动画中画
    var audioOnly: Bool = false
    /// 兼容旧调用保留；渲染层不再显示系统控件
    var showsControls: Bool = true
    /// 为 true 时请求进入系统画中画
    var pipRequested: Bool = false
    /// 全屏 cover 覆盖当前层时摘掉底层 AVPlayerLayer 的 player，
    /// 避免隐藏的详情页与全屏层同时渲染同一个 AVPlayer（双 AVPlayerLayer 合成拖慢旋转与弹幕帧率）
    var suspendRendering: Bool = false

    final class Coordinator {
        var pip: AVPictureInPictureController?
        var didStartPiP = false
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PlayerLayerView {
        let view = PlayerLayerView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        view.backgroundColor = .black
        if allowsPiP, !audioOnly, !PlayerPictureInPictureRef.shared.autoPiPSuppressed,
           AVPictureInPictureController.isPictureInPictureSupported() {
            if let controller = AVPictureInPictureController(playerLayer: view.playerLayer) {
                if PlayerPictureInPictureRef.shared.autoPiPSuppressed {
                    controller.canStartPictureInPictureAutomaticallyFromInline = false
                }
                context.coordinator.pip = controller
                PlayerPictureInPictureRef.shared.controller = controller
            }
        }
        return view
    }

    func updateUIView(_ uiView: PlayerLayerView, context: Context) {
        let suppressed = audioOnly || PlayerPictureInPictureRef.shared.autoPiPSuppressed
        let pipActive = context.coordinator.pip?.isPictureInPictureActive ?? false
        let detached = suppressed || (suspendRendering && !pipActive)
        if detached {
            // 听视频 / 全屏覆盖：摘掉底层 AVPlayerLayer 的 player（PiP 进行中则保留）
            if uiView.playerLayer.player != nil { uiView.playerLayer.player = nil }
            if suppressed, let controller = context.coordinator.pip {
                controller.canStartPictureInPictureAutomaticallyFromInline = false
                if controller.isPictureInPictureActive { controller.stopPictureInPicture() }
            }
            context.coordinator.didStartPiP = false
            return
        }
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
        if suspendRendering { return }
        if !pipRequested {
            context.coordinator.didStartPiP = false
            return
        }
        if pipRequested, !context.coordinator.didStartPiP,
           let controller = context.coordinator.pip,
           controller.isPictureInPicturePossible,
           !controller.isPictureInPictureActive {
            context.coordinator.didStartPiP = true
            controller.startPictureInPicture()
        }
    }

    static func dismantleUIView(_ uiView: PlayerLayerView, coordinator: Coordinator) {
        if let pip = coordinator.pip, pip.isPictureInPictureActive {
            pip.stopPictureInPicture()
        }
        uiView.playerLayer.player = nil
    }
}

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
