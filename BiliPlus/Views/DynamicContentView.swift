import SwiftUI

/// 动态内容渲染：按动态类型分派（转发 / 视频 / 图文 / 专栏 / 投票 / 直播 / 纯文字），未知类型降级为文字。
struct DynamicContentView: View {
    let item: DynamicItem
    var textLineLimit: Int? = nil
    var gestureGate: DynamicGestureGate? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !item.text.isEmpty {
                Text(item.text)
                    .font(.body)
                    .lineLimit(textLineLimit)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let origin = item.origin {
                originCard(origin)
            }

            if !item.imageURLs.isEmpty {
                DynamicImageGrid(urls: item.imageURLs, gestureGate: gestureGate)
            }

            if let video = item.video {
                videoRow(video)
            }

            if let vote = item.vote {
                voteCard(vote)
            }

            if let roomID = item.liveRoomID, let title = item.liveTitle {
                liveCard(roomID: roomID, title: title, coverURL: item.liveCoverURL)
            }

            if let articleTitle = item.articleTitle {
                articleCard(title: articleTitle, coverURL: item.articleCoverURL)
            }
        }
    }

    // MARK: - 转发原动态

    private func originCard(_ origin: DynamicOrigin) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                AsyncAvatar(url: origin.avatar, size: 24)
                Text(origin.author)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                Text("· \(origin.kindLabel)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            if !origin.text.isEmpty {
                Text(origin.text)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !origin.imageURLs.isEmpty {
                DynamicImageGrid(urls: origin.imageURLs, gestureGate: gestureGate)
            }
            if let video = origin.video {
                videoRow(video)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ListGlassCardSurface(shape: RoundedRectangle(cornerRadius: 10, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color(uiColor: .separator), lineWidth: 0.5)
        )
    }

    // MARK: - 视频

    private func videoRow(_ video: Video) -> some View {
        GatedRouteLink(route: Route.video(video), gate: gestureGate, glassCapsule: false) {
            HStack(spacing: 10) {
                DynamicVideoThumb(video: video)
                // 让标题占满至右侧箭头前的全部可用宽度再换行，不在右侧留大块空闲
                VStack(alignment: .leading, spacing: 4) {
                    Text(video.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if !video.uploader.name.isEmpty {
                        Text(video.uploader.name)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.leading, 2)
            }
            .padding(8)
            // 可点击的视频内嵌卡：与外层动态卡片同 24pt 弧度，静态轻量玻璃底避免逐卡实时采样掉帧
            .background(
                ListGlassCardSurface(shape: RoundedRectangle(cornerRadius: 10, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color(uiColor: .separator), lineWidth: 0.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .accessibilityIdentifier("dyn-video-row-\(video.bvid)")
        .overlay(alignment: .topLeading) {
            #if DEBUG
            // 纯几何定位标记（不含 CoverImage，供 UI 测试读取严格 112×68 缩略图框 frame；Release 不进入无障碍树）
            Color.clear
                .frame(width: 112, height: 68)
                .padding(8)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("视频缩略图框")
                .accessibilityIdentifier("dyn-video-thumb-box-\(video.bvid)")
                .allowsHitTesting(false)
            #endif
        }
    }

    // MARK: - 投票

    private func voteCard(_ vote: DynamicVoteInfo) -> some View {
        GatedRouteLink(route: Route.dynamicVote(vote), gate: gestureGate) {
            HStack(spacing: 10) {
                Image(systemName: "chart.bar.doc.horizontal.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                VStack(alignment: .leading, spacing: 3) {
                    Text(vote.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    Text("投票 · \(vote.joinCount) 人参与")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(10)
            .background(
                ListGlassCardSurface(shape: RoundedRectangle(cornerRadius: 10, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color(uiColor: .separator), lineWidth: 0.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    // MARK: - 直播

    private func liveCard(roomID: Int, title: String, coverURL: String?) -> some View {
        HStack(spacing: 10) {
            ZStack(alignment: .topLeading) {
                Color.clear
                    .frame(width: 112, height: 68)
                    .overlay {
                        CoverImage(url: coverURL ?? "", cornerRadius: 6, tapToZoom: true, tapBlocked: { gestureGate?.tapBlocked ?? false })
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                Text("直播中")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(.red, in: Capsule())
                    .padding(4)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text("直播间 \(roomID)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(
            ListGlassCardSurface(shape: RoundedRectangle(cornerRadius: 10, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color(uiColor: .separator), lineWidth: 0.5)
        )
    }

    // MARK: - 专栏

    private func articleCard(title: String, coverURL: String?) -> some View {
        HStack(spacing: 10) {
            if let coverURL, !coverURL.isEmpty {
                Color.clear
                    .frame(width: 112, height: 68)
                    .overlay {
                        CoverImage(url: coverURL, cornerRadius: 6, tapToZoom: true, tapBlocked: { gestureGate?.tapBlocked ?? false })
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text("专栏")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(
            ListGlassCardSurface(shape: RoundedRectangle(cornerRadius: 10, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color(uiColor: .separator), lineWidth: 0.5)
        )
    }
}

/// 1–9 图网格：1 图大图，2–4 图两列，其余三列。
struct DynamicImageGrid: View {
    let urls: [String]
    var gestureGate: DynamicGestureGate? = nil

    private var columns: [GridItem] {
        let count = min(urls.count, 9)
        let columnCount = count == 1 ? 1 : (count <= 4 ? 2 : 3)
        return Array(repeating: GridItem(.flexible(), spacing: 6), count: columnCount)
    }

    var body: some View {
        let shown = Array(urls.prefix(9))
        LazyVGrid(columns: columns, spacing: 6) {
            ForEach(Array(shown.enumerated()), id: \.offset) { index, url in
                // 与首页沉浸式卡片同一套稳定写法：先用 Color.clear + aspectRatio(.fit) 确定格子尺寸，
                // 再让 CoverImage 作为 overlay 填满该尺寸。直接给 CoverImage 加 .aspectRatio(.fill)
                // 会在 ScrollView 中按原图尺寸撑开（实测单图铺满全屏并盖住互动栏/评论区）。
                Color.clear
                    .aspectRatio(shown.count == 1 ? 16 / 9 : 1, contentMode: .fit)
                    .overlay(
                        CoverImage(url: url, cornerRadius: 8, expand: false)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .onTapGesture {
                        if let gate = gestureGate {
                            guard !gate.tapBlocked else { return }
                        }
                        ImageLightboxState.shared.present(urls: shown, index: index)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if index == 8 && urls.count > 9 {
                            Text("+\(urls.count - 9)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                            .padding(6)
                            .background {
                                // 图片上的计数徽标：clear 玻璃 + 保留原有深色压暗保证白字可读
                                Capsule().fill(Color.black.opacity(0.45))
                                Capsule().glassEffect(Glass.clear, in: Capsule())
                            }
                            .padding(6)
                        }
                    }
            }
        }
    }
}

/// 投票面板：真实 `/x/vote/vote_info` 加载选项，登录后通过 `/x/vote/do_vote` 提交。
struct DynamicVoteView: View {
    @Environment(\.colorScheme) private var colorScheme
    let vote: DynamicVoteInfo

    @State private var detail: DynamicVoteDetail?
    @State private var selected: Set<Int> = []
    @State private var isLoading = true
    @State private var isSubmitting = false
    @State private var notice = ""
    @State private var showNotice = false
    @State private var loadFailed = false

    private var hasVoted: Bool {
        !(detail?.myVotes.isEmpty ?? true)
    }

    private var isEnded: Bool {
        guard let endTime = detail?.endTime, endTime > 0 else { return false }
        return Date(timeIntervalSince1970: TimeInterval(endTime)) < Date()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isLoading {
                    ProgressView("正在加载投票…")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                } else if let detail {
                    GlassCard(cornerRadius: 18) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(detail.title.isEmpty ? vote.title : detail.title)
                                .font(.headline)
                            if !detail.desc.isEmpty {
                                Text(detail.desc)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Text("\(detail.joinNum) 人参与\(detail.choiceCnt > 1 ? " · 最多选 \(detail.choiceCnt) 项" : "")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    VStack(spacing: 10) {
                        ForEach(detail.options) { option in
                            optionRow(option, detail: detail)
                        }
                    }

                    if !hasVoted && !isEnded {
                        Button {
                            submit()
                        } label: {
                            HStack(spacing: 6) {
                                if isSubmitting { ProgressView().controlSize(.small) }
                                Text("提交投票")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(SettingsStore.shared.accent.fillColor)
                        .disabled(selected.isEmpty || isSubmitting)
                    } else {
                        Text(hasVoted ? "你已参与该投票" : "投票已结束")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else if loadFailed {
                    EmptyStateView(
                        symbol: "chart.bar.doc.horizontal",
                        title: "投票加载失败",
                        message: "该投票可能已结束或被删除"
                    )
                    .padding(.top, 50)
                }
            }
            .padding(16)
        }
        .background(WallpaperBackground())
        .navigationTitle("投票")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
    }

    private func optionRow(_ option: DynamicVoteOption, detail: DynamicVoteDetail) -> some View {
        let idx = option.optIdx ?? 0
        let chosen = selected.contains(idx) || detail.myVotes.contains(idx)
        let showResult = hasVoted || isEnded
        let total = max(detail.totalVotes, 1)
        let ratio = Double(max(option.cnt ?? 0, 0)) / Double(total)
        return Button {
            guard !showResult else { return }
            if selected.contains(idx) {
                selected.remove(idx)
            } else {
                if detail.choiceCnt <= 1 {
                    selected = [idx]
                } else if selected.count < detail.choiceCnt {
                    selected.insert(idx)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(chosen ? (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color) : .secondary)
                    Text(option.optDesc ?? "选项 \(idx)")
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if showResult {
                        Text("\(Int((ratio * 100).rounded()))% · \(option.cnt ?? 0)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                if showResult {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(uiColor: .tertiarySystemFill))
                            Capsule()
                                .fill(SettingsStore.shared.accent.fillColor.opacity(0.55))
                                .frame(width: max(6, geo.size.width * ratio))
                        }
                    }
                    .frame(height: 6)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            // 投票选项：静态轻量玻璃底，已选项为强调色轻染（不实时采样）
            .background(
                ListGlassPillSurface(
                    shape: RoundedRectangle(cornerRadius: 18, style: .continuous),
                    selected: chosen,
                    accent: SettingsStore.shared.accent.color
                )
            )
        }
        .buttonStyle(PressableButtonStyle())
    }

    @MainActor
    private func load() async {
        isLoading = true
        defer { isLoading = false }
        if let loaded = await BiliService.shared.voteInfo(voteID: vote.voteID) {
            detail = loaded
            selected = Set(loaded.myVotes)
            loadFailed = false
        } else {
            loadFailed = true
        }
    }

    private func submit() {
        guard !isSubmitting else { return }
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后投票"
            showNotice = true
            return
        }
        isSubmitting = true
        let picked = Array(selected).sorted()
        Task {
            let result = await BiliService.shared.submitVote(
                voteID: vote.voteID,
                optionIndexes: picked,
                dynamicID: vote.dynamicID > 0 ? vote.dynamicID : DynamicDetailHelper.numericID(from: vote.dynamicID == 0 ? "" : "\(vote.dynamicID)")
            )
            isSubmitting = false
            notice = result.message
            showNotice = true
            if result.ok {
                await load()
            }
        }
    }
}


/// 动态内嵌视频缩略图：固定 112×68 外框不变。
/// 竖屏（height > width）居中 scaledToFit 完整显示，左右留白用封面左右边缘采样色生成的相近 LinearGradient 填充；
/// 横屏/方图沿用原 CoverImage 铺满；时长角标与观看进度条在最上层 overlay。
private struct DynamicVideoThumb: View {
    let video: Video

    private struct EdgeColors {
        let left: UIColor
        let mid: UIColor
        let right: UIColor
    }

    private final class EdgeBox: NSObject {
        let colors: EdgeColors
        init(_ colors: EdgeColors) { self.colors = colors }
    }

    @MainActor private static let edgeCache = NSCache<NSString, EdgeBox>()

    @State private var image: UIImage? = RemoteImageLoader.shared.cachedImage(for: "")
    @State private var edges: EdgeColors?

    init(video: Video) {
        self.video = video
        _image = State(initialValue: RemoteImageLoader.shared.cachedImage(for: video.coverURL))
    }

    private var isPortrait: Bool {
        guard let image else { return false }
        return image.size.height > image.size.width
    }

    var body: some View {
        ZStack {
            if let image, isPortrait {
                // 渐变铺满 112×68 底层，中间竖屏封面等比完整居中不裁切
                LinearGradient(
                    colors: gradientColors ?? [Color(uiColor: .secondarySystemFill), Color(uiColor: .secondarySystemFill)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 112, height: 68)
                .overlay {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 112, height: 68)
                }
            } else {
                // 横屏/方图与加载占位沿用原 CoverImage；进度条统一由外层 overlay 绘制一次
                CoverImage(url: video.coverURL, cornerRadius: 6, expand: true)
                    .frame(width: 112, height: 68)
            }
        }
        .frame(width: 112, height: 68)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .clipped()
        .overlay(alignment: .bottom) {
            if let fraction = VideoWatchProgress.fraction(for: video), fraction > 0.001 {
                WatchProgressBar(fraction: fraction)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if video.duration > 0 {
                Text(video.durationLabel)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 4))
                    .padding(4)
            }
        }
        .task(id: video.coverURL) {
            if let cached = RemoteImageLoader.shared.cachedImage(for: video.coverURL) {
                if image !== cached { image = cached }
                await prepareEdges(for: cached)
            } else {
                image = nil
                edges = nil
                if let loaded = await RemoteImageLoader.shared.image(for: video.coverURL) {
                    guard !Task.isCancelled else { return }
                    image = loaded
                    await prepareEdges(for: loaded)
                }
            }
        }
    }

    private var gradientColors: [Color]? {
        guard let edges else { return nil }
        return [Color(uiColor: edges.left), Color(uiColor: edges.mid), Color(uiColor: edges.right)]
    }

    @MainActor
    private func prepareEdges(for uiImage: UIImage) async {
        guard uiImage.size.height > uiImage.size.width else { edges = nil; return }
        let key = NSString(string: video.coverURL)
        if let cached = Self.edgeCache.object(forKey: key) {
            edges = cached.colors
            return
        }
        let colors = await Task.detached(priority: .userInitiated) {
            Self.sampleEdgeColors(uiImage)
        }.value
        guard !Task.isCancelled else { return }
        edges = colors
        Self.edgeCache.setObject(EdgeBox(colors), forKey: key)
    }

    nonisolated private static func sampleEdgeColors(_ uiImage: UIImage) -> EdgeColors {
        let w = 24, h = 32
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        if let ctx = CGContext(
            data: &pixels,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            if let cg = uiImage.cgImage { ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h)) }
        }
        func avg(_ cols: [Int]) -> UIColor {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, n: CGFloat = 0
            for y in 0..<h {
                for x in cols {
                    let i = (y * w + x) * 4
                    r += CGFloat(pixels[i]); g += CGFloat(pixels[i + 1]); b += CGFloat(pixels[i + 2]); n += 1
                }
            }
            guard n > 0 else { return .secondarySystemFill }
            return UIColor(red: r / n / 255, green: g / n / 255, blue: b / n / 255, alpha: 1)
        }
        let l = avg([0, 1, 2])
        let r = avg([w - 3, w - 2, w - 1])
        var lr: CGFloat = 0, lg: CGFloat = 0, lb: CGFloat = 0, rr: CGFloat = 0, rg: CGFloat = 0, rb: CGFloat = 0
        l.getRed(&lr, green: &lg, blue: &lb, alpha: nil)
        r.getRed(&rr, green: &rg, blue: &rb, alpha: nil)
        let mid = UIColor(red: (lr + rr) * 0.5, green: (lg + rg) * 0.5, blue: (lb + rb) * 0.5, alpha: 1)
        return EdgeColors(left: l, mid: mid, right: r)
    }
}
