import SwiftUI
import UniformTypeIdentifiers

/// 设置 → 备份与恢复。
/// 备份方式可选「本地文件」或「WebDAV」；两者使用同一份完整备份（全部设置 + 全部账号登录凭据 + 当前激活账号）。
/// 导出含明文凭据，导出/上传与导入/恢复前都必须确认；日志不打印任何凭据内容。
/// WebDAV 配置仍只把密码存钥匙串，界面不回显已保存密码。
struct WebDAVSettingsView: View {
    private enum BackupMethod: String, CaseIterable, Identifiable {
        case local = "本地文件"
        case webdav = "WebDAV"
        var id: String { rawValue }
    }

    private enum BackupAlert: String, Identifiable {
        case exportConfirm
        case importConfirm
        case clearWebDAV
        var id: String { rawValue }
    }

    @State private var method: BackupMethod = .local
    @State private var serverURL = ""
    @State private var username = ""
    @State private var password = ""
    @State private var directory = "BiliPlus"
    @State private var hasStoredPassword = false
    @State private var busy = false
    @State private var statusText = ""
    @State private var statusIsError = false
    @State private var activeAlert: BackupAlert?
    @State private var pendingImportData: Data?
    @State private var pendingPreview: BiliBackupPreview?
    @State private var shareURL: URL?
    @State private var showShareSheet = false
    @State private var showImporter = false

    var body: some View {
        SettingsPageScaffold(title: "备份与恢复") {
            SectionHeader(title: "备份方式")
            SegmentedPills(items: BackupMethod.allCases, label: { $0.rawValue }, selection: $method)
                .accessibilityIdentifier("backup-method-picker")

            if method == .local {
                localSection
            } else {
                webDAVSection
            }

            if !statusText.isEmpty {
                SettingsGroup {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: statusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(statusIsError ? .orange : .green)
                        Text(statusText)
                            .font(.footnote)
                            .foregroundStyle(statusIsError ? .primary : .secondary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("webdav-status")
                    }
                    .padding(14)
                }
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.json, .data]
        ) { result in
            handleImportedFile(result)
        }
        .sheet(isPresented: $showShareSheet, onDismiss: cleanupSharedFile) {
            if let shareURL {
                NativeShareSheet(items: [shareURL])
            }
        }
        .alert(item: $activeAlert) { kind in
            makeAlert(kind)
        }
        .onAppear {
            let cfg = WebDAVConfigStore.current
            if serverURL.isEmpty { serverURL = cfg.serverURL }
            if username.isEmpty { username = cfg.username }
            if directory.isEmpty || directory == "BiliPlus" { directory = cfg.directory.isEmpty ? "BiliPlus" : cfg.directory }
            hasStoredPassword = !cfg.password.isEmpty
        }
        .onDisappear {
            cleanupSharedFile()
            pendingImportData = nil
            pendingPreview = nil
        }
    }

    // MARK: - 本地文件方式

