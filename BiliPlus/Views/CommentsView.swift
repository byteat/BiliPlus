import SwiftUI
import UIKit

/// 评论区：热/新排序、长文折叠、楼中楼、本地追加评论（官网 1072）
struct CommentsView: View {
    let oid: Int
    let replyType: Int
    /// UP 主昵称使用 B 站粉 #FB7299；非 UP 保持系统 primary
    private let uploaderNameColor = Color(red: 0.984, green: 0.447, blue: 0.600)
    /// 视频详情页已用玻璃分段展示「详情 / 评论 N」并在底部悬浮栏放排序入口，列表内不再重复标题
    var showsHeader = true

    init(aid: Int, showsHeader: Bool = true) {
        self.oid = aid
        self.replyType = 1
        self.showsHeader = showsHeader
        _sort = State(initialValue: SettingsStore.shared.replyDefaultSort == "new" ? .newest : .hot)
    }

    init(oid: Int, type: Int = 17, showsHeader: Bool = true) {
        self.oid = oid
        self.replyType = type
        self.showsHeader = showsHeader
        _sort = State(initialValue: SettingsStore.shared.replyDefaultSort == "new" ? .newest : .hot)
    }

    @State private var sort: CommentSort = .hot
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var comments: [Comment] = []
    @State private var localComments: [Comment] = []
    @State private var expandedText: Set<Int64> = []
    @State private var expandedReplies: Set<Int64> = []
    @State private var liked: Set<Int64> = []
    @State private var replyTo: Comment?
    @State private var draft = ""
    @State private var total = 0
    @State private var nextOffset = ""
    @State private var isEnd = false
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var sending = false
    @State private var sendError = ""
    @State private var extraReplies: [Int64: [Comment]] = [:]
    @State private var replyPages: [Int64: Int] = [:]
    @State private var loadingReplies: Set<Int64> = []
    @State private var disliked: Set<Int64> = []
    @State private var reportTarget: Comment?
    @State private var reportReason = 6
    @State private var reportDetail = ""
    @State private var showReport = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sentFeedbackCount = 0
    @FocusState private var composerFocused: Bool
    @State private var showComposerSheet = false
    @State private var actionTarget: Comment?
    @State private var emoteCatalog: [String: String] = CommentsView.loadCachedEmotes()
    @State private var inputHeight: CGFloat = 44
    @State private var keyboardOverlap: CGFloat = 0
    @Environment(\.colorScheme) private var colorScheme

    private var allComments: [Comment] { localComments + comments }

