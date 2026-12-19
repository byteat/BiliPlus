import SwiftUI
import UIKit

/// 直播间：画面 + 弹幕 + 聊天列表 + 独立输入栏 + 更多菜单（官网 1072）
struct LiveRoomView: View {
    let title: String
    let viewers: Int

    private struct ChatMessage: Identifiable {
        let id = UUID()
        let author: String
        let text: String
        let isMine: Bool
        let symbol: String
    }

    @State private var messages: [ChatMessage] = [
        ChatMessage(author: "系统", text: "欢迎来到直播间，请遵守社区规范～",
                    isMine: false, symbol: "bell"),
        ChatMessage(author: "小透明", text: "主播今天状态很好！",
                    isMine: false, symbol: "face.smiling"),
        ChatMessage(author: "路过看看", text: "666",
                    isMine: false, symbol: "hand.thumbsup"),
    ]
    @State private var draft = ""
    @State private var following = false
    @State private var showFollowConfirm = false
    @State private var showUnfollowConfirm = false
    @State private var showRoomNumber = false
    @State private var showSchedule = false
    @State private var scheduleMinutes = 10
    @State private var scheduleNote = ""
    @State private var quality = "超清 1080P"

    private let roomNumber = 22637261

    var body: some View {
        VStack(spacing: 0) {
            stage
            chatList
            composer
        }
        .background(WallpaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { moreMenu }
        }
        .alert("确认关注主播？", isPresented: $showFollowConfirm) {
            Button("关注") { following = true }
            Button("取消", role: .cancel) {}
        }
        .alert("取消关注？", isPresented: $showUnfollowConfirm) {
            Button("取消关注", role: .destructive) { following = false }
            Button("保留关注", role: .cancel) {}
        }
        .alert("房间号", isPresented: $showRoomNumber) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("\(roomNumber)")
        }
        .sheet(isPresented: $showSchedule) { scheduleSheet }
    }

    // MARK: 直播画面

    private var stage: some View {
        ZStack(alignment: .topTrailing) {
            CoverImage(url: "", cornerRadius: 0)
                .overlay(
                    LinearGradient(
                        colors: [.black.opacity(0.5), .clear, .black.opacity(0.4)],
                        startPoint: .top, endPoint: .bottom
                    )
                )

            DanmakuOverlay()

            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 8) {
                    Menu {
                        ForEach(["超清 1080P", "高清 720P", "流畅 480P"], id: \.self) { option in
                            Button(option) { quality = option }
                        }
                    } label: {
                        PillLabel(quality, symbol: "tv")
                    }
                    .buttonStyle(.plain)
                    .appGlass(.capsule)

                    Button {
                        PlayerStore.shared.showDanmaku.toggle()
                    } label: {
                        PillLabel(
                            PlayerStore.shared.showDanmaku ? "弹幕开" : "弹幕关",
                            symbol: PlayerStore.shared.showDanmaku
                                ? "bubble.left.and.bubble.right.fill"
                                : "bubble.left.and.bubble.right"
                        )
                    }
                    .buttonStyle(.plain)
                    .appGlass(.capsule)
                }

                HStack(spacing: 6) {
                    PillLabel("\(compactNumber(viewers)) 人在线", symbol: "eye.fill")
                    if following {
                        PillLabel("已关注", symbol: "checkmark.seal.fill")
                    }
                }
            }
            .padding(10)
        }
        .frame(height: 220)
        .clipped()
    }

    // MARK: 聊天列表

    private var chatList: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(messages) { message in
                        chatRow(message)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .frame(maxHeight: .infinity)
            .onChange(of: messages.count) { _, _ in
                if let id = messages.last?.id {
                    withAnimation { proxy.scrollTo(id, anchor: .bottom) }
                }
            }
        }
    }

    private func chatRow(_ message: ChatMessage) -> some View {
        HStack(alignment: .top, spacing: 8) {
            ZStack {
                Circle()
                    .fill(SettingsStore.shared.accent.color.opacity(0.25))
                Image(systemName: message.symbol)
                    .font(.caption)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(message.author)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(message.text)
                    .font(.footnote)
                    .foregroundStyle(message.isMine ? SettingsStore.shared.accent.color : .primary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .appGlass(.rounded)
    }

    // MARK: 独立输入栏（位于聊天区下方）

    private var composer: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["😀", "❤️", "👍", "🎉", "666", "awsl"], id: \.self) { emoji in
                        Button {
                            draft += emoji
                        } label: {
                            Text(emoji).font(.title3)
                        }
                        .buttonStyle(.plain)
                        .appGlass(.capsule)
                    }
                }
            }
            .scrollClipDisabled()

            HStack(spacing: 8) {
                Button {
                    if following {
                        showUnfollowConfirm = true
                    } else {
                        showFollowConfirm = true
                    }
                } label: {
                    Text(following ? "已关注" : "关注")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                }
                .buttonStyle(.plain)
                .appGlass(.capsule)

                TextField("说点什么…", text: $draft)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)

                Button("发送") { sendMessage() }
                    .buttonStyle(.glass)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(6)
            .appGlass(.capsule)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func sendMessage() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        messages.append(
            ChatMessage(author: "我", text: text, isMine: true,
                        symbol: "person.crop.circle.fill")
        )
        draft = ""
    }

    // MARK: 更多菜单

    private var moreMenu: some View {
        Menu {
            Button {
                UIPasteboard.general.string = "https://live.bilibili.com/\(roomNumber)"
            } label: {
                Label("分享直播间", systemImage: "square.and.arrow.up")
            }
            Button {
                UIPasteboard.general.string = "https://live.bilibili.com/\(roomNumber)"
            } label: {
                Label("复制链接", systemImage: "link")
            }
            Button {
                showRoomNumber = true
            } label: {
                Label("房间号：\(roomNumber)", systemImage: "number")
            }
            Button {
                showSchedule = true
            } label: {
                Label("定时退出", systemImage: "timer")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
    }

    private var scheduleSheet: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("设置定时退出")
                    .font(.title3.bold())

                Stepper("\(scheduleMinutes) 分钟后退出", value: $scheduleMinutes,
                        in: 1...120, step: 5)
                    .padding(14)
                    .appGlass(.rounded)

                Button("确定") {
                    scheduleNote = "已设置 \(scheduleMinutes) 分钟后退出直播间"
                    showSchedule = false
                }
                .buttonStyle(.glass)

                if !scheduleNote.isEmpty {
                    Text(scheduleNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding()
            .background(WallpaperBackground())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { showSchedule = false }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
