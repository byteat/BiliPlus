import Foundation

/// 推荐流过滤规则（首页推荐与详情页相关推荐共用）：
/// 标题关键词、分区关键词（按接口 tname）、时长上下限、播放量下限；
/// 已关注 UP 豁免开启时，关注列表里的 UP 主视频跳过全部过滤。
@MainActor
enum RecommendFilter {
    static func apply(
        _ list: [Video],
        exemptMids: Set<Int> = [],
        logTag: String = "Recommend"
    ) -> [Video] {
        let keywords = split(SettingsStore.shared.recommendTitleKeywords)
        let partitionKeywords = split(SettingsStore.shared.recommendPartitionKeywords)
        let minDuration = SettingsStore.shared.recommendMinDurationSec
        let maxDuration = SettingsStore.shared.recommendMaxDurationSec
        let minViews = SettingsStore.shared.recommendMinViews
        let exemptEnabled = SettingsStore.shared.recommendExemptFollowed
        let mids = exemptEnabled ? exemptMids : []
        guard !keywords.isEmpty || !partitionKeywords.isEmpty || minDuration > 0 || maxDuration > 0 || minViews > 0 else { return list }
        var droppedTitle = 0, droppedPartition = 0, droppedDuration = 0, droppedViews = 0, exempted = 0
        let filtered = list.filter { video in
            if exemptEnabled, mids.contains(video.uploader.id) {
                exempted += 1
                return true
            }
            if keywords.contains(where: { video.title.localizedCaseInsensitiveContains($0) }) {
                droppedTitle += 1
                return false
            }
            if partitionKeywords.contains(where: { video.tname.localizedCaseInsensitiveContains($0) }) {
                droppedPartition += 1
                return false
            }
            if minDuration > 0, video.duration < minDuration {
                droppedDuration += 1
                return false
            }
            if maxDuration > 0, video.duration > maxDuration {
                droppedDuration += 1
                return false
            }
            if minViews > 0, video.stats.view < minViews {
                droppedViews += 1
                return false
            }
            return true
        }
        NSLog("%@", "[\(logTag)] filter in=\(list.count) kept=\(filtered.count) droppedTitle=\(droppedTitle) droppedPartition=\(droppedPartition) droppedDuration=\(droppedDuration) droppedViews=\(droppedViews) exemptEnabled=\(exemptEnabled) followedMids=\(mids.count) exempted=\(exempted)")
        return filtered
    }

    private static func split(_ raw: String) -> [String] {
        raw.split(whereSeparator: { $0 == "," || $0 == "，" || $0 == " " || $0 == "\n" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