    @ViewBuilder
    private var localSection: some View {
        SectionHeader(title: "本地导出 / 导入")
        GlassEffectContainer(spacing: 8) {
            VStack(spacing: 8) {
                Button {
                    activeAlert = .exportConfirm
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(SettingsStore.shared.accent.color)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("导出完整备份")
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("生成 JSON 文件并通过系统面板保存/分享（全部设置、自定义壁纸与 \(CredentialStore.accounts.count) 个账号的登录凭据）")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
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
                .tint(.primary)
                .disabled(busy)
                .accessibilityIdentifier("backup-local-export")

                Button {
                    showImporter = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "square.and.arrow.down")
                            .foregroundStyle(SettingsStore.shared.accent.color)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("从本地文件导入")
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("选择 JSON 备份文件恢复；恢复前先校验并确认覆盖")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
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
                .tint(.primary)
                .disabled(busy)
                .accessibilityIdentifier("backup-local-import")
            }
        }
        SettingsFooterText(text: "完整备份为 biliplus.backup.v2 JSON：包含全部设置项、自定义壁纸图片（Documents/custom-wallpaper.jpg，base64，上限 20MB）、所有已保存账号的登录凭据（SESSDATA、bili_jct、DedeUserID、access_key、refresh_token 等实际字段）与当前激活账号。导出文件是明文，请妥善保管，不要分享给不可信的人；恢复会覆盖当前设置与账号，并把备份中的壁纸写回 Documents/custom-wallpaper.jpg。旧版 biliplus.settings.v1 仅设置备份仍可导入，只恢复设置，不改动当前账号。")
    }

    // MARK: - WebDAV 方式

    @ViewBuilder
    private var webDAVSection: some View {
        SectionHeader(title: "WebDAV 服务器")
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

        GlassEffectContainer(spacing: 8) {
            VStack(spacing: 8) {
                Button {
                    saveConfig()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "key.fill")
                            .foregroundStyle(SettingsStore.shared.accent.color)
                        Text("保存配置到钥匙串")
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 46)
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.roundedRectangle(radius: 16))
                .tint(.primary)
                .disabled(busy)

                Button {
                    runConnectionTest()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                            .foregroundStyle(SettingsStore.shared.accent.color)
                        Text("测试连接")
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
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
                .tint(.primary)
                .disabled(busy)
                .accessibilityIdentifier("webdav-test")
            }
        }

        SectionHeader(title: "备份与恢复")
        GlassEffectContainer(spacing: 8) {
            VStack(spacing: 8) {
                Button {
                    activeAlert = .exportConfirm
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "icloud.and.arrow.up")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("备份到 WebDAV（完整备份）")
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("上传 biliplus_settings_ios.json（全部设置、自定义壁纸 + \(CredentialStore.accounts.count) 个账号的登录凭据，含明文）")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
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
                .tint(.primary)
                .disabled(busy)
                .accessibilityIdentifier("webdav-backup")

                Button {
                    requestRestoreFromWebDAV()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "icloud.and.arrow.down")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("从 WebDAV 恢复")
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("下载备份，校验后确认覆盖；兼容旧版仅设置备份")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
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
                .tint(.primary)
                .disabled(busy)
                .accessibilityIdentifier("webdav-restore")

                Button {
                    runSelfCheck()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "checklist")
                        Text("本地备份格式自检")
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 46)
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.roundedRectangle(radius: 16))
                .tint(.primary)
                .disabled(busy)
                .accessibilityIdentifier("webdav-selfcheck")

                Button(role: .destructive) {
                    activeAlert = .clearWebDAV
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "trash")
                        Text("清除 WebDAV 配置")
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                    }
                    .foregroundStyle(.red)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 46)
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.roundedRectangle(radius: 16))
                .tint(.primary)
                .disabled(busy)
            }
        }
        SettingsFooterText(text: "WebDAV 上传/下载与本地文件使用同一份完整备份（全部设置 + 自定义壁纸图片 + 全部账号登录凭据 + 当前激活账号），包含明文凭据，请使用可信的私有服务器。地址、用户名与目录存本机；密码仅保存在系统钥匙串，不写日志、不上传到 B 站。旧版 biliplus.settings.v1 仅设置备份仍可恢复。")
    }

    // MARK: - 确认弹窗

    private func makeAlert(_ kind: BackupAlert) -> Alert {
        switch kind {
        case .exportConfirm:
            let count = CredentialStore.accounts.count
            let isLocal = method == .local
            return Alert(
                title: Text(isLocal ? "确认导出完整备份？" : "确认上传完整备份到 WebDAV？"),
                message: Text("备份包含全部设置、自定义壁纸图片（如已设置）以及 \(count) 个已保存账号的明文登录凭据（Cookie 等）。请妥善保管备份文件，不要分享给不可信的人。"),
                primaryButton: .default(Text(isLocal ? "导出" : "上传")) { performExport() },
                secondaryButton: .cancel(Text("取消"))
            )
        case .importConfirm:
            let preview = pendingPreview
            let isLegacy = preview?.isLegacy ?? true
            let accountsText = isLegacy
                ? "仅恢复设置，不修改当前账号"
                : "恢复 \(preview?.accountCount ?? 0) 个账号并切换为备份中的激活账号"
            let wallpaperText: String
            if let preview, !preview.isLegacy {
                wallpaperText = preview.hasWallpaper
                    ? "，并写入自定义壁纸（\(preview.wallpaperBytes) 字节）"
                    : "（备份未含自定义壁纸图片）"
            } else {
                wallpaperText = ""
            }
            return Alert(
                title: Text("确认覆盖并恢复备份？"),
                message: Text("将覆盖当前设置（可应用 \(preview?.settingsCount ?? 0) 项）\(wallpaperText)与账号数据：\(accountsText)。此操作不可撤销。"),
                primaryButton: .destructive(Text("覆盖并恢复")) { applyPendingImport() },
                secondaryButton: .cancel(Text("取消")) {
                    pendingImportData = nil
                    pendingPreview = nil
                }
            )
        case .clearWebDAV:
            return Alert(
                title: Text("清除 WebDAV 配置？"),
                message: Text("只删除本机钥匙串中的地址、用户名与密码。"),
                primaryButton: .destructive(Text("清除")) { clearWebDAVConfig() },
                secondaryButton: .cancel(Text("取消"))
            )
        }
    }

    // MARK: - 表单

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

    // MARK: - WebDAV 配置

    private var currentConfig: WebDAVConfig {
        var cfg = WebDAVConfig(
            serverURL: serverURL.trimmingCharacters(in: .whitespacesAndNewlines),
            username: username.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password,
            directory: directory
        )
        if password.isEmpty {
            cfg.password = WebDAVConfigStore.current.password
        }
        return cfg
    }

    private func setStatus(_ text: String, error: Bool) {
        statusText = text
        statusIsError = error
        NSLog("%@", "[Backup] ui status error=\(error) text=\(text)")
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

    private func clearWebDAVConfig() {
        WebDAVConfigStore.clear()
        serverURL = ""
        username = ""
        password = ""
        directory = "BiliPlus"
        hasStoredPassword = false
        setStatus("已清除本机保存的 WebDAV 配置（服务器上的备份文件不受影响）", error: false)
    }

    // MARK: - 导出（本地 / WebDAV）

    @MainActor
    private func performExport() {
        guard !busy else { return }
        if method == .local {
            guard let data = BiliBackupService.exportFullBackup() else {
                setStatus("导出失败：无法生成完整备份", error: true)
                return
            }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyyMMdd-HHmmss"
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("BiliPlus-Backup-\(formatter.string(from: Date())).json")
            do {
                try data.write(to: url, options: .atomic)
                cleanupSharedFile()
                shareURL = url
                showShareSheet = true
                let wallpaperNote = wallpaperSummary(data)
                setStatus("已生成完整备份（\(data.count) 字节，含 \(SettingsStore.backupKeys.count) 项设置\(wallpaperNote)与 \(CredentialStore.accounts.count) 个账号凭据）。请在系统分享面板中选择保存到文件或发送方式。", error: false)
            } catch {
                setStatus("写入备份文件失败：\(error.localizedDescription)", error: true)
            }
            return
        }
        let cfg = currentConfig
        guard cfg.isConfigured else { setStatus(WebDAVError.invalidConfig.localizedDescription, error: true); return }
        _ = WebDAVConfigStore.save(cfg)
        hasStoredPassword = !cfg.password.isEmpty
        password = ""
        guard let payload = BiliBackupService.exportFullBackup() else {
            setStatus("导出失败：无法生成完整备份", error: true)
            return
        }
        busy = true
        statusText = ""
        Task { @MainActor in
            defer { busy = false }
            do {
                let client = WebDAVClient(config: cfg)
                try await client.uploadSettingsBackup(payload)
                let wallpaperNote = wallpaperSummary(payload)
                setStatus("备份成功：已上传 \(WebDAVClient.backupFileName)（\(payload.count) 字节，含 \(SettingsStore.backupKeys.count) 项设置\(wallpaperNote)与 \(CredentialStore.accounts.count) 个账号凭据）", error: false)
            } catch {
                setStatus("备份失败：\(error.localizedDescription)", error: true)
            }
        }
    }

    // MARK: - 导入（本地 / WebDAV）

    private func handleImportedFile(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            setStatus("读取备份文件失败：\(error.localizedDescription)", error: true)
        case .success(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                prepareImport(data)
            } catch {
                setStatus("读取备份文件失败：\(error.localizedDescription)", error: true)
            }
        }
    }

    private func requestRestoreFromWebDAV() {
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
                prepareImport(data)
            } catch {
                setStatus("恢复失败：\(error.localizedDescription)", error: true)
            }
        }
    }

    @MainActor
    private func prepareImport(_ data: Data) {
        do {
            let preview = try BiliBackupService.preview(data)
            pendingImportData = data
            pendingPreview = preview
            activeAlert = .importConfirm
            NSLog("%@", "[Backup] prepared import format=\(preview.format) settings=\(preview.settingsCount) accounts=\(preview.accountCount) legacy=\(preview.isLegacy) bytes=\(data.count)")
        } catch {
            pendingImportData = nil
            pendingPreview = nil
            setStatus("导入失败：\(error.localizedDescription)", error: true)
        }
    }

    @MainActor
    private func applyPendingImport() {
        guard let data = pendingImportData else { return }
        pendingImportData = nil
        pendingPreview = nil
        do {
            let result = try BiliBackupService.restore(data)
            if result.isLegacy {
                setStatus("恢复成功：已应用 \(result.settingsApplied) 项设置（旧版仅设置备份，账号未改动）", error: false)
            } else {
                let wallpaperNote = result.wallpaperRestored ? "，已写回自定义壁纸" : ""
                setStatus("恢复成功：已应用 \(result.settingsApplied) 项设置\(wallpaperNote)，恢复 \(result.accountsRestored) 个账号（当前激活账号 \(result.activeMid ?? 0)）", error: false)
            }
            // 无论 legacy 或完整备份，恢复后同步内存账号态并广播，「我的」页即时刷新登录态与预览
            Task { @MainActor in
                await AccountStore.shared.reloadAfterRestore()
                NotificationCenter.default.post(name: .biliPlusBackupDidRestore, object: nil)
            }
        } catch {
            setStatus("恢复失败：\(error.localizedDescription)", error: true)
        }
    }

    /// 不依赖网络的格式自检：导出完整备份 → 校验可解析 → 报告设置/账号数量；不覆盖当前数据。
    private func runSelfCheck() {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            defer { busy = false }
            guard let data = BiliBackupService.exportFullBackup() else {
                setStatus("自检失败：无法导出完整备份", error: true)
                return
            }
            do {
                let preview = try BiliBackupService.preview(data)
                let wallpaperNote = preview.hasWallpaper ? "有（\(preview.wallpaperBytes) 字节）" : "无"
                setStatus("自检通过：format=\(preview.format)，设置 \(preview.settingsCount) 项，账号 \(preview.accountCount) 个，当前激活账号 mid \(preview.activeMid ?? 0)，自定义壁纸=\(wallpaperNote)，\(data.count) 字节", error: false)
            } catch {
                setStatus("自检失败：\(error.localizedDescription)", error: true)
            }
        }
    }

    private func cleanupSharedFile() {
        if let shareURL {
            try? FileManager.default.removeItem(at: shareURL)
        }
        shareURL = nil
    }

    private func wallpaperSummary(_ data: Data) -> String {
        guard let preview = try? BiliBackupService.preview(data), preview.hasWallpaper else {
            return "、未含自定义壁纸"
        }
        return "、自定义壁纸 \(preview.wallpaperBytes) 字节"
    }
}
