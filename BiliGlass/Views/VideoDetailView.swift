import SwiftUI

/// 视频详情：播放器 + 弹幕 + 详情/评论分段 + 互动操作 + 分 P 列表
struct VideoDetailView: View {
    let video: Video

    private enum DetailTab: String, CaseIterable, Identifiable {
        case detail = "详情"
        case comments = "评论"
        var id: String { rawValue }
    }

    @State private var tab: DetailTab = .detail
    @State private var fetched: Video?
    @State private var selectedPageID: Int?
    @State private var quality = "1080P"
    @State private var liked = false
    @State private var disliked = false
    @State private var coined = false
    @State private var favorited = false
    @State private var descriptionExpanded = false
    @State private var toast: String?

    private var displayed: Video { fetched ?? video }

    private var tags: [String] {
        ["液态玻璃", "独立实现", displayed.uploader.name]
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                playerSection
                SegmentedPills(items: DetailTab.allCases, label: { $0.rawValue }, selection: $tab)
                if tab == .detail {
                    detailSection
                } else {
                    CommentsView(aid: displayed.aid)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 40)
        }
        .background(WallpaperBackground())
        .navigationTitle("视频详情")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .appGlass(.capsule)
                    .padding(.bottom, 26)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .task {
            PlayerStore.shared.play(video)
            if PlayerStore.shared.position > 1 {
                toast = "已从上次的 \(timeText(Int(PlayerStore.shared.position))) 继续播放"
            }
            if let fresh = await BiliService.shared.video(bvid: video.bvid) {
                fetched = fresh
            }
        }
    }

    // MARK: 播放器与玻璃控制胶囊

    private var playerSection: some View {
        ZStack(alignment: .topTrailing) {
            PlayerView()
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            DanmakuOverlay()
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 8) {
                    Menu {
                        ForEach(["1080P 高清", "720P", "480P", "360P"], id: \.self) { option in
                            Button(option) {
                                quality = option
                                toast = "已切换至 \(option)"
                            }
                        }
                    } label: {
                        Text(quality).font(.caption2.weight(.semibold))
                            .padding(.horizontal, 10).padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .appGlass(.capsule)

                    Button {
                        PlayerStore.shared.showDanmaku.toggle()
                        toast = PlayerStore.shared.showDanmaku ? "弹幕已开启" : "弹幕已关闭"
                    } label: {
                        Image(systemName: PlayerStore.shared.showDanmaku
                              ? "bubble.left.and.bubble.right.fill"
                              : "bubble.left.and.bubble.right")
                        .font(.subheadline)
                        .padding(.horizontal, 9).padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .appGlass(.capsule)

                    Menu {
                        Button("画中画") { PlayerStore.shared.pipRequested = true }
                        Button("稍后再看") { toast = "已添加到稍后再看" }
                        Button("不感兴趣") { toast = "已减少此类推荐" }
                        Button("举报", role: .destructive) { toast = "已收到举报，感谢反馈" }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.subheadline)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .appGlass(.capsule)
                }
                .padding(10)
            }
        }
    }

    // MARK: 详情

    private var detailSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(displayed.title)
                    .font(.title3.bold())
                    .foregroundStyle(.primary)

                HStack(spacing: 14) {
                    Label(displayed.viewLabel, systemImage: "play.fill")
                    Label(displayed.danmakuLabel, systemImage: "bubble.left.and.bubble.right")
                    Label(displayed.relativeDate.isEmpty ? "刚刚" : displayed.relativeDate, systemImage: "clock")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            NavigationLink(value: Route.user(displayed.uploader)) {
                HStack(spacing: 10) {
                    AsyncAvatar(url: displayed.uploader.face, size: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(displayed.uploader.name)
                            .font(.subheadline.weight(.semibold))
                        Text("UP 主 · 点击进入空间")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .appGlass(.rounded)

            actionButtons
            descriptionCard

            if displayed.pages.count > 1 {
                pagesSection
            }
        }
    }

    private var actionButtons: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 8) {
                actionButton("点赞", systemImage: liked ? "hand.thumbsup.fill" : "hand.thumbsup",
                             active: liked) {
                    liked.toggle()
                    if liked { disliked = false }
                    toast = liked ? "已点赞" : "已取消点赞"
                }
                actionButton("点踩", systemImage: disliked ? "hand.thumbsdown.fill" : "hand.thumbsdown",
                             active: disliked) {
                    disliked.toggle()
                    if disliked { liked = false }
                    toast = disliked ? "已点踩" : "已取消点踩"
                }
                actionButton("投币", systemImage: coined ? "coin.fill" : "coin", active: coined) {
                    coined.toggle()
                    toast = coined ? "投币成功" : "已取消投币"
                }
                actionButton("收藏", systemImage: favorited ? "star.fill" : "star", active: favorited) {
                    favorited.toggle()
                    toast = favorited ? "已加入收藏" : "已取消收藏"
                }
                actionButton("分享", systemImage: "square.and.arrow.up", active: false) {
                    toast = "视频链接已复制：bilibili.com/video/\(displayed.bvid)"
                }
            }
        }
    }

    private func actionButton(_ title: String, systemImage: String, active: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 20))
                Text(title)
                    .font(.caption2)
            }
            .foregroundStyle(active ? SettingsStore.shared.accent.color : .primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .appGlass(.capsule)
    }

    private var descriptionCard: some View {
        GlassCard(cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text(displayed.description)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(descriptionExpanded ? nil : 3)

                if displayed.description.count > 60 {
                    Button {
                        withAnimation { descriptionExpanded.toggle() }
                    } label: {
                        Text(descriptionExpanded ? "收起" : "展开更多")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(SettingsStore.shared.accent.color)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    ForEach(tags, id: \.self) { tag in
                        PillLabel(tag, symbol: "number")
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var pagesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "分 P 列表（\(displayed.pages.count)）")
            ForEach(displayed.pages) { page in
                Button {
                    selectedPageID = page.cid
                    PlayerStore.shared.play(displayed, pageID: page.cid)
                    toast = "正在播放 \(page.part)"
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isCurrentPage(page)
                              ? "play.circle.fill" : "play.circle")
                        Text("P\(page.page) \(page.part)")
                            .font(.subheadline)
                            .lineLimit(1)
                        Spacer()
                        Text(timeText(page.duration))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .appGlass(.rounded)
            }
        }
    }

    private func isCurrentPage(_ page: VideoPage) -> Bool {
        if let selectedPageID { return selectedPageID == page.cid }
        return page.cid == displayed.pages.first?.cid
    }
}
