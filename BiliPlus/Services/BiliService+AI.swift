import Foundation

private struct AIConclusionData: Decodable {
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

extension BiliService {
    /// 视频 AI 总结（WBI 签名，B 站官方「AI 总结」接口 `/x/web-interface/view/conclusion/get`）
    /// force=true 时忽略设置里的 enableAI 开关（视频卡片长按菜单显式点击时使用）
    func aiConclusion(bvid: String, cid: Int, upMid: Int, force: Bool = false) async -> AIConclusion? {
        guard force || SettingsStore.shared.enableAI, !bvid.isEmpty, cid > 0 else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/view/conclusion/get",
                query: [
                    "bvid": bvid,
                    "cid": "\(cid)",
                    "up_mid": "\(max(upMid, 0))",
                ],
                signed: true,
                as: AIConclusionData.self
            )
            guard envelope.code == 0,
                  let payload = envelope.data,
                  payload.code == 0,
                  let result = payload.modelResult else {
                NSLog("%@", "[AI] conclusion bvid=\(bvid) cid=\(cid) envelopeCode=\(envelope.code) message=\(envelope.message ?? "") payloadCode=\(envelope.data?.code ?? -1)")
                return nil
            }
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
            NSLog("%@", "[AI] conclusion bvid=\(bvid) cid=\(cid) error=\(error.localizedDescription)")
            return nil
        }
    }
}
