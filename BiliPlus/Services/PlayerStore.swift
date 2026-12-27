import SwiftUI
import AVFoundation
import MediaPlayer

/// 全局播放器状态：视频详情页与悬浮 Mini 播放器共享同一份状态与同一个 AVPlayer，
/// 离开详情页进入 Mini 播放器时音频不中断。
@MainActor
@Observable
final class PlayerStore {
    static let shared = PlayerStore()

    /// 全局唯一的播放器实例，由 PlayerStore 持有，页面销毁后仍可继续播放（Mini 播放器）。
    let player = AVPlayer()

    var current: Video?
    var isPlaying = false
    var isMini = false
    var speed: Double = 1.0
    var volume: Double = 0.8
    var position: Double = 0
    var duration: Double = 0
    var showDanmaku = true
    /// 弹幕数据：详情页加载，全屏播放器直接复用（退出/进入全屏不中断弹幕）；逐帧时钟由 DanmakuCanvas 的 CADisplayLink 读取 AVPlayer
    var danmakuItems: [DanmakuItem] = []
    /// 字幕轨道、当前字幕行与用户选中的轨道（nil = 自动，优先中文）：详情页与全屏共用
    var subtitleTracks: [SubtitleTrack] = []
    var subtitleLines: [SubtitleLine] = []
    var subtitleTrackID: String?
    var selectedPageID: Int?
    var pipRequested = false
    /// 已成功装载到全局 AVPlayer 的流标识（video.id-cid-quality）：从 Mini 返回同一流时跳过重载
    var loadedStreamKey: String?

    // MARK: - 视频详情页玻璃浮层菜单与 PlayerView 内部状态的桥接（参考 ref_6236）
    var moreMenuPresented = false
    var fullscreenPresented = false
    /// 发弹幕请求计数：底部悬浮栏点击后 +1，PlayerView 监听并弹出弹幕输入面板
    var composerRequestToken = 0
    /// 听视频：隐藏画面只保留音频
    var audioOnly = false {
        didSet {
            // 统一在内存态切换竖屏锁与自动 PiP 抑制，覆盖所有退出路径；冷启动默认 false 自动恢复
            OrientationManager.shared.setPortraitLock(audioOnly)
            // 听视频屏蔽重力全屏状态机（PiliPlus iOS !visible 守卫）
            PlayerOrientationCoordinator.shared.setSuppressed(audioOnly)
            PlayerPictureInPictureRef.shared.setAutoPiPSuppressed(audioOnly)
            PlaybackIdleTimer.shared.sync(isPlaying: isPlaying, audioOnly: audioOnly)
            if audioOnly {
                // 听视频时底层全屏播放器与画中画请求全部关闭，避免重力横屏弹出视频层
                fullscreenPresented = false
                pipRequested = false
                moreMenuPresented = false
            }
        }
    }
    /// 从听视频页点击评论数后，通知视频详情页切到评论分段
    var pendingOpenComments = false
    /// 定时退出：当前视频播放结束后退出听视频页并停止播放
    var sleepAfterCurrent = false
    /// 当前已装载视频流的真实宽高比（由 AVPlayerItem.presentationSize 回填），供播放器自适应宽度
    var streamAspectRatio: CGFloat?
    /// 当前播放器可用清晰度与选中项（由 PlayerView 同步，供更多菜单展示）
    var playerQualityOptions: [PlayQuality] = []
    var playerQualityQN = 0
    var playerAudioQuality = "highest"
    var playerSelectQuality: ((Int) -> Void)?
    var playerSelectAudioQuality: ((String) -> Void)?
    /// 当前视频的高能看点（由 PlayerView 加载后同步，供更多面板展示入口）
    var playerViewPoints: [ViewPoint] = []
    /// 空降助手片段（由 PlayerView 加载后同步，供全屏进度条着色）
    var sponsorSegments: [SponsorSegment] = []
    /// 更多面板点击「高能看点」后 +1，PlayerView 监听并弹出看点列表
    var viewPointListRequestToken = 0
    /// 定时退出 App：到点暂停播放并发出通知（iOS 不允许 App 自行退出进程）
    var sleepDeadline: Date?
    private var sleepTask: Task<Void, Never>?
    /// 服务端进度心跳节流
    private var lastHistoryReport = Date.distantPast
    /// 锁屏信息更新节流（1 秒）与 AVPlayer 周期观察者
    private var lastNowPlayingUpdate = Date.distantPast
    private var nowPlayingTimeObserver: Any?

