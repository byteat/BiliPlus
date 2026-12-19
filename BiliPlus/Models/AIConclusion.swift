import Foundation

struct AIConclusionPart: Identifiable, Hashable {
    let id = UUID()
    let timestamp: Int
    let content: String
}

struct AIConclusion: Hashable {
    let summary: String
    let outline: [AIConclusionPart]
}
