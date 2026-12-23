import SwiftUI
import AVFoundation
import CoreVideo

/// 实时采样全局 AVPlayer 当前画面「上半部分」：
/// 1. 生成一张低分辨率网格图（24×12），供标题栏做实时模糊背景；
/// 2. 计算上半部分平均色与亮度，供自适应蒙层使用。
///
/// 像素格式使用视频原生 YUV420（而非 32BGRA），避免每次取帧触发 YUV→BGRA 转换
/// 与 AVPlayerLayer 渲染竞争解码资源（用户曾反馈绿屏 / 闪烁 / 撕裂）。
/// 采样频率 500ms：沉浸式取色只需大致色调，不需要逐帧刷新。
@MainActor
@Observable
final class VideoTintSampler {
    static let shared = VideoTintSampler()

    /// 视频上半部分的实时模糊底图（标题栏用，nil 表示暂无可用画面）
    private(set) var topBlurImage: UIImage?
    /// 整帧的实时模糊底图（详情页全屏环境背景用）
    private(set) var ambientBlurImage: UIImage?
    /// 视频上半部分平均色（nil 表示暂无可用画面）
    private(set) var topTint: Color?
    /// 平均色是否偏暗
    private(set) var isDarkTint = true

    private static let gridWidth = 24
    private static let gridHeight = 12

