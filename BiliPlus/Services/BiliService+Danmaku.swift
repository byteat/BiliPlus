import Foundation

extension Notification.Name {
    /// 全屏播放器请求强制在线刷新弹幕（由 PlayerView 监听并执行）
    static let biliPlusRefreshDanmaku = Notification.Name("biliPlusRefreshDanmaku")
}

extension BiliService {
    /// 真实弹幕：按 6 分钟分段拉取 `/x/v2/dm/web/seg.so`，protobuf 解码。
    func danmaku(cid: Int, aid: Int, duration: Int) async -> [DanmakuItem] {
        guard cid > 0 else { return [] }
        let segmentCount = min(max(1, Int(ceil(Double(max(duration, 1)) / 360.0))), 8)
        var all: [DanmakuItem] = []
        for index in 1...segmentCount {
            do {
                let data = try await APIClient.shared.getData(
                    "/x/v2/dm/web/seg.so",
                    query: [
                        "type": "1",
                        "oid": "\(cid)",
                        "pid": "\(max(aid, 0))",
                        "segment_index": "\(index)",
                    ]
                )
                let items = DanmakuDecoder.items(from: data)
                all.append(contentsOf: items)
            } catch {
                if index == 1 { break }
            }
        }
        // 去重后保留可渲染弹幕
        var seen = Set<Int64>()
        return all.filter { item in
            item.isRenderable && !item.content.isEmpty && seen.insert(item.id).inserted
        }
    }
}

extension BiliService {
    /// 发送弹幕（/x/v2/dm/post）
    func sendDanmaku(
        bvid: String,
        cid: Int,
        message: String,
        progress: Double,
        mode: Int = 1,
        colorHex: String = "#FFFFFF",
        fontSize: Int = 25
    ) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录后发送弹幕") }
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failure("弹幕内容不能为空") }
        guard trimmed.count <= 100 else { return .failure("弹幕最多 100 个字符") }
        guard cid > 0, !bvid.isEmpty else { return .failure("缺少视频信息") }

        let cleaned = colorHex.replacingOccurrences(of: "#", with: "")
        let colorValue = Int(cleaned, radix: 16) ?? 0xFFFFFF
        let progressMS = max(0, Int(progress * 1000))
        let rnd = Int(Date().timeIntervalSince1970 * 1_000_000)
        let form: [String: String] = [
            "type": "1",
            "oid": "\(cid)",
            "msg": trimmed,
            "mode": "\(mode)",
            "bvid": bvid,
            "progress": "\(progressMS)",
            "color": "\(colorValue)",
            "fontsize": "\(fontSize)",
            "pool": "0",
            "rnd": "\(rnd)",
        ]
        do {
            let response = try await APIClient.shared.postForm("/x/v2/dm/post", form: form)
            return response.code == 0 ? .success("弹幕已发送") : .failure(response.message ?? "发送失败")
        } catch {
            return .failure("网络错误，请稍后重试")
        }
    }
}

// MARK: - 同步屏蔽词（/x/dm/filter/user 三端点，对齐 PiliPlus）

struct DanmakuFilterRule: Identifiable, Codable, Hashable {
    let id: Int
    /// 0 关键词、1 正则、2 用户（filter 为 midHash 的 CRC32 hex）
    let type: Int
    let filter: String
}

struct DanmakuFilterPage {
    let rules: [DanmakuFilterRule]
    let message: String
    let success: Bool
}

private struct DanmakuFilterPayload: Decodable {
    let rule: [DanmakuFilterRule]?
    let toast: String?
    let valid: Int?
}

extension BiliService {
    /// 拉取账号云端屏蔽规则
    func danmakuFilterRules() async -> DanmakuFilterPage {
        guard CredentialStore.current != nil else {
            return DanmakuFilterPage(rules: [], message: "请先登录后同步屏蔽词", success: false)
        }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/dm/filter/user",
                as: DanmakuFilterPayload.self
            )
            guard envelope.code == 0, let data = envelope.data else {
                return DanmakuFilterPage(rules: [], message: envelope.message ?? "拉取失败", success: false)
            }
            let rules = data.rule ?? []
            return DanmakuFilterPage(rules: rules, message: data.toast ?? "", success: true)
        } catch {
            return DanmakuFilterPage(rules: [], message: "同步失败，请稍后重试", success: false)
        }
    }

    /// 新增云端屏蔽规则；type=2 时 filter 保存为 midHash 的 CRC32 hex
    func addDanmakuFilterRule(type: Int, filter: String) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录后同步屏蔽词") }
        let trimmed = filter.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failure("规则内容不能为空") }
        let value = type == 2 ? DanmakuCRC32.hex(trimmed) : trimmed
        do {
            let response = try await APIClient.shared.postForm(
                "/x/dm/filter/user/add",
                form: ["type": "\(type)", "filter": value]
            )
            return response.code == 0 ? .success("已添加") : .failure(response.message ?? "添加失败")
        } catch {
            return .failure("网络错误，请稍后重试")
        }
    }

    /// 按 id 删除云端屏蔽规则
    func deleteDanmakuFilterRules(ids: [Int]) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录后同步屏蔽词") }
        guard !ids.isEmpty else { return .success("无需删除") }
        do {
            let response = try await APIClient.shared.postForm(
                "/x/dm/filter/user/del",
                form: ["ids": ids.map(String.init).joined(separator: ",")]
            )
            return response.code == 0 ? .success("已删除") : .failure(response.message ?? "删除失败")
        } catch {
            return .failure("网络错误，请稍后重试")
        }
    }
}
