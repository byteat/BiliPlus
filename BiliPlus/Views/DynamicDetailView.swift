import SwiftUI
import UIKit

/// 动态详情：按类型渲染完整内容（转发/视频/图文/投票/直播/专栏）+ 真实动态评论（type=17）
struct DynamicDetailView: View {
    let item: DynamicItem
    @Environment(\.colorScheme) private var colorScheme

    @State private var liked = false
    @State private var likeBusy = false
    @State private var commentOID = 0
    @State private var commentType = 0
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
                            PillLabel(item.contentKind.label)
                        }

                        DynamicContentView(item: item)

                        if SettingsStore.shared.showDynInteraction {
                            Text("互动 · \(item.likes) 人点赞 · \(item.comments) 条评论 · \(item.shares) 次转发")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Divider().opacity(0.4)

                        // 点赞 / 转发 / 分享：三枚相邻的玻璃胶囊（各自玻璃底，不放进 GlassEffectContainer，
                        // 实测容器会洗淡自定义玻璃按钮内的图标与文字）
                        HStack(spacing: 8) {
                            statButton(
                                system: liked ? "hand.thumbsup.fill" : "hand.thumbsup",
                                title: compactNumber(item.likes + (liked ? 1 : 0)),
                                active: liked
                            ) {
                                toggleLike()
                            }
                            statButton(system: "arrow.2.squarepath", title: "转发", active: false) {
                                showRepost = true
                            }
                            if let url = URL(string: "https://t.bilibili.com/\(item.id)") {
                                ShareLink(item: url) {
                                    HStack(spacing: 5) {
                                        Image(systemName: "square.and.arrow.up")
                                            .font(.system(size: 15, weight: .medium))
                                        Text("分享")
                                            .font(.caption)
                                    }
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 44)
                                    .liquidGlassButton(.capsule, insetY: 4)
                                    .contentShape(Capsule())
                                }
                                .buttonStyle(PressableButtonStyle())
                            }
                        }
                    }
                    .padding(14)
                }

                if commentOID > 0 {
                    CommentsView(oid: commentOID, type: commentType)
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
        .task(id: item.id) {
            // 动态评论 oid/type 取 basic.comment_id_str / comment_type；feed 未带 basic 时调用详情接口补取
            if let oid = Int(item.commentID), oid > 0, item.commentType > 0 {
                commentOID = oid
                commentType = item.commentType
                NSLog("%@", "[Dynamic] comments from feed id=\(item.id) oid=\(oid) type=\(item.commentType)")
                return
            }
            if let target = await BiliService.shared.dynamicCommentTarget(id: item.id) {
                commentOID = target.oid
                commentType = target.type
            }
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
            .foregroundStyle(active ? (colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color) : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .liquidGlassButton(.capsule, selected: active, accent: SettingsStore.shared.accent.color, insetY: 4)
            .contentShape(Capsule())
        }
        .buttonStyle(PressableButtonStyle())
    }
}


enum DynamicDetailHelper {
    static func numericID(from raw: String) -> Int {
        if let value = Int(raw) { return value }
        let digits = raw.filter { $0.isNumber }
        return Int(digits) ?? 0
    }
}