    /// 视频原生 YUV420 双平面格式：avc1/hvc1 解码输出即此格式，取帧无像素格式转换。
    private let output: AVPlayerItemVideoOutput = {
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any]()
        ]
        return AVPlayerItemVideoOutput(pixelBufferAttributes: attrs)
    }()
    private weak var attachedItem: AVPlayerItem?
    private var samplingTask: Task<Void, Never>?
    private var smoothedGrid: [Double]?
    private var smoothedAmbientGrid: [Double]?
    private var consumers = 0

    private init() {}

    func start() {
        consumers += 1
        guard samplingTask == nil else { return }
        samplingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                if Task.isCancelled { return }
                self?.onFrame()
            }
        }
    }

    func stop() {
        consumers = max(0, consumers - 1)
        guard consumers == 0 else { return }
        samplingTask?.cancel()
        samplingTask = nil
        detach()
        topBlurImage = nil
        ambientBlurImage = nil
        topTint = nil
        smoothedGrid = nil
        smoothedAmbientGrid = nil
    }

    private func detach() {
        attachedItem?.remove(output)
        attachedItem = nil
    }

    private func onFrame() {
        let item = PlayerStore.shared.player.currentItem
        if item !== attachedItem {
            detach()
            if let item {
                item.add(output)
                attachedItem = item
            }
        }
        guard let item = attachedItem, item.status == .readyToPlay else { return }
        let time = item.currentTime()
        guard output.hasNewPixelBuffer(forItemTime: time),
              let buffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil) else { return }
        guard var grid = Self.sampleTopHalfGrid(buffer) else { return }

        // 轻量时间平滑：新画面占 35%，避免快速转场时标题栏颜色跳动
        if let prev = smoothedGrid, prev.count == grid.count {
            for index in grid.indices {
                grid[index] = prev[index] * 0.65 + grid[index] * 0.35
            }
        }
        smoothedGrid = grid

        var sumR = 0.0
        var sumG = 0.0
        var sumB = 0.0
        var count = 0.0
        var index = 0
        while index + 2 < grid.count {
            sumR += grid[index]
            sumG += grid[index + 1]
            sumB += grid[index + 2]
            count += 1
            index += 3
        }
        guard count > 0 else { return }
        let r = sumR / count
        let g = sumG / count
        let b = sumB / count
        let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b

        topBlurImage = Self.makeImage(from: grid, width: Self.gridWidth, height: Self.gridHeight)
        topTint = Color(.sRGB, red: r, green: g, blue: b, opacity: 1)
        isDarkTint = luminance < 0.5

        // 整帧环境底图：16×16 网格，供详情页整页背景做实时模糊取色
        if var ambient = Self.sampleGrid(buffer, gw: 16, gh: 16, regionHeight: CVPixelBufferGetHeight(buffer)) {
            if let prev = smoothedAmbientGrid, prev.count == ambient.count {
                for index in ambient.indices {
                    ambient[index] = prev[index] * 0.7 + ambient[index] * 0.3
                }
            }
            smoothedAmbientGrid = ambient
            ambientBlurImage = Self.makeImage(from: ambient, width: 16, height: 16)
        }
    }

    /// 把视频帧上半部分划分为 24×12 网格，每格求平均色（YUV420）。
    private static func sampleTopHalfGrid(_ buffer: CVPixelBuffer) -> [Double]? {
        sampleGrid(buffer, gw: gridWidth, gh: gridHeight, regionHeight: max(1, CVPixelBufferGetHeight(buffer) / 2))
    }

    /// 把视频帧指定高度区域划分为 gw×gh 网格，每格求平均色。
    /// YUV420 双平面：plane 0 = Y（亮度，1 字节/像素），plane 1 = CbCr（色度，2 字节/像素，分辨率各半）。
    private static func sampleGrid(_ buffer: CVPixelBuffer, gw: Int, gh: Int, regionHeight: Int) -> [Double]? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard CVPixelBufferGetPlaneCount(buffer) >= 2,
              let yBase = CVPixelBufferGetBaseAddressOfPlane(buffer, 0),
              let cbcrBase = CVPixelBufferGetBaseAddressOfPlane(buffer, 1) else { return nil }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let yBytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let cbcrBytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)
        let region = max(1, min(regionHeight, height))
        let yPtr = yBase.assumingMemoryBound(to: UInt8.self)
        let cbcrPtr = cbcrBase.assumingMemoryBound(to: UInt8.self)
        var grid = [Double](repeating: 0, count: gw * gh * 3)

        for gy in 0..<gh {
            let y0 = gy * region / gh
            let y1 = max(y0 + 1, (gy + 1) * region / gh)
            let stepY = max(1, (y1 - y0) / 6)
            for gx in 0..<gw {
                let x0 = gx * width / gw
                let x1 = max(x0 + 1, (gx + 1) * width / gw)
                let stepX = max(1, (x1 - x0) / 6)
                var sumR = 0.0
                var sumG = 0.0
                var sumB = 0.0
                var count = 0.0
                var y = y0
                while y < y1 {
                    let yRow = yPtr + y * yBytesPerRow
                    let chromaRow = cbcrPtr + (y / 2) * cbcrBytesPerRow
                    var x = x0
                    while x < x1 {
                        let yy = Double(yRow[x])
                        let chroma = chromaRow + (x / 2) * 2
                        let cb = Double(chroma[0])
                        let cr = Double(chroma[1])
                        // BT.601 limited-range YUV → RGB，结果归一化到 0...1
                        let yn = max(0, (yy - 16) / 219)
                        let cbn = (cb - 128) / 224
                        let crn = (cr - 128) / 224
                        sumR += min(1, max(0, yn + 1.5748 * crn))
                        sumG += min(1, max(0, yn - 0.1873 * cbn - 0.4681 * crn))
                        sumB += min(1, max(0, yn + 1.8556 * cbn))
                        count += 1
                        x += stepX
                    }
                    y += stepY
                }
                guard count > 0 else { continue }
                let idx = (gy * gw + gx) * 3
                grid[idx] = sumR / count
                grid[idx + 1] = sumG / count
                grid[idx + 2] = sumB / count
            }
        }
        return grid
    }

    private static func makeImage(from grid: [Double], width gw: Int, height gh: Int) -> UIImage? {
        guard grid.count == gw * gh * 3 else { return nil }
        var bytes = [UInt8](repeating: 255, count: gw * gh * 4)
        for pixel in 0..<(gw * gh) {
            bytes[pixel * 4] = UInt8(clamping: Int(grid[pixel * 3] * 255.0))
            bytes[pixel * 4 + 1] = UInt8(clamping: Int(grid[pixel * 3 + 1] * 255.0))
            bytes[pixel * 4 + 2] = UInt8(clamping: Int(grid[pixel * 3 + 2] * 255.0))
            bytes[pixel * 4 + 3] = 255
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        guard let cgImage = CGImage(
            width: gw,
            height: gh,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: gw * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        ) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// 播放器标题栏沉浸背景：视频上半部分的实时模糊画面 + 跟随亮暗模式的可读性蒙层。
struct ImmersiveVideoTitleBackdrop: View {
    private var sampler = VideoTintSampler.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // 与整页 VideoAmbientBackground 同源：优先用视频整帧取色，
                // 让标题栏与下方详情卡片、整页背景颜色连贯，而不是独立灰底。
                (colorScheme == .dark ? Color.black : Color(uiColor: .systemBackground))
                if !reduceTransparency, let image = sampler.ambientBlurImage ?? sampler.topBlurImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(1.18)
                        .blur(radius: 18)
                        .saturation(1.25)
                        .clipped()
                    // 深色下与整页 VideoAmbientBackground 一致的压暗浓度，保证状态栏/标题栏与下方连续
                    (colorScheme == .dark ? Color.black : Color.white).opacity(colorScheme == .dark ? 0.82 : 0.36)
                }
            }
        }
        .clipped()
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}

/// 详情页整页环境背景：优先显示当前视频整帧的实时模糊取色，未出帧时回退到壁纸。
struct VideoAmbientBackground: View {
    private var sampler = VideoTintSampler.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            WallpaperBackground()
            if !reduceTransparency, let image = sampler.ambientBlurImage {
                GeometryReader { geo in
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(1.25)
                        .blur(radius: 36)
                        .saturation(1.25)
                        .clipped()
                }
                .ignoresSafeArea()
                (colorScheme == .dark ? Color.black : Color.white)
                    // 深色下压暗亮色视频取色，避免下部背景发亮破坏对比度（浅色保持原样）
                    .opacity(colorScheme == .dark ? 0.82 : 0.30)
                    .ignoresSafeArea()
                if colorScheme == .dark {
                    // 从下往上再压暗，让深色详情页下部接近深灰/黑，仅保留轻微视频取色
                    LinearGradient(
                        colors: [Color.black.opacity(0), Color.black.opacity(0.28)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
