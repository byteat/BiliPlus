import SwiftUI
import UIKit
import AVFoundation

/// 直播间：真实 HLS 直播流 + 弹幕 + 聊天列表 + 独立输入栏 + 更多菜单
struct LiveRoomView: View {
    let room: LiveRoomItem
    @Environment(\.colorScheme) private var colorScheme

    @State private var player = AVPlayer()
    @State private var playerLayer: AVPlayerLayer = {
        let layer = AVPlayerLayer()
        layer.videoGravity = .resizeAspect
        layer.backgroundColor = UIColor.clear.cgColor
        return layer
    }()
    @State private var isLoadingStream = true
    @State private var danmakuConnection: LiveDanmakuService?
    @State private var roomDetail: LiveRoomDetail?
    @State private var wsStatus = "正在连接弹幕…"
    @State private var streamError = ""
    @State private var isPlaying = true
    @State private var messages: [LiveChatMessage] = []
    @State private var draft = ""
    @State private var following = false
    @State private var followBusy = false
    @State private var showFollowConfirm = false
    @State private var showUnfollowConfirm = false
    @State private var showRoomNumber = false
    @State private var showSchedule = false
    @State private var showShareSheet = false
    @State private var scheduleMinutes = 10
    @State private var scheduleNote = ""
    @State private var watchdog: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var roomNumber: Int { room.id }
    private var displayTitle: String {
        let value = roomDetail?.title ?? ""
        return value.isEmpty ? room.title : value
    }
    private var displayUname: String {
        let value = roomDetail?.uname ?? ""
        return value.isEmpty ? room.uname : value
    }
    private var displayFace: String { (roomDetail?.faceURL.isEmpty == false) ? roomDetail!.faceURL : room.faceURL }
    private var displayCover: String { (roomDetail?.coverURL.isEmpty == false) ? roomDetail!.coverURL : room.coverURL }
    private var displayArea: String { (roomDetail?.areaName.isEmpty == false) ? roomDetail!.areaName : room.areaName }
    private var displayWatched: String {
        if let detail = roomDetail {
            if !detail.watchedText.isEmpty { return detail.watchedText }
            if detail.online > 0 { return "人气 \(detail.online)" }
        }
        return room.watchedText
    }
    private var isLiveNow: Bool { roomDetail?.liveStatus != 0 }

