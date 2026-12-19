import SwiftUI

/// 登录：短信验证码 / 扫码两个 tab，凭证仅保存在钥匙串
struct LoginView: View {
    @Environment(\.dismiss) private var dismiss

    private enum LoginTab: String, CaseIterable, Identifiable {
        case sms = "短信登录"
        case qr = "扫码登录"
        var id: String { rawValue }
    }

    @State private var tab: LoginTab = .sms
    @State private var phone = ""
    @State private var code = ""
    @State private var notice = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    SegmentedPills(items: LoginTab.allCases, label: { $0.rawValue }, selection: $tab)

                    if tab == .sms {
                        smsForm
                    } else {
                        qrPanel
                    }

                    keychainNote

                    if !notice.isEmpty {
                        Text(notice)
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .multilineTextAlignment(.center)
                    }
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
        }
    }

    private var smsForm: some View {
        GlassCard(cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text("手机号")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("请输入手机号", text: $phone)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .appGlass(.rounded)

                Text("验证码")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    TextField("请输入验证码", text: $code)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.plain)
                        .padding(12)
                    Button("获取验证码") {
                        notice = "演示验证码：123456（本 App 不会真正发送短信）"
                    }
                    .buttonStyle(.glass)
                }
                .appGlass(.rounded)

                Button("登录") { signIn() }
                    .buttonStyle(.glass)
                    .disabled(phone.count < 11 || code.count < 4)
                    .frame(maxWidth: .infinity)
            }
            .padding(16)
        }
    }

    private var qrPanel: some View {
        GlassCard(cornerRadius: 20) {
            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.white)
                    Image(systemName: "qrcode")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 148, height: 148)
                        .foregroundStyle(.black)
                }
                .frame(width: 190, height: 190)

                Text("请使用哔哩哔哩 App 扫描二维码完成登录")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button("模拟扫码成功") { signIn() }
                    .buttonStyle(.glass)
            }
            .padding(20)
        }
    }

    private var keychainNote: some View {
        GlassCard(cornerRadius: 16) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lock.shield.fill")
                    .foregroundStyle(SettingsStore.shared.accent.color)
                Text("登录凭证仅保存在系统钥匙串（Keychain）中。本演示 App 不会将手机号或验证码上传至自有服务器。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func signIn() {
        let mid = Int(phone) ?? 12345678
        AccountStore.shared.signIn(name: "玻璃观察者", mid: mid)
        dismiss()
    }
}
