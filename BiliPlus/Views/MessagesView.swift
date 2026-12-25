import SwiftUI
import UIKit

/// 消息中心：私信会话 + 回复 / @我的 / 收到的赞
struct MessagesView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var tab: MessageTab = .im
    @State private var sessions: [IMSession] = []
    @State private var feedItems: [MessageFeedItem] = []
    @State private var isLoading = true
    @State private var safariURL: SafariURL?
    /// 统一下拉刷新状态（与首页同一套共享实现）
    @State private var pullState = PullRefreshState()

    private var tabs: [MessageTab] {
        MessageTab.allCases.filter { $0 != .like || !SettingsStore.shared.hideLikeMessage }
    }

    var body: some View {
        ScrollView {
            if !AccountStore.shared.isSignedIn {
                SignInRequiredView(message: "登录后查看消息与私信")
                    .padding(.top, 30)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    SegmentedPills(items: tabs, label: { $0.rawValue }, selection: $tab)

                    if isLoading {
                        ProgressView("正在加载消息…")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 70)
                    } else if tab == .im {
                        if sessions.isEmpty {
                            EmptyStateView(symbol: "message", title: "暂无消息", message: "B 站私信会话会显示在这里")
                                .padding(.top, 40)
                        } else {
                            sessionList
                        }
                    } else {
                        if feedItems.isEmpty {
                            EmptyStateView(symbol: "bell", title: "暂无\(tab.rawValue)", message: "新的消息会显示在这里")
                                .padding(.top, 40)
                        } else {
                            feedList
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 8 + pullState.safeAreaExtraInset)
                .padding(.bottom, 30)
            }
        }
        .pullToRefresh(state: pullState) {
            await load()
            await AccountStore.shared.refreshUnreadCounts()
        }
        .background(WallpaperBackground())
        .navigationTitle("消息")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: tab) { await load() }
        .onReceive(NotificationCenter.default.publisher(for: .biliPlusIMRead)) { _ in
            Task {
                await load()
                await AccountStore.shared.refreshUnreadCounts()
            }
        }
        .sheet(item: $safariURL) { item in
            SafariView(url: item.url).ignoresSafeArea()
        }
    }

    private var sessionList: some View {
        VStack(spacing: 0) {
            ForEach(sessions) { session in
                NavigationLink {
                    ChatView(session: session)
                } label: {
                    sessionRow(session)
                }
                .buttonStyle(PressableButtonStyle())
                Divider().padding(.leading, 64)
            }
        }
        .background(
            GlassCardSurface(shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
        )
        .appSurfaceBorder(cornerRadius: 14)
    }

    private var feedList: some View {
        VStack(spacing: 10) {
            ForEach(feedItems) { item in
                feedRow(item)
            }
        }
    }

    @ViewBuilder
    private func feedRow(_ item: MessageFeedItem) -> some View {
        if let url = item.targetURL {
            Button {
                safariURL = SafariURL(url: url)
            } label: {
                feedRowContent(item, showsChevron: true)
            }
            .buttonStyle(PressableButtonStyle())
        } else {
            feedRowContent(item, showsChevron: false)
        }
    }

    private func feedRowContent(_ item: MessageFeedItem, showsChevron: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            AsyncAvatar(url: item.avatar, size: 42)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.author)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    PillLabel(item.kind)
                    Spacer()
                    Text(item.timeText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text(item.text.isEmpty ? "（无文字内容）" : item.text)
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.86))
                    .lineLimit(3)
                Text(item.source)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            GlassCardSurface(shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
        )
        .appSurfaceBorder(cornerRadius: 14)
    }

    private func sessionRow(_ session: IMSession) -> some View {
        HStack(spacing: 12) {
            AsyncAvatar(url: session.faceURL, size: 46)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(session.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Text(session.timeText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text(session.lastMessage.isEmpty ? "（暂无消息）" : session.lastMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if session.unread > 0 {
                        Text(session.unread > 99 ? "99+" : "\(session.unread)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.red, in: Capsule())
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    @MainActor
    private func load() async {
        guard AccountStore.shared.isSignedIn else {
            isLoading = false
            return
        }
        isLoading = true
        defer { isLoading = false }
        switch tab {
        case .im:
            feedItems = []
            let raw = await BiliService.shared.imSessions()
            var enriched: [IMSession] = []
            // 系统会话（如 844424930131964/965/966）名片接口返回 -404，无公开昵称；
            // 按列表从上到下的顺序，把未取到昵称的会话依次命名为社区中心、服务通知、创作助手。
            let systemFallbackNames = ["社区中心", "服务通知", "创作助手"]
            var unresolvedIndex = 0
            for item in raw {
                if let card = await BiliService.shared.userCard(mid: item.talkerID) {
                    NSLog("%@", "[IM] session talker=\(item.talkerID) cardName=\(card.name) hasFace=\(!card.face.isEmpty)")
                    enriched.append(
                        IMSession(
                            talkerID: item.talkerID,
                            name: card.name,
                            faceURL: card.face,
                            lastMessage: item.lastMessage,
                            timestamp: item.timestamp,
                            unread: item.unread
                        )
                    )
                } else {
                    let fallback = unresolvedIndex < systemFallbackNames.count
                        ? systemFallbackNames[unresolvedIndex]
                        : item.name
                    unresolvedIndex += 1
                    NSLog("%@", "[IM] session talker=\(item.talkerID) cardName=nil fallback=\(fallback) last=\(item.lastMessage.prefix(24))")
                    enriched.append(
                        IMSession(
                            talkerID: item.talkerID,
                            name: fallback,
                            faceURL: item.faceURL,
                            lastMessage: item.lastMessage,
                            timestamp: item.timestamp,
                            unread: item.unread
                        )
                    )
                }
            }
            sessions = enriched.map { item in
                IMSession(
                    talkerID: item.talkerID,
                    name: item.name,
                    faceURL: item.faceURL,
                    lastMessage: item.lastMessage,
                    timestamp: item.timestamp,
                    unread: AccountStore.shared.effectiveIMUnread(talkerID: item.talkerID, timestamp: item.timestamp, unread: item.unread)
                )
            }
            await AccountStore.shared.refreshUnreadCounts()
        case .reply:
            feedItems = await BiliService.shared.messageReplies()
        case .at:
            feedItems = await BiliService.shared.messageAts()
        case .like:
            feedItems = await BiliService.shared.messageLikes()
        }
    }
}

/// 私信聊天页
struct ChatView: View {
    @Environment(\.colorScheme) private var colorScheme
    let session: IMSession

    @State private var messages: [IMMessage] = []
    @State private var draft = ""
    @State private var isLoading = true
    @State private var safariURL: SafariURL?
    @State private var sending = false
    @State private var errorText = ""
    @State private var showEmoji = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private let quickEmojis = ["😀", "😂", "🥰", "😎", "🤔", "😭", "👍", "🎉", "❤️", "🔥", "👏", "🙏", "✨", "😅", "🤣", "😍", "🥳", "😴", "🤝", "💯", "🌹", "🍺", "☕️", "🐱"]

    private var selfUID: Int { AccountStore.shared.profile.mid }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        if isLoading && messages.isEmpty {
                            ProgressView("正在加载聊天记录…")
                                .padding(.top, 60)
                        } else if messages.isEmpty {
                            EmptyStateView(
                                symbol: "bubble.left.and.bubble.right",
                                title: "还没有消息",
                                message: "发送第一条私信打个招呼吧"
                            )
                            .padding(.top, 40)
                        } else {
                            ForEach(messages) { message in
                                bubble(message)
                                    .id(message.id)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last?.id {
                        withAnimation(reduceMotion ? nil : MotionToken.ui) { proxy.scrollTo(last, anchor: .bottom) }
                    }
                }
            }
            .background(WallpaperBackground())

            composer
        }
        // 整页（含输入栏下方底部安全区）都透出自定义壁纸/系统背景，不再由 .bar 实底截出黑色底部
        .background(WallpaperBackground())
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .edgeSwipeBack()
    }

    @ViewBuilder
    private func bubble(_ message: IMMessage) -> some View {
        if message.isSystemTip {
            systemTip(message)
        } else {
            chatBubble(message)
        }
    }

    /// 系统提示（如「对方关注或回复你之前，你只能发送1条文字消息」）：整行居中、中性浅胶囊，
    /// 不再是靠左的聊天气泡；浅色为极浅中性填充，深色为 8% 白，避免压暗过深。
    private func systemTip(_ message: IMMessage) -> some View {
        Text(message.text)
            .font(.caption)
            // 小字（≤17pt）需 ≥4.5:1 对比度：secondary 在浅色浅胶囊上仅 3.11:1，
            // 改为 primary 75%（浅色约 8:1、深色约 10:1），仍弱于聊天气泡正文，不抢层级
            .foregroundStyle(Color.primary.opacity(0.75))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background {
                if reduceTransparency {
                    Capsule().fill(Color(uiColor: .secondarySystemGroupedBackground))
                } else {
                    Capsule().fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
                }
            }
            .overlay(Capsule().stroke(Color(uiColor: .separator).opacity(0.55), lineWidth: 0.5))
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
    }

    private func chatBubble(_ message: IMMessage) -> some View {
        let isMine = message.senderUID == selfUID
        let bubbleShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return HStack {
            if isMine { Spacer(minLength: 50) }
            VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
                Text(message.text)
                    .font(.subheadline)
                    // 气泡统一为液态玻璃：己方用强调色轻染的柔和玻璃胶囊，对方用中性提亮玻璃；
                    // 两种底色都偏亮/偏透，文字统一用 primary 保证浅色与深色模式下的对比度。
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background {
                        if isMine {
                            RestingGlassPill(shape: AnyShape(bubbleShape), accent: SettingsStore.shared.accent.color)
                        } else {
                            GlassCardSurface(shape: bubbleShape)
                        }
                    }
                    .overlay(bubbleShape.stroke(Color(uiColor: .separator).opacity(0.65), lineWidth: 0.5))
                Text(message.timeText)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            if !isMine { Spacer(minLength: 50) }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !errorText.isEmpty {
                Text(errorText)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 16)
            }
            if showEmoji {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(quickEmojis, id: \.self) { emoji in
                            Button {
                                draft += emoji
                            } label: {
                                Text(emoji)
                                    .font(.title3)
                                    .frame(width: 40, height: 40)
                                    .liquidGlassButton(.circle, insetY: 4)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(PressableButtonStyle())
                            .accessibilityLabel("插入表情 \(emoji)")
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                }
            }
            HStack(spacing: 8) {
                Button {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { showEmoji.toggle() }
                } label: {
                    Image(systemName: showEmoji ? "keyboard" : "face.smiling")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(showEmoji ? (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color) : Color.primary)
                        .frame(width: 42, height: 42)
                        .contentShape(Circle())
                        .liquidGlassButton(.circle, selected: showEmoji, accent: SettingsStore.shared.accent.color, insetY: 0)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel(showEmoji ? "收起表情" : "表情")
                TextField("发消息…", text: $draft)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .glassField(.capsule)
                Button {
                    send()
                } label: {
                    if sending {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(canSendDraft ? (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color) : Color.secondary)
                            .frame(width: 40, height: 40)
                            .contentShape(Circle())
                            .liquidGlassButton(.circle, selected: canSendDraft, accent: SettingsStore.shared.accent.color, insetY: 0)
                            .frame(width: 44, height: 44)
                    }
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(!canSendDraft)
                .accessibilityLabel("发送私信")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
    }

    private var canSendDraft: Bool {
        !sending && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }
        guard AccountStore.shared.isSignedIn else {
            errorText = "请先登录后再发送私信"
            return
        }
        sending = true
        errorText = ""
        Task {
            let result = await BiliService.shared.sendIMMessage(talkerID: session.talkerID, text: text)
            sending = false
            if result.ok {
                draft = ""
                await load()
            } else {
                errorText = result.message
            }
        }
    }

    /// 仅 Debug 截图走查用（--screenshot-chat-demo）：不联网，用固定样例展示气泡与系统提示排版。
    /// Release 构建不编译样例消息，也不解析该参数。
    private var isDemoScreenshot: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("--screenshot-chat-demo")
        #else
        return false
        #endif
    }

    #if DEBUG
    private func loadDemoMessages() {
        messages = [
            IMMessage(id: "demo-tip", senderUID: 0, timestamp: 0, text: "对方关注或回复你之前，你只能发送1条文字消息", seqno: 0, isSystemTip: true),
            IMMessage(id: "demo-peer", senderUID: session.talkerID, timestamp: Int(Date().timeIntervalSince1970) - 120, text: "你好，这个视频的背景音乐是什么？", seqno: 1),
            IMMessage(id: "demo-mine", senderUID: selfUID, timestamp: Int(Date().timeIntervalSince1970) - 60, text: "是《千年幻想乡》，简介里有写～", seqno: 2),
        ]
        isLoading = false
    }
    #endif

    @MainActor
    private func load() async {
        #if DEBUG
        if isDemoScreenshot {
            loadDemoMessages()
            return
        }
        #endif
        guard AccountStore.shared.isSignedIn else {
            isLoading = false
            return
        }
        let loaded = await BiliService.shared.imMessages(talkerID: session.talkerID)
        if !loaded.isEmpty || messages.isEmpty {
            messages = loaded
        }
        isLoading = false
        // 打开会话后把最后一条消息序号回报给 B 站（标记已读）
        if let last = messages.last, last.seqno > 0 {
            let ok = await BiliService.shared.ackIMSession(talkerID: session.talkerID, seqno: last.seqno)
            if ok {
                // ack 已被服务端接受：本地立即清零该会话未读并刷新角标，不依赖服务端 unread_count 的更新时延
                AccountStore.shared.markIMSessionRead(talkerID: session.talkerID, upToTimestamp: session.timestamp)
                AccountStore.shared.messageUnread = max(0, AccountStore.shared.messageUnread - max(session.unread, 0))
                NotificationCenter.default.post(name: .biliPlusIMRead, object: nil)
            }
        } else {
            NSLog("%@", "[IM] ack skipped talker=\(session.talkerID) messages=\(messages.count) lastSeqno=\(messages.last?.seqno ?? 0)")
        }
    }
}

extension Notification.Name {
    static let biliPlusIMRead = Notification.Name("biliPlusIMRead")
}
