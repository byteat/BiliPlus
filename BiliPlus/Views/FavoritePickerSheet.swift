import SwiftUI

/// 收藏夹选择面板：自持 folders / loading / failed 状态并在 `.task` 里加载，
/// 不依赖呈现瞬间外部 @State 的捕获；使用不透明背景，避免 iOS 26 sheet 玻璃把条目模糊遮挡。
struct FavoritePickerSheet: View {
    let mid: Int
    let onPick: (FavoriteFolder) -> Void
    let onCancel: () -> Void

    @State private var folders: [FavoriteFolder] = []
    @State private var isLoading = true
    @State private var failed = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("选择收藏夹")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Button("取消") { onCancel() }
                    .font(.body.weight(.medium))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 10)

            Divider()

            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(uiColor: .systemGroupedBackground))
        .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            VStack(spacing: 10) {
                ProgressView()
                Text("正在加载收藏夹…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if folders.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: failed ? "wifi.exclamationmark" : "folder")
                    .font(.system(size: 30))
                    .foregroundStyle(.secondary)
                Text(failed ? "收藏夹加载失败" : "还没有收藏夹")
                    .font(.subheadline.weight(.semibold))
                Text(failed ? "网络异常或接口风控，请重试" : "在 B 站创建收藏夹后会显示在这里")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("重试") { Task { await load() } }
                    .font(.subheadline.weight(.semibold))
                    .frame(minWidth: 88, minHeight: 44)
                    .background(SettingsStore.shared.accent.fillColor, in: Capsule())
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 20)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(folders.enumerated()), id: \.element.id) { index, folder in
                        Button {
                            onPick(folder)
                        } label: {
                            HStack(spacing: 12) {
                                CoverImage(url: folder.coverURL, cornerRadius: 8)
                                    .frame(width: 64, height: 42)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(folder.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("\(folder.mediaCount) 个视频")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .frame(minHeight: 62)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel("\(folder.title)，\(folder.mediaCount) 个视频")
                        if index < folders.count - 1 {
                            Divider().padding(.leading, 92)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    @MainActor
    private func load() async {
        isLoading = true
        failed = false
        let started = Date()
        // 双重保险：若传入 mid 无效，回退到当前账号资料里的 mid（不依赖呈现闭包的 @State 捕获）
        let effectiveMid = mid > 0 ? mid : AccountStore.shared.profile.mid
        let result = await BiliService.shared.favoriteFoldersOutcome(mid: effectiveMid)
        let elapsed = Date().timeIntervalSince(started)
        folders = result.folders
        failed = result.failed
        isLoading = false
        NSLog("%@", String(format: "[FavPicker] mid=%d (input=%d) count=%d failed=%@ elapsed=%.2fs", effectiveMid, mid, result.folders.count, result.failed ? "true" : "false", elapsed))
    }
}
