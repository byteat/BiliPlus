import SwiftUI
import UIKit

/// 进度条拖动/点击时的画面预览气泡。
/// - 元数据与雪碧图都就绪：显示对应时间点的真实画面（圆角缩略图 + 底部时间胶囊）。
/// - 元数据/图片加载中：只显示带进度指示的时间胶囊，不画假画面。
/// - 元数据不可用（接口失败/无数据）：父视图直接不显示，这里也返回透明占位兜底。
struct SeekPreviewBubble: View {
    let time: Double
    let context: SeekPreviewContext
    let size: CGSize

    @State private var sheetImage: UIImage?
    @State private var loadedURL: String?
    @State private var sheetFailed = false

    private var store: SeekPreviewStore { SeekPreviewStore.shared }
    private var metadata: VideoShotData? { store.metadata(for: context.cid) }
    private var tile: SeekPreviewTile? { metadata?.tile(for: time) }
    private var currentSheetURL: String? { tile?.url }

    var body: some View {
        Group {
            if let metadata, let tile, let sheetImage, loadedURL == tile.url,
               let cropped = store.croppedTile(
                   sheet: sheetImage,
                   sheetURL: tile.url,
                   metadata: metadata,
                   tileIndex: tile.index
               ) {
                thumbnail(cropped)
            } else if store.isUnavailable(cid: context.cid) {
                Color.clear
            } else {
                timePill(spinner: !sheetFailed)
            }
        }
        .frame(width: size.width, height: size.height)
        .task(id: currentSheetURL) { await loadCurrentSheet() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("预览 \(timeText(Int(max(time, 0))))")
        .accessibilityIdentifier("seek-preview")
    }

    private func thumbnail(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .interpolation(.medium)
            .aspectRatio(contentMode: .fill)
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.30), lineWidth: 0.75)
            }
            .overlay(alignment: .bottom) {
                timeBadge
                    .padding(.bottom, 4)
            }
            .shadow(color: .black.opacity(0.38), radius: 8, x: 0, y: 3)
    }

    /// 画面内底部的时间胶囊：深色压暗保证白字在亮/暗画面上都清晰，不改画面本身比例。
    private var timeBadge: some View {
        Text(timeText(Int(max(time, 0))))
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.black.opacity(0.66)))
            .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.5))
    }

    /// 加载中/图片失败时的占位：只显示时间与（可选的）菊花，不伪造画面。
    private func timePill(spinner: Bool) -> some View {
        HStack(spacing: 5) {
            if spinner {
                ProgressView()
                    .controlSize(.mini)
                    .tint(.white)
            }
            Text(timeText(Int(max(time, 0))))
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 9)
        .frame(height: 28)
        // 与画面内时间胶囊一致：深色压暗保证白字在亮/暗视频上都清晰（不依赖实时玻璃采样）
        .background(Capsule().fill(Color.black.opacity(0.62)))
        .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.5))
    }

    private func loadCurrentSheet() async {
        guard let url = currentSheetURL else {
            sheetImage = nil
            loadedURL = nil
            sheetFailed = false
            return
        }
        if let cached = store.cachedSheet(for: url) {
            sheetImage = cached
            loadedURL = url
            sheetFailed = false
            prefetchNeighborSheets(currentURL: url)
            return
        }
        sheetFailed = false
        if loadedURL != url {
            sheetImage = nil
            loadedURL = nil
        }
        let image = await store.loadSheet(url)
        guard !Task.isCancelled else { return }
        if let image {
            sheetImage = image
            loadedURL = url
            sheetFailed = false
            prefetchNeighborSheets(currentURL: url)
        } else {
            loadedURL = nil
            sheetFailed = true
        }
    }

    /// 当前雪碧图加载完成后，顺带预取相邻雪碧图（最多前后各一张），拖动跨图时更顺；缓存与在途请求均去重。
    private func prefetchNeighborSheets(currentURL: String) {
        guard let metadata, let index = metadata.image.firstIndex(of: currentURL) else { return }
        for offset in [1, -1] {
            let neighbor = index + offset
            guard metadata.image.indices.contains(neighbor) else { continue }
            let url = metadata.image[neighbor]
            if store.cachedSheet(for: url) == nil {
                Task { _ = await store.loadSheet(url) }
            }
        }
    }
}
