import Foundation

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
