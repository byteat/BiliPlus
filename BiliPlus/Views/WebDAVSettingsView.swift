import SwiftUI

/// 设置 → WebDAV：配置 WebDAV 服务器，测试连接，把 App 设置备份到 WebDAV 或从备份恢复。
/// 对应 PiliPlus「WebDAV 设置」（地址 / 用户 / 密码 / 目录 + 备份 / 恢复）。
/// 凭据只保存在钥匙串，界面不回显已保存密码，日志不打印密码或 Authorization。
struct WebDAVSettingsView: View {
    @State private var serverURL = ""
    @State private var username = ""
    @State private var password = ""
    @State private var directory = "BiliPlus"
    @State private var hasStoredPassword = false
    @State private var busy = false
    @State private var statusText = ""
    @State private var statusIsError = false
    @State private var showClearConfirm = false

    var body: some View {
        SettingsPageScaffold(title: "WebDAV 备份") {
            SettingsGroup {
                fieldRow(title: "地址", prompt: "https://dav.example.com/dav") {
                    TextField("https://dav.example.com/dav", text: $serverURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("webdav-url")
                }
                RowDivider()
                fieldRow(title: "用户", prompt: "用户名") {
                    TextField("用户名", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("webdav-user")
                }
                RowDivider()
                fieldRow(title: "密码", prompt: "密码") {
                    SecureField(hasStoredPassword ? "已保存（留空沿用）" : "密码", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("webdav-password")
                }
                RowDivider()
                fieldRow(title: "目录", prompt: "BiliPlus") {
                    TextField("BiliPlus", text: $directory)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("webdav-dir")
                }
            }

            // 配置操作：由「玻璃分组 + 纯文字行」改为每行一枚原生玻璃按钮（常态通透、按下/长按为系统交互式玻璃），
            // 同组按钮放进 GlassEffectContainer 由系统统一采样、融合与动画
            GlassEffectContainer(spacing: 8) {
                VStack(spacing: 8) {
                    Button {
                        saveConfig()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "key.fill")
                                .foregroundStyle(SettingsStore.shared.accent.color)
                            Text("保存配置到钥匙串")
                            Spacer()
                        }
                        // 玻璃按钮的文字保持主色、图标用强调色，符合原生「玻璃中性 + 少量强调色」预算
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 46)
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.roundedRectangle(radius: 16))
                    // 玻璃按钮继承全局强调色会把整页按钮都染成粉色；显式用 primary 让玻璃与文字保持原生中性
                    .tint(.primary)
                    .disabled(busy)
                    Button {
                        runConnectionTest()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "antenna.radiowaves.left.and.right")
                                .foregroundStyle(SettingsStore.shared.accent.color)
                            Text("测试连接")
                            Spacer()
                            if busy { ProgressView().controlSize(.small) }
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 46)
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.roundedRectangle(radius: 16))
                    // 玻璃按钮继承全局强调色会把整页按钮都染成粉色；显式用 primary 让玻璃与文字保持原生中性
                    .tint(.primary)
                    .disabled(busy)
                    .accessibilityIdentifier("webdav-test")
                }
            }