    var body: some View {
        VStack(spacing: 0) {
            stage
            chatList
            composer
        }
        .background(WallpaperBackground())
        .navigationTitle(displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { moreMenu }
        }
        .task {
            if let detail = await BiliService.shared.liveRoomDetail(roomID: room.id) {
                roomDetail = detail
            }
            await loadStream()
            let anchorUID = roomDetail?.uid ?? room.uid
            if AccountStore.shared.isSignedIn, anchorUID > 0 {
                following = await BiliService.shared.relationStatus(mid: anchorUID) ?? false
            }
            let service = LiveDanmakuService.shared
            service.onMessage = { author, text in
                messages.append(
                    LiveChatMessage(
                        id: "ws-\(UUID().uuidString)",
                        author: author,
                        text: text,
                        timeText: "",
                        isMine: false
                    )
                )
            }
            service.onStatus = { status in
                wsStatus = status
            }
            danmakuConnection = service
            await service.connect(roomID: room.id)
        }
        .onAppear {
            // AVPlayerLayer 必须绑定到 AVPlayer 才能显示视频画面（之前只挂到 UIView 图层，画面一直是封面图）。
            playerLayer.player = player
        }
        .task {
            await refreshChat()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(4))
                if Task.isCancelled { return }
                await refreshChat()
            }
        }
        .onDisappear {
            watchdog?.cancel()
            watchdog = nil
            LiveDanmakuService.shared.disconnect()
            player.pause()
            playerLayer.player = nil
        }
        .alert("确认关注主播？", isPresented: $showFollowConfirm) {
            Button("关注") { updateFollow(true) }
            Button("取消", role: .cancel) {}
        }
        .alert("取消关注？", isPresented: $showUnfollowConfirm) {
            Button("取消关注", role: .destructive) { updateFollow(false) }
            Button("保留关注", role: .cancel) {}
        }
        .alert("房间号", isPresented: $showRoomNumber) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("\(roomNumber)")
        }
        .sheet(isPresented: $showSchedule) { scheduleSheet }
        .sheet(isPresented: $showShareSheet) {
            NativeShareSheet(items: ["\(displayTitle) — https://live.bilibili.com/\(roomNumber)"])
        }
    }

    @MainActor
    private func refreshChat() async {
        let history = await BiliService.shared.liveChatHistory(roomID: room.id)
        guard !history.isEmpty else { return }
        // 只合并历史消息，不用历史整表覆盖已通过 WebSocket 收到的实时弹幕/本地提示
        let keep = messages.filter { message in
            message.isMine || message.id.hasPrefix("ws-") || message.id.hasPrefix("local-") || message.id.hasPrefix("sys-")
        }
        messages = history + keep
    }

    // MARK: 直播画面

    private var stage: some View {
        ZStack {
            CoverImage(url: displayCover, cornerRadius: 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(Color.black.opacity(0.35))

            LivePlayerLayerHost(layer: playerLayer)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if isLoadingStream {
                VStack(spacing: 8) {
                    ProgressView().tint(.white)
                    Text("正在连接直播…").font(.caption2).foregroundStyle(.white)
                }
                .padding(12)
                // 视频上的浮层：真玻璃（regular 自适应明暗），不用纯黑不透明底
                .glassEffect(Glass.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else if !streamError.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.title2)
                        .foregroundStyle(.white)
                    Text(streamError)
                        .font(.caption2)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    Button("重试") {
                        Task { await loadStream() }
                    }
                    .buttonStyle(.glass)
                }
                .padding(12)
                .glassEffect(Glass.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, 30)
            }

            VStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            PillLabel(isLiveNow ? "直播中" : "未开播", symbol: "dot.radiowaves.left.and.right")
                            if !displayWatched.isEmpty {
                                PillLabel(displayWatched, symbol: "eye.fill")
                            }
                        }
                        HStack(spacing: 6) {
                            AsyncAvatar(url: displayFace, size: 22)
                            Text(displayUname)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.leading)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                            if !displayArea.isEmpty {
                                Text("· \(displayArea)")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.85))
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(nil)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        Button {
                            player.isMuted.toggle()
                        } label: {
                            Image(systemName: player.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                // 媒体上的控件用 clear 玻璃 + 内嵌黑色压暗，保证亮画面下白色图标可读
                                .liquidGlassButton(.circle, onMedia: true)
                                .hitArea44()
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel(player.isMuted ? "取消静音" : "静音")

                        Button {
                            PlayerStore.shared.showDanmaku.toggle()
                        } label: {
                            Image(systemName: PlayerStore.shared.showDanmaku
                                  ? "bubble.left.and.bubble.right.fill"
                                  : "bubble.left.and.bubble.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(PlayerStore.shared.showDanmaku ? Color.white : Color.white.opacity(0.7))
                                .frame(width: 36, height: 36)
                                .liquidGlassButton(.circle, onMedia: true)
                                .hitArea44()
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel(PlayerStore.shared.showDanmaku ? "关闭弹幕" : "开启弹幕")
                    }
                }
                .padding(10)
                Spacer()
            }
        }
        .frame(height: 220)
        .contentShape(Rectangle())
        .onTapGesture {
            if isPlaying {
                player.pause()
            } else if player.currentItem != nil {
                player.play()
            }
            isPlaying.toggle()
        }
        .clipped()
    }

    @MainActor
    private func loadStream() async {
        isLoadingStream = true
        streamError = ""
        defer { isLoadingStream = false }
        playerLayer.player = player
        guard let info = await BiliService.shared.livePlayInfo(roomID: room.id) else {
            streamError = isLiveNow ? "暂无可用的直播流（尝试 HLS/FLV 均未取到地址）" : "主播暂未开播"
            return
        }
        var liveHeaders = APIClient.playbackHeaders
        liveHeaders["Referer"] = "https://live.bilibili.com/\(room.id)"
        liveHeaders["Origin"] = "https://live.bilibili.com"
        let asset = AVURLAsset(
            url: info.url,
            options: ["AVURLAssetHTTPHeaderFieldsKey": liveHeaders]
        )
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = 2
        player.automaticallyWaitsToMinimizeStalling = true
        player.replaceCurrentItem(with: item)
        player.isMuted = false
        isPlaying = true
        NSLog("%@", "[Live] play room=\(room.id) host=\(info.url.host ?? "") scheme=\(info.url.scheme ?? "") path=\(info.url.path)")
        // 必须等 AVPlayerItem 就绪后再起播：replaceCurrentItem 后立即 playImmediately 时，
        // 真实播放项创建会触发 CurrentItemChanged，CoreMedia 会把 rate 重置为 0，表现为永远停在 0.0 秒。
        let ready = await waitUntilReady(item)
        guard !Task.isCancelled, player.currentItem === item else { return }
        guard ready else {
            let detail = item.error?.localizedDescription ?? "unknown"
            NSLog("%@", "[Live] item failed room=\(room.id) status=\(item.status.rawValue) error=\(detail)")
            streamError = "直播流加载失败"
            return
        }
        player.playImmediately(atRate: 1.0)
        NSLog("%@", "[Live] playing room=\(room.id) status=\(player.timeControlStatus.rawValue) rate=\(player.rate) time=\(player.currentTime().seconds)")
        startWatchdog()
    }

    /// 等待播放项进入 readyToPlay / failed，避免在播放项尚未就绪时起播。
    @MainActor
    private func waitUntilReady(_ item: AVPlayerItem) async -> Bool {
        for _ in 0..<100 {
            if item.status == .readyToPlay { return true }
            if item.status == .failed { return false }
            if Task.isCancelled { return false }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return item.status == .readyToPlay
    }

    /// HLS 直播看门狗：播放时间连续 2 个周期不前进（卡在第一帧/停流）时自动重新取流并恢复播放。
    private func startWatchdog() {
        watchdog?.cancel()
        watchdog = Task { @MainActor in
            var last = player.currentTime().seconds
            var stalled = 0
            var healthyTicks = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                if Task.isCancelled { return }
                guard isPlaying, player.currentItem != nil, isLoadingStream == false else { continue }
                let now = player.currentTime().seconds
                let valid = now.isFinite && now > 0
                if valid, now > last + 0.05 {
                    stalled = 0
                    last = now
                    healthyTicks += 1
                    if healthyTicks % 3 == 1 {
                        NSLog("%@", "[Live] progress room=\(room.id) time=\(now) rate=\(player.rate) status=\(player.timeControlStatus.rawValue)")
                    }
                } else {
                    stalled += 1
                    if stalled >= 2 {
                        NSLog("%@", "[Live] watchdog stalled room=\(room.id) time=\(now) status=\(player.timeControlStatus.rawValue) reloading")
                        await loadStream()
                        return
                    }
                }
            }
        }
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
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { proxy.scrollTo(id, anchor: .bottom) }
                }
            }
        }
    }

    private func chatRow(_ message: LiveChatMessage) -> some View {
        HStack(alignment: .top, spacing: 8) {
            ZStack {
                Circle()
                    .fill(SettingsStore.shared.accent.color.opacity(0.25))
                Image(systemName: message.isMine ? "person.fill" : "person")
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
        .background(
            GlassCardSurface(shape: RoundedRectangle(cornerRadius: 12, style: .continuous))
        )
        .appSurfaceBorder(cornerRadius: 12)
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
                            Text(emoji)
                                .font(.title3)
                                .frame(minWidth: 44, minHeight: 44)
                                .liquidGlassButton(.capsule, insetY: 4)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableButtonStyle())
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
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(following ? (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color) : Color.primary)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 44)
                        .liquidGlassButton(.capsule, selected: following, accent: SettingsStore.shared.accent.color, insetY: 4)
                        .animation(reduceMotion ? nil : MotionToken.lens, value: following)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .fixedSize(horizontal: true, vertical: false)

                TextField("说点什么…", text: $draft)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)

                Button("发送") { sendMessage() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(!draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color)
                    .padding(.horizontal, 10)
                    .frame(minWidth: 44, minHeight: 44)
                    .liquidGlassButton(.capsule, selected: !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, accent: SettingsStore.shared.accent.color, insetY: 4)
                    .animation(reduceMotion ? nil : MotionToken.lens, value: draft.isEmpty)
                    .contentShape(Rectangle())
                    .buttonStyle(PressableButtonStyle())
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
        guard AccountStore.shared.isSignedIn else {
            messages.append(LiveChatMessage(id: "sys-\(UUID().uuidString)", author: "系统", text: "请先登录后发送弹幕", timeText: "", isMine: false))
            return
        }
        guard isLiveNow else {
            messages.append(LiveChatMessage(id: "sys-\(UUID().uuidString)", author: "系统", text: "主播未开播，无法发送弹幕", timeText: "", isMine: false))
            return
        }
        draft = ""
        Task {
            let ok = await LiveDanmakuService.shared.send(text)
            if ok {
                messages.append(
                    LiveChatMessage(
                        id: "local-\(UUID().uuidString)",
                        author: "我",
                        text: text,
                        timeText: "",
                        isMine: true
                    )
                )
            } else {
                messages.append(LiveChatMessage(id: "sys-\(UUID().uuidString)", author: "系统", text: "弹幕发送失败，请检查登录状态", timeText: "", isMine: false))
            }
        }
    }

    private func updateFollow(_ target: Bool) {
        guard !followBusy else { return }
        guard AccountStore.shared.isSignedIn else {
            messages.append(LiveChatMessage(id: "sys-\(UUID().uuidString)", author: "系统", text: "请先登录后关注主播", timeText: "", isMine: false))
            return
        }
        let anchorUID = roomDetail?.uid ?? room.uid
        guard anchorUID > 0 else { return }
        followBusy = true
        Task {
            let result = await BiliService.shared.followUser(mid: anchorUID, follow: target)
            if result.ok { following = target }
            messages.append(LiveChatMessage(id: "sys-\(UUID().uuidString)", author: "系统", text: result.message, timeText: "", isMine: false))
            followBusy = false
        }
    }

    // MARK: 更多菜单

    private var moreMenu: some View {
        Menu {
            Button {
                showShareSheet = true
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
                    .background {
                        GlassCardSurface(shape: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .appSurfaceBorder(cornerRadius: 18)

                Button("确定") {
                    scheduleNote = "已设置 \(scheduleMinutes) 分钟后退出直播间"
                    showSchedule = false
                }
                .buttonStyle(.glassProminent)
                .tint(SettingsStore.shared.accent.fillColor)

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

// MARK: - AVPlayerLayer 封装

private struct LivePlayerLayerHost: UIViewRepresentable {
    let layer: AVPlayerLayer

    func makeUIView(context: Context) -> LiveHostView {
        let host = LiveHostView()
        host.attach(layer)
        return host
    }

    func updateUIView(_ uiView: LiveHostView, context: Context) {
        uiView.attach(layer)
    }
}

private final class LiveHostView: UIView {
    private var attached: AVPlayerLayer?

    func attach(_ layer: AVPlayerLayer) {
        guard attached !== layer else { return }
        attached?.removeFromSuperlayer()
        attached = layer
        layer.frame = bounds
        self.layer.addSublayer(layer)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        attached?.frame = bounds
    }
}
