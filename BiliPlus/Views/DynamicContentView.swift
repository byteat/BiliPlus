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
                DynamicImageGrid(urls: origin.imageURLs)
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
                ZStack(alignment: .bottomTrailing) {
                    CoverImage(url: video.coverURL, cornerRadius: 6, progress: VideoWatchProgress.fraction(for: video))
                        .frame(width: 112, height: 68)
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
                CoverImage(url: coverURL ?? "", cornerRadius: 6, tapToZoom: true)
                    .frame(width: 112, height: 68)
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
                CoverImage(url: coverURL, cornerRadius: 6, tapToZoom: true)
                    .frame(width: 112, height: 68)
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
                            guard !gate.isHorizontalSwiping, Date().timeIntervalSince(gate.lastHorizontalSwipe) > 0.35 else { return }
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
