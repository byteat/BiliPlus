import SwiftUI
import UIKit

/// 发布动态：纯文字 + 评论权限 + 公开发布
struct PublishDynamicView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var replyOption = 0
    @State private var sending = false
    @State private var errorText = ""
    @State private var succeed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        AsyncAvatar(url: AccountStore.shared.profile.avatar, size: 44)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(AccountStore.shared.profile.name)
                                .font(.subheadline.weight(.semibold))
                            Text("公开发布")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(uiColor: .secondarySystemGroupedBackground))
                        if text.isEmpty {
                            Text("分享此刻的想法…")
                                .font(.body)
                                .foregroundStyle(.tertiary)
                                .padding(.top, 12)
                                .padding(.leading, 14)
                        }
                        TextEditor(text: $text)
                            .font(.body)
                            .scrollContentBackground(.hidden)
                            .padding(10)
                            .frame(minHeight: 160)
                    }
                    .onChange(of: text) { _, newValue in
                        if newValue.count > 1000 {
                            text = String(newValue.prefix(1000))
                        }
                    }

                    HStack {
                        Text("评论权限")
                            .font(.subheadline)
                        Spacer()
                        Menu {
                            Button("所有人可评论") { replyOption = 0 }
                            Button("仅我选择的人") { replyOption = 1 }
                            Button("关闭评论") { replyOption = 2 }
                        } label: {
                            HStack(spacing: 4) {
                                Text(replyOptionLabel)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(
                        Color(uiColor: .secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )

                    if !errorText.isEmpty {
                        Text(errorText)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    HStack {
                        Text("\(text.count)/1000")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Spacer()
                    }
                }
                .padding(18)
            }
            .background(WallpaperBackground())
            .navigationTitle("发布动态")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        publish()
                    } label: {
                        if sending {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("发布")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(SettingsStore.shared.accent.color)
                        }
                    }
                    .disabled(sending || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("发布成功", isPresented: $succeed) {
                Button("完成", role: .cancel) { dismiss() }
            }
        }
    }

    private var replyOptionLabel: String {
        switch replyOption {
        case 1: return "仅我选择的人"
        case 2: return "关闭评论"
        default: return "所有人可评论"
        }
    }

    private func publish() {
        let content = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty, !sending else { return }
        sending = true
        errorText = ""
        Task {
            let result = await BiliService.shared.publishDynamic(text: content)
            sending = false
            if result.ok {
                succeed = true
            } else {
                errorText = result.message
            }
        }
    }
}
