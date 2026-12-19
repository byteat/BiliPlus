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
