import SwiftUI
import UIKit

/// 全屏图片查看器状态：任意页面点击图片后可唤起，覆盖在所有页面之上。
@MainActor
@Observable
final class ImageLightboxState {
    static let shared = ImageLightboxState()

    private(set) var urls: [String] = []
    private(set) var index: Int = 0
    var isPresented = false

    private init() {}

    func present(urls: [String], index: Int = 0) {
        guard !urls.isEmpty else { return }
        self.urls = urls
        self.index = min(max(index, 0), urls.count - 1)
        isPresented = true
    }

    func present(url: String) { present(urls: [url], index: 0) }

    func dismiss() {
        isPresented = false
        urls = []
        index = 0
    }

    func move(by delta: Int) {
        let next = index + delta
        guard urls.indices.contains(next) else { return }
        withAnimation(MotionToken.ui) { index = next }
    }
}

/// 全屏图片查看：手势缩放、按住滑动半个屏幕关闭、关闭按钮；
/// 图片未覆盖区域用当前图片高斯模糊铺底。
struct ImageLightboxView: View {
    @State private var state = ImageLightboxState.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1
    @State private var dragOffset: CGSize = .zero
    @State private var loadedImage: UIImage?
    @State private var isDragging = false

    private let minScale: CGFloat = 1
    private let maxScale: CGFloat = 5
    private var currentURL: String {
        state.urls.indices.contains(state.index) ? state.urls[state.index] : ""
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // 高斯模糊背景：用当前图片本身铺满全屏并强模糊，含安全区/底部 Home 指示条区域
                blurredBackground(in: geo.size)

                // 图片主体：按屏幕等比 fit 后缩放 + 拖拽
                if let image = loadedImage {
                    let fit = Self.fitSize(image.size, in: geo.size)
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: fit.width, height: fit.height)
                        .scaleEffect(effectiveScale)
                        .offset(dragOffset)
                        .opacity(dismissOpacity(in: geo.size))
                        .gesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    scale = min(max(value, minScale), maxScale)
                                }
                                .onEnded { _ in
                                    if scale < 1.05 {
                                        withAnimation(reduceMotion ? nil : MotionToken.ui) {
                                            scale = 1
                                            dragOffset = .zero
                                        }
                                    }
                                }
                        )
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 8)
                                .onChanged { value in
                                    isDragging = true
                                    if scale > 1.05 {
                                        // 放大状态下拖动平移图片
                                        dragOffset = CGSize(
                                            width: value.translation.width,
                                            height: value.translation.height
                                        )
                                    } else {
                                        // 原始尺寸下按住拖动：跟手移动，超过半屏即关闭
                                        dragOffset = value.translation
                                    }
                                }
                                .onEnded { value in
                                    isDragging = false
                                    let halfW = geo.size.width / 2
                                    let halfH = geo.size.height / 2
                                    let movedEnough = abs(value.translation.width) >= halfW
                                        || abs(value.translation.height) >= halfH
                                    if scale <= 1.05 && movedEnough {
                                        close()
                                    } else {
                                        withAnimation(reduceMotion ? nil : MotionToken.ui) {
                                            dragOffset = .zero
                                            if scale < 1.05 { scale = 1 }
                                        }
                                    }
                                }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation(reduceMotion ? nil : MotionToken.ui) {
                                scale = scale > 1.05 ? 1 : 2
                                if scale == 1 { dragOffset = .zero }
                            }
                        }
                        .onTapGesture(count: 1) {
                            // 单击不误关（关闭由关闭按钮与半屏拖拽负责）
                        }
                } else {
                    ProgressView().tint(.white)
                }

                // 关闭按钮
                VStack {
                    HStack {
                        Spacer()
                        Button { close() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                                // 图片上的浮层按钮：媒体 clear 玻璃圆形（带压暗底，亮图上也清晰）
                                .liquidGlassButton(.circle, onMedia: true)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .padding(.trailing, 16)
                        // 放在状态栏下方（不压状态栏）
                        .padding(.top, max(geo.safeAreaInsets.top, 54) + 8)
                        .accessibilityLabel("关闭")
                        .accessibilityIdentifier("lightbox-close-button")
                    }
                    Spacer()
                    if state.urls.count > 1 {
                        // 上一张 / 页码 / 下一张：各自独立玻璃底，不放进 GlassEffectContainer
                        // （实测容器会洗淡自定义玻璃按钮内的图标与文字）
                        HStack(spacing: 14) {
                            Button { state.move(by: -1) } label: {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Circle())
                                    .liquidGlassButton(.circle, onMedia: true)
                            }
                            .buttonStyle(PressableButtonStyle())
                            .disabled(state.index == 0)
                            .opacity(state.index == 0 ? 0.3 : 1)
                            .accessibilityLabel("上一张")
                            Text("\(state.index + 1) / \(state.urls.count)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                // 页码是非交互浮层：仅用 clear 玻璃，不附加 interactive
                                .glassEffect(Glass.clear, in: Capsule())
                            Button { state.move(by: 1) } label: {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Circle())
                                    .liquidGlassButton(.circle, onMedia: true)
                            }
                            .buttonStyle(PressableButtonStyle())
                            .disabled(state.index == state.urls.count - 1)
                            .opacity(state.index == state.urls.count - 1 ? 0.3 : 1)
                            .accessibilityLabel("下一张")
                        }
                        .padding(.bottom, 34)
                    }
                }
            }
            .statusBarHidden(true)
        }
        .ignoresSafeArea()
        .task(id: currentURL) {
            scale = 1
            dragOffset = .zero
            loadedImage = await RemoteImageLoader.shared.image(for: currentURL)
        }
        .onChange(of: state.isPresented) { _, presented in
            if !presented { dismiss() }
        }
    }

    private var effectiveScale: CGFloat {
        scale
    }

    private func blurredBackground(in size: CGSize) -> some View {
        ZStack {
            if let image = loadedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .blur(radius: 32)
                    .saturation(1.1)
                    .scaleEffect(1.15)
            } else {
                Color.black
            }
            Color.black.opacity(0.32)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .allowsHitTesting(false)
    }

    private static func fitSize(_ imageSize: CGSize, in container: CGSize) -> CGSize {
        guard imageSize.width > 0, imageSize.height > 0, container.width > 0, container.height > 0 else { return container }
        let ratio = min(container.width / imageSize.width, container.height / imageSize.height)
        return CGSize(width: imageSize.width * ratio, height: imageSize.height * ratio)
    }

    private func dismissOpacity(in size: CGSize) -> Double {
        guard !isDragging else { return 1 }
        let progress = max(abs(dragOffset.width) / (size.width / 2), abs(dragOffset.height) / (size.height / 2))
        return max(0.25, 1 - progress * 0.65)
    }

    private func close() {
        withAnimation(reduceMotion ? nil : MotionToken.ui) {
            state.dismiss()
        }
    }
}