    init() {
        setupRemoteCommands()
        setupNowPlayingTimeObserver()
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleAudioInterruption(_:)),
            name: AVAudioSession.interruptionNotification, object: nil
        )
        // 退后台/锁屏时立即落盘：周期观察者此时会被挂起，不能等到回前台或离开详情页才保存
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleAppBackground(_:)),
            name: UIApplication.willResignActiveNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleAppBackground(_:)),
            name: UIApplication.didEnterBackgroundNotification, object: nil
        )
    }

    @objc private func handleAppBackground(_ note: Notification) {
        saveProgress(forceReport: true)
    }

    /// 锁屏/其他音频中断结束后恢复后台音频会话与播放速率，保证熄屏不打断播放
    @objc private func handleAudioInterruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        Task { @MainActor in
            if type == .ended {
                activateAudioSession()
                if isPlaying { syncRate() }
            }
        }
    }

    func scheduleSleep(minutes: Int?) {
        sleepTask?.cancel()
        sleepTask = nil
        sleepDeadline = nil
        guard let minutes, minutes > 0 else {
            sleepAfterCurrent = false
            return
        }
        sleepAfterCurrent = false
        sleepDeadline = Date().addingTimeInterval(Double(minutes) * 60)
        sleepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Double(minutes) * 60))
            guard !Task.isCancelled else { return }
            guard let self else { return }
            self.sleepDeadline = nil
            self.sleepTask = nil
            if self.isPlaying {
                self.isPlaying = false
                self.syncRate()
            }
            NotificationCenter.default.post(name: .biliPlusSleepTimerFired, object: nil)
        }
    }

    /// 定时退出：当前播放项结束后由听视频页监听通知，关闭页面并停止播放。
    func scheduleSleepAfterCurrent() {
        sleepTask?.cancel()
        sleepTask = nil
        sleepDeadline = nil
        sleepAfterCurrent = true
    }

    /// 把当前 isPlaying / speed 同步到 AVPlayer（Mini 播放器里切换播放/暂停、长按倍速都依赖它）。
    func syncRate() {
        player.rate = isPlaying ? Float(speed) : 0
        PlaybackIdleTimer.shared.sync(isPlaying: isPlaying, audioOnly: audioOnly)
        if isPlaying {
            activateAudioSession()
        }
        updateNowPlayingInfo()
    }

    func play(_ video: Video, pageID: Int? = nil) {
        // 从 Mini 播放器回到同一个视频：保留当前进度与播放状态，不从头开始
        if current?.id == video.id, pageID == nil {
            isMini = false
            syncRate()
            return
        }
        saveProgress()
        if current?.id != video.id {
            loadedStreamKey = nil
            streamAspectRatio = nil
            danmakuItems = []
            subtitleTracks = []
            subtitleLines = []
            subtitleTrackID = nil
        } else if let pageID, pageID != selectedPageID {
            loadedStreamKey = nil
            danmakuItems = []
            subtitleLines = []
        }
        if current?.id == video.id, let pageID { selectedPageID = pageID }
        current = video
        selectedPageID = pageID ?? video.pages.first?.cid ?? video.cid
        duration = Double(video.duration)
        // 按当前分 P 取续播进度（多 P 各自独立；本地进度优先，其次服务端历史）
        let saved = resumableSeconds(for: video, cid: selectedPageID)
        position = min(max(saved, 0), duration)
        speed = SettingsStore.shared.defaultSpeed
        isPlaying = SettingsStore.shared.autoPlayOnEnter
        isMini = false
        syncRate()
        activateAudioSession()
        refreshTrackCommandAvailability()
    }

    /// 续播进度：按分 P 读取本地进度；本地没有时回退服务端历史（网页/其他设备看过的进度）。
    func resumableSeconds(for video: Video, cid: Int?) -> Double {
        let downloaded = DownloadManager.shared.isDownloaded(video)
        if SettingsStore.shared.autoSaveDownloadedProgress, downloaded,
           let saved = PlaybackProgressStore.progress(for: video, cid: cid)?.seconds {
            return saved
        }
        if SettingsStore.shared.rememberPosition,
           let saved = PlaybackProgressStore.progress(for: video, cid: cid)?.seconds {
            return saved
        }
        if SettingsStore.shared.rememberPosition,
           let entry = AccountStore.shared.history.first(where: { $0.id == video.id }),
           entry.progress > 0.005, entry.progress < 0.985 {
            // 服务端历史按分 P 记录：条目 cid 与当前分 P 一致才续播，避免把其他分 P 的进度套到当前分 P
            if entry.cid > 0, let cid, cid > 0, entry.cid != cid { return 0 }
            return entry.progress * max(entry.duration, 1)
        }
        return 0
    }

    /// 播放中定期落盘；画中画恢复与离开页面时也会调用。`forceReport` 用于退出/暂停/后台时立即同步服务端。
    /// 保存与上报都以调用瞬间的 (video, cid, position) 快照为准：切集/切视频后异步上报不会串到新视频上。
    func saveProgress(forceReport: Bool = false) {
        guard let current else { return }
        let video = current
        let cid = selectedPageID
        let seconds = position
        let downloaded = DownloadManager.shared.isDownloaded(video)
        let shouldSave = (SettingsStore.shared.autoSaveDownloadedProgress && downloaded)
            || SettingsStore.shared.rememberPosition
        if shouldSave {
            PlaybackProgressStore.save(seconds: seconds, duration: duration, for: video, cid: cid)
        }
        Task { await reportProgressToServer(video: video, cid: cid, progress: seconds, force: forceReport) }
    }

    /// 服务端进度心跳（`/x/v2/history/report`）：15s 节流；force=true 跳过节流（退出/暂停/后台/切集）。
    func reportProgressToServer(video: Video, cid: Int?, progress: Double, force: Bool) async {
        guard isSignedInForHistoryReport, let cid, cid > 0 else { return }
        let now = Date()
        if !force, now.timeIntervalSince(lastHistoryReport) < 15 { return }
        lastHistoryReport = now
        await BiliService.shared.reportHistoryProgress(video: video, cid: cid, progress: progress)
    }

    /// 未登录 / 隐身模式不上报：与服务端历史的读写口径一致
    private var isSignedInForHistoryReport: Bool {
        CredentialStore.current != nil && SettingsStore.shared.incognito == false
    }

    func toggle() {
        guard current != nil else { return }
        isPlaying.toggle()
        saveProgress(forceReport: true)
        syncRate()
    }

    func seek(to seconds: Double) {
        guard current != nil else { return }
        position = min(max(seconds, 0), duration)
        updateNowPlayingInfo()
    }

    /// 锁屏控制中心拖动进度：同步 AVPlayer 的真实播放位置
    func seekPlayback(to seconds: Double) {
        guard current != nil else { return }
        let target = min(max(seconds, 0), duration > 0 ? duration : seconds)
        position = target
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        updateNowPlayingInfo(force: true)
    }

    func setSpeed(_ value: Double) {
        speed = value
        syncRate()
    }

    func mini() {
        guard current != nil else { return }
        isMini = true
    }

    func expand() { isMini = false }

    func close() {
        saveProgress(forceReport: true)
        player.pause()
        player.replaceCurrentItem(with: nil)
        current = nil
        isPlaying = false
        isMini = false
        position = 0
        duration = 0
        loadedStreamKey = nil
        danmakuItems = []
        subtitleTracks = []
        subtitleLines = []
        subtitleTrackID = nil
        audioOnly = false
        pendingOpenComments = false
        sleepAfterCurrent = false
        streamAspectRatio = nil
        moreMenuPresented = false
        fullscreenPresented = false
        syncRate()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        removeRemoteCommands()
    }

    /// 播放自然结束且无连播/下一 P 时收尾：清掉播放状态并同步 idleTimer（允许屏幕自动熄灭），
    /// 不 replaceCurrentItem / 不 pause 之外的销毁，保留最后一帧供回看。
    func finishPlayback() {
        NSLog("%@", "[PlaybackEnd] finish isPlaying=\(isPlaying) rate=\(player.rate) position=\(String(format: "%.2f", position))")
        saveProgress()
        isPlaying = false
        syncRate()
    }

    var currentPage: VideoPage? {
        guard let current else { return nil }
        return current.pages.first { $0.cid == selectedPageID }
    }

    private var speedBeforeLongPress: Double?

    /// 长按加速（默认 2.5x）/ 松手恢复长按前的速度
    func applyLongPressSpeed(_ state: Bool) {
        if state {
            if speedBeforeLongPress == nil { speedBeforeLongPress = speed }
            speed = max(SettingsStore.shared.longPressSpeed, 2.5)
        } else {
            if let previous = speedBeforeLongPress { speed = previous }
            speedBeforeLongPress = nil
        }
        syncRate()
    }
}