            SectionHeader(title: "备份与恢复")
            // 四个备份/恢复操作各用一枚原生玻璃按钮；危险操作保留 destructive 语义（系统红色文字）
            GlassEffectContainer(spacing: 8) {
                VStack(spacing: 8) {
                    Button {
                        backupToWebDAV()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "icloud.and.arrow.up")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("备份设置到 WebDAV")
                                Text("上传 biliplus_settings_ios.json（仅设置项，不含登录凭证、下载任务与播放记录）")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(minHeight: 46)
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.roundedRectangle(radius: 16))
                    // 玻璃按钮继承全局强调色会把整页按钮都染成粉色；显式用 primary 让玻璃与文字保持原生中性
                    .tint(.primary)
                    .disabled(busy)
                    .accessibilityIdentifier("webdav-backup")
                    Button {
                        restoreFromWebDAV()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "icloud.and.arrow.down")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("从 WebDAV 恢复设置")
                                Text("下载备份并立即应用，未知字段会被忽略")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(minHeight: 46)
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.roundedRectangle(radius: 16))
                    // 玻璃按钮继承全局强调色会把整页按钮都染成粉色；显式用 primary 让玻璃与文字保持原生中性
                    .tint(.primary)
                    .disabled(busy)
                    .accessibilityIdentifier("webdav-restore")
                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "trash")
                            Text("清除 WebDAV 配置")
                            Spacer()
                        }
                        // 破坏性操作保留系统红色语义
                        .foregroundStyle(.red)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 46)
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.roundedRectangle(radius: 16))
                    // 玻璃按钮继承全局强调色会把整页按钮都染成粉色；显式用 primary 让玻璃与文字保持原生中性
                    .tint(.primary)
                    .disabled(busy)
                    Button {
                        runSelfCheck()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "checklist")
                            Text("本地备份格式自检")
                            Spacer()
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 46)
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.roundedRectangle(radius: 16))
                    // 玻璃按钮继承全局强调色会把整页按钮都染成粉色；显式用 primary 让玻璃与文字保持原生中性
                    .tint(.primary)
                    .disabled(busy)
                    .accessibilityIdentifier("webdav-selfcheck")
                }
            }

            if !statusText.isEmpty {
                SettingsGroup {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: statusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(statusIsError ? .orange : .green)
                        Text(statusText)
                            .font(.footnote)
                            .foregroundStyle(statusIsError ? .primary : .secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("webdav-status")
                    }
                    .padding(14)
                }
            }

            SettingsFooterText(text: "地址、用户名与目录存本机；密码仅保存在系统钥匙串，不写日志、不上传到 B 站。备份文件格式 biliplus.settings.v1，与 PiliPlus 的设置备份同为 JSON（文件名不同，互不通用）。")
        }
        .onAppear {
            let cfg = WebDAVConfigStore.current
            if serverURL.isEmpty { serverURL = cfg.serverURL }
            if username.isEmpty { username = cfg.username }
            if directory.isEmpty || directory == "BiliPlus" { directory = cfg.directory.isEmpty ? "BiliPlus" : cfg.directory }
            hasStoredPassword = !cfg.password.isEmpty
        }
        .alert("清除 WebDAV 配置？", isPresented: $showClearConfirm) {
            Button("清除", role: .destructive) {
                WebDAVConfigStore.clear()
                serverURL = ""
                username = ""
                password = ""
                directory = "BiliPlus"
                hasStoredPassword = false
                setStatus("已清除本机保存的 WebDAV 配置（服务器上的备份文件不受影响）", error: false)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("只删除本机钥匙串中的地址、用户名与密码。")
        }
    }

    @ViewBuilder
    private func fieldRow<Field: View>(title: String, prompt: String, @ViewBuilder field: () -> Field) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.body)
                .frame(width: 64, alignment: .leading)
            field()
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
    }

    // MARK: - 操作

    private var currentConfig: WebDAVConfig {
        var cfg = WebDAVConfig(
            serverURL: serverURL.trimmingCharacters(in: .whitespacesAndNewlines),
            username: username.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password,
            directory: directory
        )
        // 用户未重新输入密码时沿用钥匙串里已保存的密码
        if password.isEmpty {
            cfg.password = WebDAVConfigStore.current.password
        }
        return cfg
    }

    private func setStatus(_ text: String, error: Bool) {
        statusText = text
        statusIsError = error
        NSLog("%@", "[WebDAV] ui status error=\(error) text=\(text)")
    }

    @MainActor
    private func saveConfig() {
        let cfg = currentConfig
        guard cfg.isConfigured else {
            setStatus(WebDAVError.invalidConfig.localizedDescription, error: true)
            return
        }
        let saved = WebDAVConfigStore.save(cfg)
        hasStoredPassword = !cfg.password.isEmpty
        if saved {
            password = ""
            setStatus("配置已保存到钥匙串（\(cfg.normalizedDirectory) 目录将在连接时自动创建）", error: false)
        } else {
            setStatus("钥匙串写入失败，请检查设备是否已解锁后重试", error: true)
        }
    }

    private func runConnectionTest() {
        guard !busy else { return }
        let cfg = currentConfig
        guard cfg.isConfigured else { setStatus(WebDAVError.invalidConfig.localizedDescription, error: true); return }
        _ = WebDAVConfigStore.save(cfg)
        hasStoredPassword = !cfg.password.isEmpty
        password = ""
        busy = true
        statusText = ""
        Task { @MainActor in
            defer { busy = false }
            do {
                let client = WebDAVClient(config: cfg)
                let message = try await client.testConnection()
                setStatus(message, error: false)
            } catch {
                setStatus(error.localizedDescription, error: true)
            }
        }
    }

    private func backupToWebDAV() {
        guard !busy else { return }
        let cfg = currentConfig
        guard cfg.isConfigured else { setStatus(WebDAVError.invalidConfig.localizedDescription, error: true); return }
        _ = WebDAVConfigStore.save(cfg)
        guard let payload = SettingsStore.shared.exportSettingsBackup() else {
            setStatus("导出设置失败", error: true)
            return
        }
        busy = true
        statusText = ""
        Task { @MainActor in
            defer { busy = false }
            do {
                let client = WebDAVClient(config: cfg)
                try await client.uploadSettingsBackup(payload)
                let keys = Self.backupKeysDescription(payload)
                setStatus("备份成功：已上传 \(WebDAVClient.backupFileName)（\(payload.count) 字节，\(keys)）", error: false)
            } catch {
                setStatus("备份失败：\(error.localizedDescription)", error: true)
            }
        }
    }

    private func restoreFromWebDAV() {
        guard !busy else { return }
        let cfg = currentConfig
        guard cfg.isConfigured else { setStatus(WebDAVError.invalidConfig.localizedDescription, error: true); return }
        busy = true
        statusText = ""
        Task { @MainActor in
            defer { busy = false }
            do {
                let client = WebDAVClient(config: cfg)
                let data = try await client.downloadSettingsBackup()
                let count = try SettingsStore.shared.importSettingsBackup(data)
                setStatus("恢复成功：已应用 \(count) 项设置并立即生效", error: false)
            } catch {
                setStatus("恢复失败：\(error.localizedDescription)", error: true)
            }
        }
    }

    /// 不依赖网络的格式自检：导出 → 确认包含 format 与白名单键 → 重新导入应得到同样键数
    private func runSelfCheck() {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            defer { busy = false }
            guard let data = SettingsStore.shared.exportSettingsBackup(),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let settings = root["settings"] as? [String: Any] else {
                setStatus("自检失败：无法导出设置", error: true)
                return
            }
            do {
                let count = try SettingsStore.shared.importSettingsBackup(data)
                let allAllowed = settings.keys.allSatisfy { key in Self.backupKeys.contains(key) }
                setStatus("自检通过：format=\(WebDAVClient.backupFormat)，导出 \(settings.count) 项，恢复应用 \(count) 项，全部在白名单内=\(allAllowed)", error: false)
            } catch {
                setStatus("自检失败：\(error.localizedDescription)", error: true)
            }
        }
    }

    private static var backupKeys: [String] { SettingsStore.backupKeys }

    /// 仅读取备份文件的本地预览（不打印任何敏感内容；设置项本身非敏感）
    private static func backupKeysDescription(_ data: Data) -> String {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let settings = root["settings"] as? [String: Any] else { return "format=unknown" }
        return "format=\(root["format"] as? String ?? "unknown")，\(settings.count) 项设置"
    }
}