    /// 本地评论过滤：关键词屏蔽（逗号分隔）与 @ 数量隐藏阈值（0 关闭）
    private var filteredComments: [Comment] {
        let keywords = SettingsStore.shared.replyKeywordFilter
            .split(whereSeparator: { $0 == "," || $0 == "，" || $0 == " " })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let atThreshold = SettingsStore.shared.replyAtHideThreshold
        guard !keywords.isEmpty || atThreshold > 0 else { return allComments }
        return allComments.filter { comment in
            if keywords.contains(where: { comment.content.localizedCaseInsensitiveContains($0) }) { return false }
            if atThreshold > 0 {
                let atCount = comment.content.reduce(0) { $0 + ($1 == "@" ? 1 : 0) }
                if atCount > atThreshold { return false }
            }
            return true
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showsHeader {
                HStack {
                    Text("评论 \(total > 0 ? total : allComments.count)")
                        .font(.headline)
                    Spacer()
                    Menu {
                        ForEach(CommentSort.allCases) { option in
                            Button {
                                sort = option
                            } label: {
                                if sort == option {
                                    Label(option == .hot ? "最热" : "最新", systemImage: "checkmark")
                                } else {
                                    Text(option == .hot ? "最热" : "最新")
                                }
                            }
                        }
                    } label: {
                        commentPill(icon: "arrow.up.arrow.down", text: sort == .hot ? "最热" : "最新", active: false)
                    }
                    .accessibilityLabel("评论排序，当前\(sort == .hot ? "最热" : "最新")")
                }
            }

            if isLoading && allComments.isEmpty {
                ProgressView("正在加载评论…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else if allComments.isEmpty {
                EmptyStateView(
                    symbol: "bubble.left.and.bubble.right",
                    title: "还没有评论",
                    message: "来抢第一条沙发吧～"
                )
            } else {
                ForEach(filteredComments) { comment in
                    commentCard(comment)
                }
                if filteredComments.isEmpty {
                    Text("已按评论过滤设置隐藏 \(allComments.count) 条评论")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                }

                if !isEnd {
                    Button {
                        Task { await loadMore() }
                    } label: {
                        HStack(spacing: 6) {
                            if isLoadingMore {
                                ProgressView().controlSize(.small)
                            }
                            Text(isLoadingMore ? "加载中…" : "加载更多评论")
                                .font(.caption.weight(.medium))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .liquidGlassButton(.capsule, insetY: 4)
                    .disabled(isLoadingMore)
                }
            }

            if showsHeader {
                composer
            }
        }
        .task(id: sort) {
            await load(reset: true)
        }
        .sheet(isPresented: $showReport) {
            reportSheet
        }
        // 用底部原生 sheet 而非 Menu/confirmationDialog：后两者在 iOS 26 会弹成居中浮层遮挡顶部播放器；
        // 小高度底部 sheet 固定在屏幕底部弹出（原生液态玻璃材质 + 下拉关闭），绝不遮播放器
        .sheet(item: $actionTarget) { target in
            NavigationStack {
                VStack(spacing: 10) {
                    Button {
                        actionTarget = nil
                        replyTo = target
                        if showsHeader {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { composerFocused = true }
                        } else {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showComposerSheet = true }
                        }
                    } label: {
                        Label("回复", systemImage: "arrowshape.turn.up.left")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.glass)

                    Button {
                        actionTarget = nil
                        toggleDislike(target.id)
                    } label: {
                        Label(disliked.contains(target.id) ? "取消点踩" : "点踩",
                              systemImage: disliked.contains(target.id) ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.glass)

                    Button(role: .destructive) {
                        actionTarget = nil
                        reportTarget = target
                        reportDetail = ""
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showReport = true }
                    } label: {
                        Label("举报", systemImage: "flag")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.glass)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .navigationTitle("评论操作")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("取消") { actionTarget = nil }
                    }
                }
            }
            .presentationDetents([.height(300)])
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $showComposerSheet) {
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.18)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        composerFocused = false
                        showComposerSheet = false
                    }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("写评论")
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Button("完成") {
                            composerFocused = false
                            showComposerSheet = false
                        }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                        .accessibilityIdentifier("composer-done-button")
                    }
                    .frame(height: 32)

