import Foundation

struct SubtitleTrack: Identifiable, Hashable {
    let id: String
    let lan: String
    let label: String
    let url: String
    let isAIGenerated: Bool
}

struct SubtitleLine: Identifiable, Hashable {
    let id = UUID()
    let from: Double
    let to: Double
    let text: String

    var timeRange: ClosedRange<Double> { from...to }
}
