import Foundation

private struct AIConclusionPayload: Decodable {
    struct Payload: Decodable {
        struct Part: Decodable {
            let timestamp: Int?
            let content: String?
        }
        struct Outline: Decodable {
            let title: String?
            let partOutline: [Part]?
            private enum CodingKeys: String, CodingKey {
                case title
                case partOutline = "part_outline"
            }
        }
        struct ModelResult: Decodable {
            let summary: String?
            let outline: [Outline]?
        }
        let code: Int?
        let modelResult: ModelResult?
        private enum CodingKeys: String, CodingKey {
            case code
            case modelResult = "model_result"
        }
    }
    let data: Payload?
}

extension BiliService {
    /// 视频 AI 总结（WBI 签名）
    func aiConclusion(bvid: String, cid: Int, upMid: Int) async -> AIConclusion? {
        guard SettingsStore.shared.enableAI, !bvid.isEmpty, cid > 0 else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/view/conclusion/get",
                query: [
                    "bvid": bvid,
                    "cid": "\(cid)",
                    "up_mid": "\(max(upMid, 0))",
                ],
                signed: true,
                as: AIConclusionPayload.self
            )
            guard envelope.code == 0,
                  let payload = envelope.data,
                  payload.code == 0,
                  let result = payload.modelResult else { return nil }
            let summary = (result.summary ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let parts: [AIConclusionPart] = (result.outline ?? []).flatMap { outline in
                (outline.partOutline ?? []).compactMap { part in
                    let content = (part.content ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !content.isEmpty else { return nil }
                    return AIConclusionPart(timestamp: part.timestamp ?? 0, content: content)
                }
            }
            guard !summary.isEmpty || !parts.isEmpty else { return nil }
            return AIConclusion(summary: summary, outline: parts)
        } catch {
            return nil
        }
    }
}
