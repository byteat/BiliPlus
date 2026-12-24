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

    init() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--screenshot-login-sms") {
            _tab = State(initialValue: .sms)
        }
    }

    // 短信登录
    @State private var phone = ""
    @State private var smsCode = ""
    @State private var smsStatus = ""
    @State private var smsError = ""
    @State private var smsSending = false
    @State private var smsLoggingIn = false
    @State private var smsCountdown = 0
    @State private var smsCountdownTask: Task<Void, Never>?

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
                    // 显式胶囊宽度与内边距，避免 toolbar 下 .glass 按钮被压成窄胶囊裁切文字
                    Button { dismiss() } label: {
                        Text("取消")
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 14)
                            .frame(width: 72, height: 44)
                            .glassBadge(.capsule)
                    }
                    .buttonStyle(.plain)
                    .tint(.primary)
                    .accessibilityLabel("取消登录")
                }
            }
            .task(id: "\(tab.rawValue)-\(reloadToken)") {
                guard tab == .qr else { return }
                await runQRLogin()
            }
        }
        .edgeSwipeBack()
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
                            .buttonStyle(.glassProminent)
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
                    errorMessage = "登录失败：凭证不完整或钥匙串保存失败，请刷新二维码重试"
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

    // MARK: - 短信登录

    private var phoneValid: Bool {
        phone.count == 11 && phone.allSatisfy({ $0.isNumber })
    }

    private var smsPanel: some View {
        GlassCard(cornerRadius: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: "message.badge")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                    Text("手机号验证码登录")
                        .font(.headline)
                    Spacer()
                }

                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("短信登录需要极验/图形安全验证，当前版本尚未接入验证码组件，暂不可用。请使用「扫码登录」。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityLabel("短信登录暂不可用，请使用扫码登录")

                VStack(alignment: .leading, spacing: 6) {
                    Text("手机号")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Text("+86")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        TextField("请输入 11 位手机号", text: $phone)
                            .keyboardType(.numberPad)
                            .textContentType(.telephoneNumber)
                            .onChange(of: phone) { _, value in
                                phone = String(value.filter { $0.isNumber }.prefix(11))
                            }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    // 手机号输入容器：通透圆角玻璃（含高光描边与 Reduce Transparency 不透明回退）
                    .appGlass(.rounded)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("验证码")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        TextField("请输入短信验证码", text: $smsCode)
                            .keyboardType(.numberPad)
                            .textContentType(.oneTimeCode)
                            .onChange(of: smsCode) { _, value in
                                smsCode = String(value.filter { $0.isNumber }.prefix(6))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            // 验证码输入框：通透圆角玻璃
                            .appGlass(.rounded)
                        Button {
                            sendSMSCode()
                        } label: {
                            if smsSending {
                                ProgressView().controlSize(.small)
                                    .frame(minWidth: 92)
                            } else {
                                Text(smsCountdown > 0 ? "重新发送(\(smsCountdown)s)" : "发送验证码")
                                    .font(.caption.weight(.semibold))
                                    .frame(minWidth: 92)
                                    .contentShape(Capsule())
                            }
                        }
                        // 次级操作：原生玻璃按钮（当前功能未接入而禁用，禁用态由系统自动降权）
                        .buttonStyle(.glass)
                        .tint(SettingsStore.shared.accent.fillColor)
                        .disabled(true)
                    }
                }

                if !smsStatus.isEmpty {
                    Text(smsStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !smsError.isEmpty {
                    Text(smsError)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    submitSMSLogin()
                } label: {
                    HStack(spacing: 6) {
                        if smsLoggingIn { ProgressView().controlSize(.small) }
                        Text("登录")
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .contentShape(Capsule())
                }
                // 主操作：强调色玻璃（原生 prominent glass；当前禁用）
                .buttonStyle(.glassProminent)
                .tint(SettingsStore.shared.accent.fillColor)
                .disabled(true)

                Text("验证码由 B 站官方接口发送；若服务端要求安全验证，会在此显示 B 站返回的提示。也可切换到扫码登录。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity)
        }
        .onDisappear {
            smsCountdownTask?.cancel()
        }
    }

    private func sendSMSCode() {
        guard phoneValid, !smsSending, smsCountdown == 0 else { return }
        smsSending = true
        smsError = ""
        smsStatus = ""
        let tel = phone
        Task {
            let result = await BiliService.shared.sendSMSLoginCode(tel: tel)
            smsSending = false
            if result.ok {
                smsStatus = "验证码已发送，请查看短信"
                startCountdown()
            } else {
                smsError = result.message
            }
        }
    }

    private func startCountdown() {
        smsCountdownTask?.cancel()
        smsCountdown = 60
        smsCountdownTask = Task {
            while !Task.isCancelled, smsCountdown > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                smsCountdown -= 1
            }
        }
    }

    private func submitSMSLogin() {
        guard phoneValid, !smsCode.isEmpty, !smsLoggingIn else { return }
        smsLoggingIn = true
        smsError = ""
        smsStatus = "正在登录…"
        let tel = phone
        let code = smsCode
        Task {
            let result = await BiliService.shared.smsLogin(tel: tel, code: code)
            switch result {
            case .succeeded(let cookie):
                smsStatus = "登录成功，正在同步账号…"
                let ok = await AccountStore.shared.signIn(cookie: cookie)
                smsLoggingIn = false
                if ok {
                    try? await Task.sleep(for: .milliseconds(350))
                    dismiss()
                } else {
                    smsStatus = ""
                    smsError = "凭证不完整，请重试"
                }
            case .failed(let message):
                smsLoggingIn = false
                smsStatus = ""
                smsError = message
            default:
                smsLoggingIn = false
                smsStatus = ""
                smsError = "登录未完成，请稍后重试"
            }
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