extension Notification.Name {
    static let biliPlusSleepTimerFired = Notification.Name("biliPlusSleepTimerFired")
    static let biliPlusOpenComments = Notification.Name("biliPlusOpenComments")
}

// MARK: - 锁屏 / 后台播放（看视频与听视频共用同一 AVPlayer）

extension PlayerStore {
    /// 激活后台音频会话：静音键下仍有声、锁屏/后台不被挂起；听视频页的自动 PiP 抑制独立于本会话
    func activateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playback,
                mode: .moviePlayback,
                options: [.allowBluetooth, .allowAirPlay, .defaultToSpeaker]
            )
            try session.setActive(true)
        } catch {
            NSLog("%@", "[AudioSession] activate failed: \(error.localizedDescription)")
        }
    }

    private func setupNowPlayingTimeObserver() {
        nowPlayingTimeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 1, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor in
                guard let self, self.current != nil else { return }
                self.position = time.seconds.isFinite ? time.seconds : 0
                self.updateNowPlayingInfo()
            }
        }
    }

    /// 更新锁屏控制中心信息；force=true 时跳过 1 秒节流
    func updateNowPlayingInfo(force: Bool = false) {
        let center = MPNowPlayingInfoCenter.default()
        guard let video = current else {
            center.nowPlayingInfo = nil
            return
        }
        let now = Date()
        if !force, now.timeIntervalSince(lastNowPlayingUpdate) < 0.9 { return }
        lastNowPlayingUpdate = now

        let itemDuration = player.currentItem?.duration.seconds ?? 0
        let total = duration > 0 ? duration : (itemDuration.isFinite && itemDuration > 0 ? itemDuration : 0)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: video.title,
            MPMediaItemPropertyArtist: video.uploader.name,
            MPMediaItemPropertyAlbumTitle: "BiliPlus",
            MPMediaItemPropertyPlaybackDuration: total,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? speed : 0,
        ]
        if let image = RemoteImageLoader.shared.cachedImage(for: video.coverURL) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        } else if !video.coverURL.isEmpty {
            let url = video.coverURL
            Task.detached(priority: .utility) {
                let image = await RemoteImageLoader.shared.image(for: url)
                await MainActor.run {
                    guard self.current?.coverURL == url, let image else { return }
                    var updated = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                    updated[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                    MPNowPlayingInfoCenter.default().nowPlayingInfo = updated
                }
            }
        }
        center.nowPlayingInfo = info
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.setPlaying(true) }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.setPlaying(false) }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.toggle() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self else { return .commandFailed }
            let target = (event as? MPChangePlaybackPositionCommandEvent)?.positionTime ?? 0
            Task { @MainActor in self.seekPlayback(to: target) }
            return .success
        }
        center.seekForwardCommand.addTarget { [weak self] event in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.seekPlayback(to: self.position + 10) }
            return .success
        }
        center.seekBackwardCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.seekPlayback(to: self.position - 10) }
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [10]
        center.skipForwardCommand.addTarget { [weak self] event in
            guard let self else { return .commandFailed }
            let delta = (event as? MPSkipIntervalCommandEvent)?.interval ?? 10
            Task { @MainActor in self.seekPlayback(to: self.position + delta) }
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [10]
        center.skipBackwardCommand.addTarget { [weak self] event in
            guard let self else { return .commandFailed }
            let delta = (event as? MPSkipIntervalCommandEvent)?.interval ?? 10
            Task { @MainActor in self.seekPlayback(to: self.position - delta) }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.switchPage(offset: -1) }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.switchPage(offset: 1) }
            return .success
        }
        refreshTrackCommandAvailability()
    }

    private func removeRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        [
            center.playCommand, center.pauseCommand, center.togglePlayPauseCommand,
            center.changePlaybackPositionCommand, center.seekForwardCommand,
            center.seekBackwardCommand, center.skipForwardCommand, center.skipBackwardCommand,
            center.previousTrackCommand, center.nextTrackCommand,
        ].forEach { $0.removeTarget(nil) }
    }

    private func refreshTrackCommandAvailability() {
        let hasPages = (current?.pages.count ?? 0) > 1
        let center = MPRemoteCommandCenter.shared()
        center.previousTrackCommand.isEnabled = hasPages
        center.nextTrackCommand.isEnabled = hasPages
    }

    private func setPlaying(_ playing: Bool) {
        guard current != nil else { return }
        if isPlaying != playing {
            isPlaying = playing
            syncRate()
        }
    }

    private func switchPage(offset: Int) {
        guard let video = current, video.pages.count > 1,
              let currentIndex = video.pages.firstIndex(where: { $0.cid == selectedPageID })
        else { return }
        let targetIndex = currentIndex + offset
        guard video.pages.indices.contains(targetIndex) else { return }
        play(video, pageID: video.pages[targetIndex].cid)
        refreshTrackCommandAvailability()
    }
}


