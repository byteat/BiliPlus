import SwiftUI
import UIKit
import CoreImage.CIFilterBuiltins

/// 登录：真实扫码登录（B 站 passport 接口），凭证仅保存在钥匙串
struct LoginView: View {
    @Environment(\.dismiss) private var dismiss

    private enum LoginTab: String, CaseIterable, Identifiable {
        case qr = "扫码登录"
        case sms = "短信登录"
        var id: String { rawValue }
    }

    @State private var tab: LoginTab = .qr
    @State private var qrSession: QRLoginSession?
    @State private var qrImage: UIImage?
    @State private var status = "正在生成二维码…"
    @State private var errorMessage = ""
    @State private var isExpired = false
    @State private var reloadToken = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    SegmentedPills(items: LoginTab.allCases, label: { $0.rawValue }, selection: $tab)

                    if tab == .qr {
                        qrPanel
                    } else {
                        smsPanel
                    }

                    keychainNote
                }
                .padding(20)
            }
            .background(WallpaperBackground())
            .navigationTitle("登录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            .task(id: "\(tab.rawValue)-\(reloadToken)") {
                guard tab == .qr else { return }
                await runQRLogin()
            }
        }
    }

    // MARK: - 扫码登录

    private var qrPanel: some View {
        GlassCard(cornerRadius: 22) {
            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(.white)
                    if let qrImage {
                        Image(uiImage: qrImage)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .padding(12)
                    } else {
                        ProgressView()
                            .tint(.black)
                            .frame(width: 170, height: 170)
                    }
                    if isExpired {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(.black.opacity(0.55))
                        VStack(spacing: 10) {
                            Image(systemName: "qrcode.viewfinder")
                                .font(.system(size: 30))
                                .foregroundStyle(.white)
                            Button("刷新二维码") {
                                reloadToken += 1
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(SettingsStore.shared.accent.fillColor)
                        }
                    }
                }
                .frame(width: 200, height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                HStack(spacing: 6) {
                    Image(systemName: isExpired ? "exclamationmark.circle" : "qrcode")
                    Text(status)
                        .multilineTextAlignment(.center)
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(errorMessage.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(.orange))

                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Text("打开哔哩哔哩 App → 我的 → 扫一扫")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
        }
    }

    @MainActor
    private func runQRLogin() async {
        qrSession = nil
        qrImage = nil
        status = "正在生成二维码…"
        errorMessage = ""
        isExpired = false

        guard let session = await BiliService.shared.qrLoginGenerate() else {
            status = "二维码生成失败"
            errorMessage = "请检查网络后点击刷新重试"
            isExpired = true
            return
        }
        qrSession = session
        qrImage = Self.makeQRImage(session.url)
        status = "请使用哔哩哔哩 App 扫描二维码"

        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2))
            if Task.isCancelled { return }
            let result = await BiliService.shared.qrLoginPoll(key: session.key)
            switch result {
            case .waiting:
                status = "等待扫码…"
            case .scanned:
                status = "已扫码，请在手机上确认登录"
            case .succeeded(let cookie):
                status = "登录成功，正在同步账号…"
                let ok = await AccountStore.shared.signIn(cookie: cookie)
                if ok {
                    try? await Task.sleep(for: .milliseconds(350))
                    dismiss()
                } else {
                    status = "登录失败"
                    errorMessage = "凭证不完整，请刷新二维码重试"
                    isExpired = true
                }
                return
            case .expired:
                status = "二维码已过期"
                errorMessage = "点击刷新二维码重新获取"
                isExpired = true
                return
            case .failed(let message):
                status = "登录失败"
                errorMessage = message
                isExpired = true
                return
            }
        }
    }

    private static let ciContext = CIContext()

    private static func makeQRImage(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = ciContext.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    // MARK: - 短信登录说明

    private var smsPanel: some View {
        GlassCard(cornerRadius: 22) {
            VStack(spacing: 12) {
                Image(systemName: "message.badge")
                    .font(.system(size: 36))
                    .foregroundStyle(SettingsStore.shared.accent.color)
                Text("短信登录暂未开放")
                    .font(.headline)
                Text("B 站短信登录需要完成安全验证。当前版本请使用扫码登录，凭证同样只保存在系统钥匙串中。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("使用扫码登录") {
                    withAnimation(reduceMotion ? nil : MotionToken.ui) { tab = .qr }
                }
                .buttonStyle(.borderedProminent)
                .tint(SettingsStore.shared.accent.fillColor)
            }
            .padding(22)
            .frame(maxWidth: .infinity)
        }
    }

    private var keychainNote: some View {
        GlassCard(cornerRadius: 16) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lock.shield.fill")
                    .foregroundStyle(SettingsStore.shared.accent.color)
                Text("登录凭证仅保存在系统钥匙串（Keychain）中，直接与 B 站官方接口通信，不经过任何自有服务器。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
