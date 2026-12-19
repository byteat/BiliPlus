import SwiftUI

/// 消息中心：私信会话列表
struct MessagesView: View {
    @State private var sessions: [IMSession] = []
    @State private var isLoading = true

    var body: some View {
        ScrollView {
            if !AccountStore.shared.isSignedIn {
                SignInRequiredView(message: "登录后查看私信会话")
            } else if isLoading && sessions.isEmpty {
                ProgressView("正在加载消息…")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
            } else if sessions.isEmpty {
                EmptyStateView(
                    symbol: "message",
                    title: "暂无消息",
                    message: "B 站私信会话会显示在这里"
                )
                .padding(.top, 60)
            } else {
                LazyVStack(spacing: 0) {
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
                    Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
                .padding(.horizontal, 14)
                .padding(.top, 8)
            }
        }
        .background(WallpaperBackground())
        .navigationTitle("消息")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func sessionRow(_ session: IMSession) -> some View {
        HStack(spacing: 12) {
            AsyncAvatar(url: session.faceURL, size: 46)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(session.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer()
                    Text(session.timeText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text(session.lastMessage.isEmpty ? "（暂无消息）" : session.lastMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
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
        let raw = await BiliService.shared.imSessions()
        var enriched: [IMSession] = []
        for item in raw {
            if let card = await BiliService.shared.userCard(mid: item.talkerID) {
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
                enriched.append(item)
            }
        }
        sessions = enriched
    }
}

/// 私信聊天页
struct ChatView: View {
    let session: IMSession

    @State private var messages: [IMMessage] = []
    @State private var draft = ""
    @State private var isLoading = true
    @State private var sending = false
    @State private var errorText = ""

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
                        withAnimation(.snappy) { proxy.scrollTo(last, anchor: .bottom) }
                    }
                }
            }
            .background(WallpaperBackground())

            composer
        }
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func bubble(_ message: IMMessage) -> some View {
        let isMine = message.senderUID == selfUID
        return HStack {
            if isMine { Spacer(minLength: 50) }
            VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
                Text(message.text)
                    .font(.subheadline)
                    .foregroundStyle(isMine ? .white : .primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        isMine
                            ? SettingsStore.shared.accent.color
                            : Color(uiColor: .secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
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
            HStack(spacing: 8) {
                TextField("发消息…", text: $draft)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        Color(uiColor: .secondarySystemGroupedBackground),
                        in: Capsule()
                    )
                Button {
                    send()
                } label: {
                    if sending {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(SettingsStore.shared.accent.color)
                    }
                }
                .buttonStyle(.plain)
                .disabled(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)
        }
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

    @MainActor
    private func load() async {
        guard AccountStore.shared.isSignedIn else {
            isLoading = false
            return
        }
        let loaded = await BiliService.shared.imMessages(talkerID: session.talkerID)
        if !loaded.isEmpty || messages.isEmpty {
            messages = loaded
        }
        isLoading = false
    }
}