/// 稍后再看的跨页面状态：详情页更多面板、播放器菜单、视频卡片与列表共用同一份在库状态。
/// 按账号 mid 分桶存储；state() 只读（不修改任何 observable 状态），所有写入只发生在显式动作方法内。
/// 未确认（未登录 / 未查询 / 查询失败 / 超出分页上限）时 state 返回 nil，不拿默认值冒充真实状态。
@MainActor
@Observable
final class WatchLaterStore {
    static let shared = WatchLaterStore()

    /// 账号 mid →（bvid，缺失时用 aid）→ 是否在稍后再看
    private var membership: [Int: [String: Bool]] = [:]

    private func key(aid: Int, bvid: String) -> String {
        !bvid.isEmpty ? bvid : "aid:\(aid)"
    }

    /// 当前账号 mid；只读，不修改 membership
    private var activeMID: Int {
        let mid = AccountStore.shared.profile.mid
        return mid > 0 ? mid : (CredentialStore.current?.mid ?? 0)
    }

    /// nil 表示尚未确认；纯读取，可在视图 body 中安全调用
    func state(aid: Int, bvid: String) -> Bool? {
        let mid = activeMID
        guard mid > 0 else { return nil }
        return membership[mid]?[key(aid: aid, bvid: bvid)]
    }