                    composer
                }
                .padding(16)
                .glassEffect(Glass.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.horizontal, 12)
                .padding(.bottom, keyboardOverlap > 0 ? keyboardOverlap + 4 : 40)
                .ignoresSafeArea(.keyboard, edges: .bottom)
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
                    guard let rect = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                    let screenH = UIScreen.main.bounds.height
                    let overlap = min(max(0, screenH - rect.minY), 520)
                    let duration = (note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
                    withAnimation(.easeOut(duration: duration)) { keyboardOverlap = overlap }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                    withAnimation(.easeOut(duration: 0.25)) { keyboardOverlap = 0 }
                }
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        composerFocused = true
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .biliPlusFocusCommentComposer)) { _ in
            replyTo = nil
            if showsHeader {
                composerFocused = true
            } else {
                showComposerSheet = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .biliPlusSetCommentSort)) { note in
            if let raw = note.object as? Int, let newSort = CommentSort(rawValue: raw) {
                sort = newSort
            }
        }
        .sensoryFeedback(.success, trigger: sentFeedbackCount) { _, _ in
            SettingsStore.shared.vibrationFeedback
        }
    }

    private var reportSheet: some View {
        NavigationStack {
            List {
                Section("举报原因") {
                    ForEach([
                        (1, "政治敏感"), (2, "色情低俗"), (3, "人身攻击"),
                        (4, "广告垃圾"), (5, "引战"), (6, "其他")
                    ], id: \.0) { reason in
                        Button {
                            reportReason = reason.0
                        } label: {
                            HStack {
                                Text(reason.1).foregroundStyle(.primary)
                                Spacer()
                                if reportReason == reason.0 {
                                    Image(systemName: "checkmark").foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                }
                Section("补充说明（可选）") {
                    TextField("请输入", text: $reportDetail)
                }
            }
            .navigationTitle("举报评论")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { showReport = false }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("提交") { submitReport() }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    @MainActor
    private func load(reset: Bool) async {
        if reset {
            isLoading = true
            comments = []
            total = 0
            nextOffset = ""
            isEnd = false
            expandedText.removeAll()
            expandedReplies.removeAll()
        }
        defer { isLoading = false }

        let page = await BiliService.shared.comments(
            aid: oid,
            sort: sort,
            offset: reset ? "" : nextOffset,
            type: replyType
        )
        if reset {
            comments = page.comments
        } else {
            let existing = Set(comments.map(\.id))
            comments.append(contentsOf: page.comments.filter { !existing.contains($0.id) })
        }
        total = page.total
        nextOffset = page.nextOffset
        isEnd = page.isEnd || page.nextOffset.isEmpty
        let mids = comments.flatMap { [$0.authorMid] + $0.replies.map(\.authorMid) }
        Task { await AuthorBadgeStore.shared.prefetch(mids: mids) }
        mergeEmotesFromLoadedComments()
        Task { await loadEmoteCatalogIfNeeded() }
    }

    @MainActor
    private func loadMore() async {
        guard !isLoadingMore, !isEnd else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        await load(reset: false)
    }

    // MARK: 评论卡片

    private func commentCard(_ comment: Comment) -> some View {
        let isLong = comment.content.count > 120 || comment.content.filter { $0 == "\n" }.count >= 2
        let isExpanded = expandedText.contains(comment.id)
        let isLiked = liked.contains(comment.id)
        let loadedReplies = extraReplies[comment.id] ?? comment.replies
        let replyTotal = max(comment.replies.count, loadedReplies.count)
        let accent = SettingsStore.shared.accent.color
        let cardShape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        let location = (SettingsStore.shared.replyShowLocation && SettingsStore.shared.replyShowIP) ? comment.location : ""
        let meta = [comment.timeText, location].filter { !$0.isEmpty }.joined(separator: " · ")

        let commentUploader = Uploader(id: comment.authorMid, name: comment.author, face: comment.avatar)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Group {
                    if comment.authorMid > 0 {
                        NavigationLink(value: Route.user(commentUploader)) { commentIdentityView(comment) }
                            .buttonStyle(.plain)
                    } else {
                        commentIdentityView(comment)
                    }
                }
                .accessibilityIdentifier("comment-author-\(comment.id)")
                Spacer(minLength: 0)
            }

            CommentRichText(
                content: comment.content,
                emotes: comment.emotes,
                fontSize: 16,
                lineLimit: isExpanded ? nil : SettingsStore.shared.replyFoldLines
            )
            .foregroundStyle(.primary)

            if isLong {
                Button {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { toggleText(comment.id) }
                } label: {
                    Text(isExpanded ? "收起" : "展开全文")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accent)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if SettingsStore.shared.replyShowImages && !comment.imageURLs.isEmpty {
                // 图片统一放在文字下方：按真实宽高比自适应，多图横向排列、顶部对齐，不裁切不重叠
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 6) {
                        ForEach(comment.imageURLs, id: \.self) { url in
                            CommentImageView(url: url)
                        }
                    }
                    .padding(.vertical, 1)
                }
                .scrollClipDisabled()
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 8) {
                if replyTotal > 0 || !loadedReplies.isEmpty {
                    // 展开/收起按钮固定宽度，文字由「查看(n)」变「收起」时按钮尺寸不跳变
                    Button {
                        toggleReplies(comment)
                    } label: {
                        if loadingReplies.contains(comment.id) {
                            ProgressView().controlSize(.small).frame(width: 96).frame(minHeight: 40)
                        } else {
                            commentPill(
                                icon: "bubble.left",
                                text: expandedReplies.contains(comment.id) ? "收起" : "查看(\(replyTotal))",
                                active: expandedReplies.contains(comment.id),
                                fixedWidth: 96
                            )
                        }
                    }
                    .buttonStyle(PressableButtonStyle())
                    .frame(width: 96)
                    .accessibilityLabel(expandedReplies.contains(comment.id) ? "收起回复" : "查看 \(replyTotal) 条回复")
                }
                Spacer(minLength: 4)
                Button {
                    toggleLike(comment.id)
                } label: {
                    commentPill(
                        icon: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup",
                        text: "\(comment.likes + (isLiked ? 1 : 0))",
                        active: isLiked
                    )
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("点赞 \(comment.likes + (isLiked ? 1 : 0))")
                .accessibilityAddTraits(isLiked ? .isSelected : [])

                Button {
                    actionTarget = comment
                } label: {
                    commentPill(icon: "ellipsis", text: "", active: false)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("更多操作")
            }

            if expandedReplies.contains(comment.id) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(loadedReplies) { reply in
                        replyRow(reply)
                    }
                    if !loadedReplies.isEmpty, loadedReplies.count % 20 == 0 {
                        Button {
                            loadMoreReplies(comment)
                        } label: {
                            if loadingReplies.contains(comment.id) {
                                ProgressView().controlSize(.small)
                            } else {
                                Text("加载更多回复").font(.caption2)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.leading, 12)
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        // 真液态玻璃卡片：去掉彩色渐变光晕与重阴影，只保留材质与 0.5pt 描边
        .background {
            // 与 GlassCard 同一材质：半透明底 + 真玻璃 + 浅色白提亮 / 深色自适应
            GlassCardSurface(shape: cardShape)
        }
        .overlay(cardShape.stroke(Color(uiColor: .separator).opacity(0.55), lineWidth: 0.5))
    }

    private func commentPill(icon: String, text: String, active: Bool, fixedWidth: CGFloat? = nil) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
            if !text.isEmpty {
                Text(text)
                    .font(.caption.weight(.medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(fixedWidth == nil ? nil : 1)
                    .fixedSize(horizontal: false, vertical: fixedWidth == nil)
            }
        }
        .foregroundStyle(active ? (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color) : Color.primary.opacity(0.82))
        .padding(.horizontal, text.isEmpty ? 10 : (fixedWidth == nil ? 12 : 4))
        .frame(width: fixedWidth)
        .frame(minHeight: 40)
        .liquidGlassButton(.capsule, selected: active, accent: SettingsStore.shared.accent.color, insetY: 4)
        .contentShape(Capsule())
    }

    private func commentIdentityView(_ comment: Comment) -> some View {
        let meta = [comment.timeText, (SettingsStore.shared.replyShowLocation && SettingsStore.shared.replyShowIP) ? comment.location : ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
        let authorBadge = AuthorBadgeStore.shared.badges[comment.authorMid]
        return HStack(alignment: .top, spacing: 10) {
            AsyncAvatar(url: comment.avatar, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(comment.author)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(comment.isUploader ? uploaderNameColor : Color.primary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    if let official = authorBadge?.officialVerify, official.isVerified {
                        OfficialVerifyBadge(type: official.type, size: 15)
                    }
                    LevelBadge(level: comment.level, isVip: comment.isVip)
                    if comment.isPinned {
                        Label("置顶", systemImage: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                if !meta.isEmpty {
                    Text(meta)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .contentShape(Rectangle())
    }

    private func replyRow(_ reply: Comment) -> some View {
        let location = (SettingsStore.shared.replyShowLocation && SettingsStore.shared.replyShowIP && reply.location != "置顶")
            ? reply.location : ""
        return HStack(alignment: .top, spacing: 6) {
            Group {
                if reply.authorMid > 0 {
                    NavigationLink(value: Route.user(Uploader(id: reply.authorMid, name: reply.author, face: reply.avatar))) {
                        replyContent(reply, location: location)
                    }
                    .buttonStyle(.plain)
                } else {
                    replyContent(reply, location: location)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func replyContent(_ reply: Comment, location: String) -> some View {
        let authorBadge = AuthorBadgeStore.shared.badges[reply.authorMid]
        return HStack(alignment: .top, spacing: 6) {
            AsyncAvatar(url: reply.avatar, size: 22)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(reply.author)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(reply.isUploader ? uploaderNameColor : Color.primary)
                    if let official = authorBadge?.officialVerify, official.isVerified {
                        OfficialVerifyBadge(type: official.type, size: 12)
                    }
                    LevelBadge(level: reply.level, isVip: reply.isVip)
                }
                CommentRichText(content: reply.content, emotes: reply.emotes, fontSize: 13, lineLimit: nil)
                    .foregroundStyle(.secondary)
                if !location.isEmpty {
                    Text(location)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .contentShape(Rectangle())
    }

    // MARK: 输入栏

    private static let defaultEmoteTokens = [
        "[doge]", "[妙啊]", "[吃瓜]", "[点赞]", "[鼓掌]", "[思考]", "[笑]", "[笑哭]",
        "[打call]", "[给心心]", "[热词系列_知识增加]", "[脱单doge]",
    ]
    private static let emoteCacheKey = "biliplus.replyEmoteCatalog"

    private static func loadCachedEmotes() -> [String: String] {
        UserDefaults.standard.dictionary(forKey: emoteCacheKey) as? [String: String] ?? [:]
    }

    private var availableEmoteTokens: [String] {
        let defaults = Self.defaultEmoteTokens
        let extra = emoteCatalog.keys.filter { !defaults.contains($0) }.sorted().prefix(40)
        return defaults + Array(extra)
    }

    private var hasEmoteInDraft: Bool {
        emoteCatalog.keys.contains { draft.contains($0) }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if SettingsStore.shared.replyShowEmote {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(availableEmoteTokens, id: \.self) { emote in
                            Button {
                                draft += emote
                            } label: {
                                EmoteButtonImage(url: emoteCatalog[emote])
                                    .frame(width: 26, height: 26)
                                    .padding(.horizontal, 3)
                                    .padding(.vertical, 2)
                            }
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .accessibilityLabel(emote)
                            .accessibilityIdentifier("emote-button-\(emote)")
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollClipDisabled()
                .frame(height: 38)
            }

            // 草稿富文本预览：把 [doge] 等占位符实时渲染成官方表情图，提交时仍按 B 站接口发送占位符文本
            if hasEmoteInDraft {
                CommentRichText(content: draft, emotes: emoteCatalog, fontSize: 15, lineLimit: 3)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 4)
                    .accessibilityIdentifier("draft-emote-preview")
            }

            if let replyTo {
                HStack(spacing: 6) {
                    Button {
                        self.replyTo = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    Text("回复 \(replyTo.author)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                }
            }

            HStack(alignment: .bottom, spacing: 8) {
                TextEditor(text: $draft)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .accessibilityIdentifier("comment-composer-input")
                    .focused($composerFocused)
                    .padding(.horizontal, 6)
                    .frame(height: inputHeight)
                    .glassField(inputHeight > 46 ? .rounded : .capsule, focused: composerFocused)
                    .overlay(alignment: .topLeading) {
                        if draft.isEmpty {
                            Text(replyTo == nil ? "写下评论…" : "写下回复…")
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .padding(.leading, 20)
                                .padding(.top, 9)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(height: inputHeight, alignment: .bottom)

                Button {
                    sendComment()
                } label: {
                    Group {
                        if sending {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("发送")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 64, height: 44)
                    .glassEffect(Glass.regular.tint(SettingsStore.shared.accent.color.opacity(0.85)), in: Capsule())
                }
                .buttonStyle(.plain)
                .frame(width: 64, height: inputHeight, alignment: .bottom)
                .layoutPriority(1)
                .disabled(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("comment-send-button")
            }
            .onChange(of: draft) { _, newValue in
                let next = Self.computeInputHeight(for: newValue, width: Self.composerTextWidth)
                if abs(next - inputHeight) > 0.5 {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { inputHeight = next }
                }
            }

            if !sendError.isEmpty {
                Text(sendError)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
            }
        }
    }

    /// 输入框内文字可用宽度（屏幕宽减去左右页边距、发送按钮与列间距后的实测宽度），固定常量避免几何反馈循环
    private static var composerTextWidth: CGFloat { UIScreen.main.bounds.width - 124 }

    private static func computeInputHeight(for text: String, width: CGFloat) -> CGFloat {
        guard !text.isEmpty else { return 44 }
        let font = UIFont.preferredFont(forTextStyle: .body)
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: width, height: 1000),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font],
            context: nil
        )
        // TextEditor 自带上下各约 8pt 内边距：44pt 起跳，换行后按真实行高增长，上限 110pt
        return min(110, max(44, ceil(rect.height) + 22))
    }

    @MainActor
    private func mergeEmotesFromLoadedComments() {
        var merged = Self.loadCachedEmotes()
        for c in comments {
            merged.merge(c.emotes) { _, new in new }
            for r in c.replies { merged.merge(r.emotes) { _, new in new } }
        }
        for list in extraReplies.values {
            for r in list { merged.merge(r.emotes) { _, new in new } }
        }
        emoteCatalog = merged
        if !merged.isEmpty { UserDefaults.standard.set(merged, forKey: Self.emoteCacheKey) }
    }

    @MainActor
    private func loadEmoteCatalogIfNeeded() async {
        let defaults = Set(Self.defaultEmoteTokens)
        if defaults.isSubset(of: Set(emoteCatalog.keys)) { return }
        let fetched = await BiliService.shared.replyEmotes()
        guard !fetched.isEmpty else { return }
        emoteCatalog.merge(fetched) { _, new in new }
        UserDefaults.standard.set(emoteCatalog, forKey: Self.emoteCacheKey)
    }

    private func sendComment() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }
        guard AccountStore.shared.isSignedIn else {
            sendError = "请先登录后发表评论"
            return
        }
        let finalText = replyTo == nil ? text : "@\(replyTo!.author) \(text)"
        sending = true
        sendError = ""
        Task {
            let result = await BiliService.shared.addComment(oid: oid, type: replyType, message: finalText)
            sending = false
            if result.ok {
                draft = ""
                replyTo = nil
                sentFeedbackCount += 1
                await load(reset: true)
            } else {
                sendError = result.message
            }
        }
    }

    private func toggleText(_ id: Int64) {
        if expandedText.contains(id) { expandedText.remove(id) } else { expandedText.insert(id) }
    }

    private func toggleReplies(_ comment: Comment) {
        if expandedReplies.contains(comment.id) {
            expandedReplies.remove(comment.id)
            return
        }
        expandedReplies.insert(comment.id)
        guard extraReplies[comment.id] == nil else { return }
        Task {
            loadingReplies.insert(comment.id)
            let replies = await BiliService.shared.commentReplies(oid: oid, root: comment.id, page: 1, type: replyType)
            loadingReplies.remove(comment.id)
            if !replies.isEmpty || comment.replies.isEmpty {
                extraReplies[comment.id] = replies
                replyPages[comment.id] = 1
            }
        }
    }

    private func loadMoreReplies(_ comment: Comment) {
        guard !loadingReplies.contains(comment.id) else { return }
        let next = (replyPages[comment.id] ?? 1) + 1
        Task {
            loadingReplies.insert(comment.id)
            let replies = await BiliService.shared.commentReplies(oid: oid, root: comment.id, page: next, type: replyType)
            loadingReplies.remove(comment.id)
            if !replies.isEmpty {
                let existing = Set((extraReplies[comment.id] ?? comment.replies).map(\.id))
                let fresh = replies.filter { !existing.contains($0.id) }
                extraReplies[comment.id] = (extraReplies[comment.id] ?? comment.replies) + fresh
                replyPages[comment.id] = next
            }
        }
    }

    private func toggleLike(_ id: Int64) {
        guard AccountStore.shared.isSignedIn else {
            sendError = "请先登录后点赞评论"
            return
        }
        let target = !liked.contains(id)
        Task {
            let result = await BiliService.shared.likeComment(
                oid: oid, rpid: id, liked: target, type: replyType
            )
            if result.ok {
                if target { liked.insert(id) } else { liked.remove(id) }
            } else {
                await MainActor.run { sendError = result.message }
            }
        }
    }

    private func toggleDislike(_ id: Int64) {
        guard AccountStore.shared.isSignedIn else {
            sendError = "请先登录后点踩评论"
            return
        }
        let target = !disliked.contains(id)
        Task {
            let result = await BiliService.shared.hateComment(
                oid: oid, rpid: id, hated: target, type: replyType
            )
            if result.ok {
                if target { disliked.insert(id) } else { disliked.remove(id) }
            } else {
                await MainActor.run { sendError = result.message }
            }
        }
    }

    private func submitReport() {
        guard let target = reportTarget else { return }
        let reason = reportReason
        let detail = reportDetail
        reportTarget = nil
        reportDetail = ""
        showReport = false
        Task {
            let result = await BiliService.shared.reportComment(
                oid: oid,
                rpid: target.id,
                reason: reason,
                content: detail.isEmpty ? nil : detail,
                type: replyType
            )
            await MainActor.run { sendError = result.message }
        }
    }
}


extension Notification.Name {
    /// 视频详情页底部「写评论」按钮请求弹出评论输入
    static let biliPlusFocusCommentComposer = Notification.Name("biliPlusFocusCommentComposer")
    /// 视频详情页底部排序菜单请求切换评论排序，object 为 CommentSort.rawValue
    static let biliPlusSetCommentSort = Notification.Name("biliPlusSetCommentSort")
}


// MARK: - 评论富文本与图片

/// 评论正文：把 `[doge]` 等占位符替换成 B 站官方表情图片，和文字在同一行内混排。
struct CommentRichText: View {
    let content: String
    let emotes: [String: String]
    let fontSize: CGFloat
    let lineLimit: Int?
    @State private var images: [String: UIImage] = [:]

    var body: some View {
        let text = buildText()
        Group {
            if let lineLimit {
                text.lineLimit(lineLimit)
            } else {
                text
            }
        }
        .font(.system(size: fontSize))
        .fixedSize(horizontal: false, vertical: true)
        .task(id: content + "|\(emotes.count)") {
            await loadEmotes()
        }
    }

    private func buildText() -> Text {
        guard !emotes.isEmpty else { return Text(content) }
        let keys = emotes.keys.sorted { $0.count > $1.count }
        var result = Text("")
        var remaining = content
        while !remaining.isEmpty {
            var earliest: (key: String, range: Range<String.Index>)?
            for key in keys {
                if let range = remaining.range(of: key) {
                    if earliest == nil || range.lowerBound < earliest!.range.lowerBound {
                        earliest = (key, range)
                    }
                }
            }
            guard let match = earliest else {
                result = result + Text(remaining)
                break
            }
            if match.range.lowerBound > remaining.startIndex {
                result = result + Text(String(remaining[remaining.startIndex..<match.range.lowerBound]))
            }
            if let image = images[match.key] {
                result = result + Text(Image(uiImage: image)).baselineOffset(-3)
            } else {
                result = result + Text(match.key)
            }
            remaining = String(remaining[match.range.upperBound...])
        }
        return result
    }

    @MainActor
    private func loadEmotes() async {
        guard !emotes.isEmpty else { return }
        for (key, raw) in emotes where images[key] == nil {
            guard let image = await RemoteImageLoader.shared.image(for: raw) else { continue }
            let side: CGFloat = max(fontSize + 3, 18)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
            let resized = renderer.image { _ in
                image.draw(in: CGRect(x: 0, y: 0, width: side, height: side))
            }
            images[key] = resized
        }
    }
}

/// 评论图片：加载后按原始宽高比等比缩放，最长边 150pt；失败时保留占位，不参与其它图片布局。
struct CommentImageView: View {
    let url: String
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                let aspect = image.size.width / max(image.size.height, 1)
                let width: CGFloat = aspect >= 1 ? 150 : 150 * aspect
                let height: CGFloat = aspect >= 1 ? 150 / aspect : 150
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: max(width, 1), height: max(height, 1))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .onTapGesture { ImageLightboxState.shared.present(url: url) }
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.clear)
                    .glassBadge(.rounded)
                    .frame(width: 96, height: 96)
                    .overlay {
                        if failed {
                            Image(systemName: "photo")
                                .foregroundStyle(.secondary)
                        } else {
                            ProgressView().controlSize(.small)
                        }
                    }
            }
        }
        .task(id: url) {
            image = await RemoteImageLoader.shared.image(for: url)
            failed = image == nil
        }
    }
}


/// 表情选择栏里的单个官方表情图：无 URL 时先画笑脸图标占位（绝不显示 [doge] 文字），URL 就绪后自动替换
private struct EmoteButtonImage: View {
    let url: String?
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                Image(systemName: "face.smiling")
                    .font(.system(size: 20))
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: url) {
            guard let url, !url.isEmpty else { image = nil; return }
            image = await RemoteImageLoader.shared.image(for: url)
        }
    }
}
