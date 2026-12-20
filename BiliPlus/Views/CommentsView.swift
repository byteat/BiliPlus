import SwiftUI
import UIKit

/// 评论区：热/新排序、长文折叠、楼中楼、本地追加评论（官网 1072）
struct CommentsView: View {
    let oid: Int
    let replyType: Int

    init(aid: Int) {
        self.oid = aid
        self.replyType = 1
        _sort = State(initialValue: SettingsStore.shared.replyDefaultSort == "new" ? .newest : .hot)
    }

    init(oid: Int, type: Int = 17) {
        self.oid = oid
        self.replyType = type
        _sort = State(initialValue: SettingsStore.shared.replyDefaultSort == "new" ? .newest : .hot)
    }

    @State private var sort: CommentSort = .hot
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
            HStack {
                Text("评论 \(total > 0 ? total : allComments.count)")
                    .font(.headline)
                Spacer()
                SegmentedPills(items: CommentSort.allCases, label: { $0.label }, selection: $sort)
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
                    .buttonStyle(.plain)
                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                    .disabled(isLoadingMore)
                }
            }

            composer
        }
        .task(id: sort) {
            await load(reset: true)
        }
        .sheet(isPresented: $showReport) {
            reportSheet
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
    }

    @MainActor
    private func loadMore() async {
        guard !isLoadingMore, !isEnd else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        await load(reset: false)
    }

    // MARK: 评论卡片

    @ViewBuilder
    private func commentCard(_ comment: Comment) -> some View {
        let isLong = comment.content.count > 120 || comment.content.filter { $0 == "\n" }.count >= 2
        let isExpanded = expandedText.contains(comment.id)
        let isLiked = liked.contains(comment.id)
        let loadedReplies = extraReplies[comment.id] ?? comment.replies
        let replyTotal = max(comment.replies.count, loadedReplies.count)

        GlassCard(cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    AsyncAvatar(url: comment.avatar, size: 34)
                    HStack(spacing: 6) {
                        Text(comment.author)
                            .font(.subheadline.weight(.semibold))
                        PillLabel("LV\(comment.level)", symbol: "diamond.fill")
                        if comment.isUploader {
                            PillLabel("UP", symbol: "crown.fill")
                        }
                        if comment.isPinned {
                            PillLabel("置顶", symbol: "pin.fill")
                        }
                    }
                    Spacer()
                }

                Text(comment.content)
                    .font(.footnote)
                    .lineLimit(isExpanded ? nil : SettingsStore.shared.replyFoldLines)
                    .fixedSize(horizontal: false, vertical: true)

                if isLong {
                    Button {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { toggleText(comment.id) }
                    } label: {
                        Text(isExpanded ? "收起" : "展开全文（超过 8 行）")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(SettingsStore.shared.accent.color)
                    }
                    .buttonStyle(.plain)
                }

                if SettingsStore.shared.replyShowImages && !comment.imageURLs.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(comment.imageURLs, id: \.self) { url in
                                CoverImage(url: url, cornerRadius: 8)
                                    .frame(width: 84, height: 84)
                            }
                        }
                    }
                    .scrollClipDisabled()
                }

                HStack(spacing: 12) {
                    Text(comment.timeText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if SettingsStore.shared.replyShowLocation && SettingsStore.shared.replyShowIP && !comment.location.isEmpty {
                        Text(comment.location)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !comment.replies.isEmpty || loadedReplies.isEmpty == false || replyTotal > 0 {
                        Button {
                            toggleReplies(comment)
                        } label: {
                            if loadingReplies.contains(comment.id) {
                                ProgressView().controlSize(.small)
                            } else {
                                Text(expandedReplies.contains(comment.id)
                                     ? "收起回复" : "查看\(replyTotal)条回复")
                                    .font(.caption2)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        replyTo = comment
                    } label: {
                        Text("回复").font(.caption2)
                    }
                    .buttonStyle(.plain)
                    Button {
                        toggleLike(comment.id)
                    } label: {
                        Label("\(comment.likes + (isLiked ? 1 : 0))",
                              systemImage: isLiked ? "heart.fill" : "heart")
                            .font(.caption2)
                            .foregroundStyle(isLiked ? .pink : .secondary)
                    }
                    .buttonStyle(.plain)
                    Button {
                        toggleDislike(comment.id)
                    } label: {
                        Image(systemName: disliked.contains(comment.id)
                              ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                            .font(.caption2)
                            .foregroundStyle(disliked.contains(comment.id) ? .orange : .secondary)
                    }
                    .buttonStyle(.plain)
                    Button {
                        reportTarget = comment
                        reportDetail = ""
                        showReport = true
                    } label: {
                        Image(systemName: "flag")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                if expandedReplies.contains(comment.id) {
                    VStack(alignment: .leading, spacing: 6) {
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
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func replyRow(_ reply: Comment) -> some View {
        HStack(alignment: .top, spacing: 6) {
            AsyncAvatar(url: reply.avatar, size: 22)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(reply.author)
                        .font(.caption2.weight(.semibold))
                    if reply.isUploader {
                        PillLabel("UP", symbol: "crown.fill")
                    }
                }
                Text(reply.content)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 输入栏

    private var composer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if SettingsStore.shared.replyShowEmote {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(["[doge]", "[笑]", "[笑哭]", "[妙啊]", "[吃瓜]", "[点赞]", "[鼓掌]", "[思考]"], id: \.self) { emote in
                            Button {
                                draft += emote
                            } label: {
                                Text(emote)
                                    .font(.caption)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollClipDisabled()
            }
            HStack(spacing: 8) {
                if let replyTo {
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
                        .lineLimit(1)
                }

                TextField(replyTo == nil ? "写下评论…" : "写下回复…", text: $draft)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)

                Button {
                    sendComment()
                } label: {
                    Group {
                        if sending {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("发送")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    .foregroundStyle(SettingsStore.shared.accent.color)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(6)
            .appGlass(.capsule)

            if !sendError.isEmpty {
                Text(sendError)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
            }
        }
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