    /// 列表页删除/添加成功后同步已知状态
    func setKnown(aid: Int, bvid: String, _ value: Bool) {
        let mid = activeMID
        guard mid > 0 else { return }
        membership[mid, default: [:]][key(aid: aid, bvid: bvid)] = value
    }

    /// 打开视频时向服务端确认是否真的在稍后再看（分页查 /x/v2/history/toview/web）
    func refresh(aid: Int, bvid: String) async {
        guard AccountStore.shared.isSignedIn else { return }
        let mid = activeMID
        guard mid > 0 else { return }
        guard let inList = await BiliService.shared.watchLaterContains(aid: aid, bvid: bvid) else { return }
        membership[mid, default: [:]][key(aid: aid, bvid: bvid)] = inList
        NSLog("%@", "[WatchLater] sync mid=\(mid) bvid=\(bvid) aid=\(aid) inList=\(inList)")
    }

    /// 加入稍后再看：状态未知时先向服务端确认，确认不了就明确失败，不盲目调用加入接口造成重复加入。
    @discardableResult
    func add(aid: Int, bvid: String) async -> ActionResult {
        guard AccountStore.shared.isSignedIn else { return .failure("请先登录后加入稍后再看") }
        if state(aid: aid, bvid: bvid) == nil {
            await refresh(aid: aid, bvid: bvid)
        }
        guard let known = state(aid: aid, bvid: bvid) else {
            return .failure("暂时无法确认稍后再看状态，请稍后重试")
        }
        if known { return .success("已在稍后再看") }
        let mid = activeMID
        let result = await BiliService.shared.addToWatchLater(aid: aid, bvid: bvid)
        if result.ok, mid > 0 { membership[mid, default: [:]][key(aid: aid, bvid: bvid)] = true }
        return result
    }

    @discardableResult
    func remove(aid: Int, bvid: String) async -> ActionResult {
        guard AccountStore.shared.isSignedIn else { return .failure("请先登录后操作稍后再看") }
        let mid = activeMID
        let result = await BiliService.shared.removeFromWatchLater(aid: aid)
        if result.ok, mid > 0 { membership[mid, default: [:]][key(aid: aid, bvid: bvid)] = false }
        return result
    }

    /// 菜单按钮：按服务端确认过的状态切换加入/移出；未知时先查一次，仍无法确认则不操作
    @discardableResult
    func toggle(aid: Int, bvid: String) async -> ActionResult {
        guard AccountStore.shared.isSignedIn else { return .failure("请先登录后加入稍后再看") }
        if state(aid: aid, bvid: bvid) == nil {
            await refresh(aid: aid, bvid: bvid)
        }
        guard let known = state(aid: aid, bvid: bvid) else {
            return .failure("暂时无法确认稍后再看状态，请稍后重试")
        }
        if known {
            return await remove(aid: aid, bvid: bvid)
        }
        return await add(aid: aid, bvid: bvid)
    }
}
