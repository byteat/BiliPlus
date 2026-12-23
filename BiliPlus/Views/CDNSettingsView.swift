import SwiftUI

/// B 站视频 CDN：自动测速选择最快线路，或手动指定腾讯云 / 阿里云 / 华为云等镜像。
struct CDNSettingsView: View {
    @State private var latencies: [String: Double] = CDNService.decodeLatencies(SettingsStore.shared.cdnLatencies)
    @State private var testing = false
    @State private var testedAt: Date?

    var body: some View {
        SettingsPageScaffold(title: "CDN 设置") {
            SectionHeader(title: "线路选择")
            // 线路模式选择：两枚原生玻璃按钮；当前选中项带强调色轻染与对勾，按下/长按由系统交互式玻璃反馈
            GlassEffectContainer(spacing: 8) {
                VStack(spacing: 8) {
                    glassChoiceRow(title: "自动选择（测速最快）", subtitle: autoSubtitle, selected: SettingsStore.shared.cdnMode == "auto") {
                        SettingsStore.shared.cdnMode = "auto"
                    }
                    glassChoiceRow(title: "手动选择", subtitle: manualSubtitle, selected: SettingsStore.shared.cdnMode == "manual") {
                        SettingsStore.shared.cdnMode = "manual"
                    }
                }
            }

            SectionHeader(title: "测速")
            // 测速主操作为独立原生玻璃按钮（不再是玻璃分组里的纯文本行），常态通透、按下有液态高光
            Button {
                runSpeedTest()
            } label: {
                HStack(spacing: 8) {
                    if testing { ProgressView().controlSize(.small) }
                    else { Image(systemName: "speedometer").foregroundStyle(SettingsStore.shared.accent.color) }
                    Text(testing ? "正在测速…" : "开始测速")
                        .font(.body.weight(.medium))
                    Spacer()
                    if let testedAt {
                        Text(testedAt.formatted(date: .omitted, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.roundedRectangle(radius: 16))
            .tint(.primary)
            .disabled(testing)
            .accessibilityIdentifier("cdn-speed-test-button")

            // 测速结果明细属于内容（只读信息），保留在玻璃分组卡片中展示
            SettingsGroup {
                ForEach(CDNService.candidates) { cdn in
                    cdnRow(cdn)
                    if cdn.id != CDNService.candidates.last?.id { RowDivider() }
                }
            }
            SettingsFooterText(text: "测速对每条线路发送 HEAD 请求，记录首包耗时；不可达显示「不可达」。自动模式使用测速最快且可达的线路，手动模式使用你选中的线路。")

            SectionHeader(title: "手动线路")
            // 19 条候选线路使用静态轻量列表行（零逐行 .glassEffect / .glass），
            // 既避免巨型 GlassEffectContainer 造成点击失效与掉帧，也让选中态即时更新
            SettingsGroup {
                ForEach(Array(CDNService.candidates.enumerated()), id: \.element.id) { index, cdn in
                    manualCDNRow(cdn)
                    if index < CDNService.candidates.count - 1 { RowDivider() }
                }
            }
            SettingsGroup {
                HStack {
                    Text("自定义域名").font(.body)
                    Spacer()
                    TextField("留空不使用", text: settingsBinding(\.customCDN))
                        .multilineTextAlignment(.center)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .frame(maxWidth: 190)
                        .accessibilityIdentifier("cdn-custom-host-field")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            SettingsFooterText(text: "自定义域名优先级最高，填写后所有视频播放地址的域名都会替换为该域名；资源路径保持不变。")
        }
        .onAppear {
            latencies = CDNService.decodeLatencies(SettingsStore.shared.cdnLatencies)
        }
    }

    /// 可单选的线路/模式行：原生玻璃按钮（.glass 提供按下与长按交互），选中项加强调色轻染与对勾。
    @ViewBuilder
    private func glassChoiceRow(title: String, subtitle: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body).foregroundStyle(.primary)
                    if !subtitle.isEmpty {
                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(minHeight: 46)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: 16))
        // 选中项：强调色轻染并强调文字；未选中：primary 中性玻璃 + 主色文字（不继承全局粉色）
        .tint(selected ? SettingsStore.shared.accent.color : .primary)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var autoSubtitle: String {
        let best = SettingsStore.shared.cdnBestHost
        guard !best.isEmpty else { return "尚未测速，当前使用 B 站默认线路" }
        let name = CDNService.candidates.first { $0.host == best }?.name ?? best
        return "当前最快：\(name)"
    }

    private var manualSubtitle: String {
        let host = SettingsStore.shared.selectedCDN
        guard !host.isEmpty else { return "未选择，使用 B 站默认线路" }
        return CDNService.candidates.first { $0.host == host }?.name ?? host
    }

    private func manualCDNRow(_ cdn: BilibiliCDN) -> some View {
        let selected = SettingsStore.shared.cdnMode == "manual" && SettingsStore.shared.selectedCDN == cdn.host
        return Button {
            SettingsStore.shared.cdnMode = "manual"
            SettingsStore.shared.selectedCDN = cdn.host
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(cdn.name)
                        .font(.body)
                        .foregroundStyle(selected ? SettingsStore.shared.accent.color : .primary)
                    Text(cdn.host)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SettingsStore.shared.accent.color)
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityIdentifier("cdn-manual-\(cdn.id)")
    }

    private func cdnRow(_ cdn: BilibiliCDN) -> some View {
        let ms = latencies[cdn.host]
        let isBest = SettingsStore.shared.cdnBestHost == cdn.host
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(cdn.name).font(.body)
                    if isBest {
                        Text("最快")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(SettingsStore.shared.accent.fillColor, in: Capsule())
                    }
                }
                Text(cdn.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if testing {
                ProgressView().controlSize(.small)
            } else if let ms {
                Text(ms > 0 ? "\(Int(ms.rounded())) ms" : "不可达")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(ms > 0 ? Color.primary : Color.secondary)
            } else {
                Text("未测速").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func runSpeedTest() {
        guard !testing else { return }
        testing = true
        Task {
            let result = await CDNService.speedTest()
            let best = CDNService.bestHost(from: result) ?? ""
            await MainActor.run {
                latencies = result
                SettingsStore.shared.cdnLatencies = CDNService.encodeLatencies(result)
                if !best.isEmpty { SettingsStore.shared.cdnBestHost = best }
                testedAt = Date()
                testing = false
                NSLog("%@", "[CDN] speedtest result=\(result) best=\(best)")
            }
        }
    }
}
