import SwiftUI
import UIKit

/// 动态详情：完整内容 + 视频/图片 + 动态评论（type=17）
struct DynamicDetailView: View {
    let item: DynamicItem

    @State private var liked = false
    @State private var likeBusy = false
    @State private var dynamicID = 0
    @State private var notice = ""
    @State private var showNotice = false
    @State private var showRepost = false
    @State private var repostText = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GlassCard(cornerRadius: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            AsyncAvatar(url: item.avatar, size: 44)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.author)
                                    .font(.subheadline.weight(.semibold))
                                Text(item.timeText)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            PillLabel("动态")
                        }

                        if !item.text.isEmpty {
                            Text(item.text)
                                .font(.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if !item.imageURLs.isEmpty {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 6)], spacing: 6) {
                                ForEach(Array(item.imageURLs.enumerated()), id: \.offset) { _, url in
                                    CoverImage(url: url, cornerRadius: 8)
                                        .aspectRatio(1, contentMode: .fill)
                                        .clipped()
                                }
                            }
                        }

                        if let video = item.video {
                            NavigationLink(value: Route.video(video)) {
                                HStack(spacing: 10) {
                                    CoverImage(url: video.coverURL, cornerRadius: 8)
                                        .frame(width: 112, height: 68)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(video.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                        Text(video.uploader.name)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(8)
                                .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(PressableButtonStyle())
                        }

                        Divider().opacity(0.4)

                        HStack(spacing: 0) {
                            statButton(
                                system: liked ? "hand.thumbsup.fill" : "hand.thumbsup",
                                title: compactNumber(item.likes + (liked ? 1 : 0)),
                                active: liked
                            ) {
                                toggleLike()
                            }
                            statButton(system: "bubble.left", title: compactNumber(item.comments), active: false) {}
                            statButton(system: "square.and.arrow.up", title: compactNumber(item.shares), active: false) {
                                showRepost = true
                            }
                        }
                    }
                    .padding(14)
                }

                if dynamicID > 0 {
                    CommentsView(oid: dynamicID, type: 17)
                } else {
                    SettingsFooterText(text: "该动态不支持评论")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .padding(.bottom, 30)
        }
        .background(WallpaperBackground())
        .navigationTitle("动态详情")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            dynamicID = DynamicDetailHelper.numericID(from: item.id)
        }
        .alert("提示", isPresented: $showNotice) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice)
        }
        .alert("转发动态", isPresented: $showRepost) {
            TextField("说点什么（可选）", text: $repostText)
            Button("取消", role: .cancel) { repostText = "" }
            Button("转发") {
                let text = repostText
                repostText = ""
                Task {
                    let result = await BiliService.shared.repostDynamic(dynamicID: item.id, text: text)
                    notice = result.message
                    showNotice = true
                }
            }
        }
    }

    private func toggleLike() {
        guard !likeBusy else { return }
        guard AccountStore.shared.isSignedIn else {
            notice = "请先登录后点赞"
            showNotice = true
            return
        }
        likeBusy = true
        let target = !liked
        Task {
            let result = await BiliService.shared.thumbDynamic(dynamicID: item.id, like: target)
            if result.ok {
                liked = target
                notice = result.message
                showNotice = true
            } else {
                notice = result.message
                showNotice = true
            }
            likeBusy = false
        }
    }

    private func statButton(
        system: String,
        title: String,
        active: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: system).font(.system(size: 15, weight: .medium))
                Text(title).font(.caption)
            }
            .foregroundStyle(active ? SettingsStore.shared.accent.color : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}


enum DynamicDetailHelper {
    static func numericID(from raw: String) -> Int {
        if let value = Int(raw) { return value }
        let digits = raw.filter { $0.isNumber }
        return Int(digits) ?? 0
    }
}
