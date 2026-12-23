import SwiftUI
import UIKit
import PhotosUI

/// 发布动态：文字 + 1–9 张图片（真实上传 `/x/dynamic/feed/draw/upload_bfs` 后发布）+ 评论权限
struct PublishDynamicView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var replyOption = 0
    @State private var sending = false
    @State private var errorText = ""
    @State private var succeed = false
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var images: [UIImage] = []
    @State private var progressText = ""
    @State private var isLoadingImages = false

    private var canPublish: Bool {
        let hasText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return !sending && !isLoadingImages && (hasText || !images.isEmpty)
    }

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
                            .frame(minHeight: 140)
                    }
                    // 正文输入区：液态玻璃卡片底，文字在玻璃之上保持清晰
                    .background {
                        GlassCardSurface(shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .appSurfaceBorder(cornerRadius: 14)
                    .onChange(of: text) { _, newValue in
                        if newValue.count > 1000 {
                            text = String(newValue.prefix(1000))
                        }
                    }

                    imageSection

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
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(nil)
                                    .fixedSize(horizontal: false, vertical: true)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .liquidGlassButton(.capsule, insetY: 4)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background {
                        GlassCardSurface(shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .appSurfaceBorder(cornerRadius: 14)

                    if !progressText.isEmpty {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text(progressText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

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
                    .disabled(!canPublish)
                }
            }
            .alert("发布成功", isPresented: $succeed) {
                Button("完成", role: .cancel) { dismiss() }
            }
            .onChange(of: pickerItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                Task { await loadPickedImages(newItems) }
            }
        }
        .edgeSwipeBack()
    }

    private var imageSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(images.enumerated()), id: \.offset) { index, image in
                        ZStack(alignment: .topTrailing) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 84, height: 84)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            Button {
                                images.remove(at: index)
                            } label: {
                                // 图片上的移除按钮：媒体 clear 玻璃圆形 + 白叉，命中区 44pt
                                Image(systemName: "xmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                                    .liquidGlassButton(.circle, onMedia: true)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableButtonStyle())
                            .accessibilityLabel("移除图片")
                        }
                    }
                    if images.count < 9 {
                        PhotosPicker(
                            selection: $pickerItems,
                            maxSelectionCount: 9 - images.count,
                            matching: .images
                        ) {
                            VStack(spacing: 4) {
                                if isLoadingImages {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Image(systemName: "photo.badge.plus")
                                        .font(.system(size: 22))
                                }
                                Text("\(images.count)/9")
                                    .font(.caption2)
                            }
                            .foregroundStyle(.secondary)
                            .frame(width: 84, height: 84)
                            // 图片占位框：轻透底色 + 细虚线，不再用浓重玻璃底和强调色描边
                            .background {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(uiColor: .systemBackground).opacity(0.32))
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(
                                        Color(uiColor: .separator).opacity(0.7),
                                        style: StrokeStyle(lineWidth: 1, dash: [4])
                                    )
                            )
                        }
                        .disabled(isLoadingImages)
                        .accessibilityLabel("添加图片")
                    }
                }
            }
            Text("最多 9 张图片；图片会先上传到 B 站图片服务再随动态发布。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    @MainActor
    private func loadPickedImages(_ items: [PhotosPickerItem]) async {
        isLoadingImages = true
        defer {
            isLoadingImages = false
            pickerItems = []
        }
        for item in items {
            guard images.count < 9 else { break }
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else { continue }
            let resized = image.downscaled(maxDimension: 1440)
            images.append(resized)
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
        guard !content.isEmpty || !images.isEmpty, !sending, !isLoadingImages else { return }
        sending = true
        errorText = ""
        let toUpload = images
        let option = replyOption
        Task {
            var uploaded: [UploadedDynamicImage] = []
            for (index, image) in toUpload.enumerated() {
                progressText = "正在上传图片 \(index + 1)/\(toUpload.count)…"
                guard let data = image.jpegData(compressionQuality: 0.85) else {
                    sending = false
                    progressText = ""
                    errorText = "第 \(index + 1) 张图片编码失败"
                    return
                }
                let result = await BiliService.shared.uploadDynamicImage(data: data)
                switch result {
                case .success(let image):
                    uploaded.append(image)
                case .failure(let failure):
                    sending = false
                    progressText = ""
                    errorText = failure.message
                    return
                }
            }
            progressText = "正在发布动态…"
            let result = await BiliService.shared.publishDynamic(
                text: content,
                images: uploaded,
                replyOption: option
            )
            sending = false
            progressText = ""
            if result.ok {
                succeed = true
            } else {
                errorText = result.message
            }
        }
    }
}

private extension UIImage {
    func downscaled(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxDimension, longest > 0 else { return self }
        let scale = maxDimension / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
