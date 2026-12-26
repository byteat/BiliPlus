import Foundation

/// 视频看点（高能进度条）：`/x/player/wbi/v2` 的 `data.view_points`，type==2 为看点片段。
struct ViewPoint: Identifiable, Hashable {
    let id: Int
    let from: Double      // 秒
    let to: Double        // 秒
    let content: String
    let imageURL: String?
    let type: Int
}

private struct ViewPointsPayload: Decodable {
    struct Point: Decodable {
        let from: Double?
        let to: Double?
        let content: String?
        let imgUrl: String?
        let type: Int?
        private enum CodingKeys: String, CodingKey {
            case from, to, content, type
            case imgUrl = "img_url"
        }
    }
    let viewPoints: [Point]?
    private enum CodingKeys: String, CodingKey { case viewPoints = "view_points" }
}

extension BiliService {
    /// 获取视频看点：`/x/player/wbi/v2`（WBI 签名），只保留 type==2 的看点片段。
    /// from/to 单位按接口实际值：B 站 view_points 的 from/to 为秒（Double）。
    /// 按 cid 缓存，切分 P 重新获取；失败静默返回空并打日志。
    @MainActor
    func viewPoints(bvid: String, cid: Int, aid: Int = 0) async -> [ViewPoint] {
        guard cid > 0 else { return [] }
        let cacheKey = "\(cid)"
        if let cached = Self.viewPointsCache[cacheKey] {
            NSLog("%@", "[ViewPoint] cache hit cid=\(cid) count=\(cached.count)")
            return cached
        }
        var query: [String: String] = ["cid": "\(cid)"]
        if !bvid.isEmpty { query["bvid"] = bvid }
        else if aid > 0 { query["aid"] = "\(aid)" }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/player/wbi/v2",
                query: query,
                signed: true,
                as: ViewPointsPayload.self
            )
            guard envelope.code == 0, let points = envelope.data?.viewPoints else {
                NSLog("%@", "[ViewPoint] cid=\(cid) code=\(envelope.code) failed=true")
                return []
            }
            let result = points.compactMap { p -> ViewPoint? in
                guard p.type == 2, let from = p.from, let to = p.to, to > from else { return nil }
                return ViewPoint(
                    id: Int(from * 1000),
                    from: from,
                    to: to,
                    content: p.content ?? "看点",
                    imageURL: p.imgUrl,
                    type: p.type ?? 2
                )
            }
            Self.viewPointsCache[cacheKey] = result
            NSLog("%@", "[ViewPoint] cid=\(cid) loaded raw=\(points.count) keep=\(result.count)")
            return result
        } catch {
            NSLog("%@", "[ViewPoint] cid=\(cid) error=\(error.localizedDescription)")
            return []
        }
    }

    #if DEBUG
    /// 仅供 UI 预览/测试注入（XCUITest 用启动参数注入 mock 看点验证渲染，不写入真实数据缓存）
    static func injectViewPointsForTesting(_ points: [ViewPoint], cid: Int) {
        viewPointsCache["\(cid)"] = points
    }
    #endif

    @MainActor private static var viewPointsCache: [String: [ViewPoint]] = [:]
}
