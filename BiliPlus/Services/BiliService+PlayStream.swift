import Foundation

/// PGC 常规 upos 镜像顺序（实测 AVFoundation 远端 loadTracks / 渐进 mp4 在 08c 最快，cos、ali 次之；mirrorhw 会 302 到不可用 PCDN）
private let pgcMirrorHosts = ["upos-sz-mirror08c.bilivideo.com", "upos-sz-mirrorcos.bilivideo.com", "upos-sz-mirrorali.bilivideo.com"]

struct PlayQuality: Identifiable, Hashable {
    let qn: Int
    let label: String
    /// 该清晰度是否需要大会员（来自 support_formats.superscript，或 UGC 会员档 qn≥112）
    var requiresVip: Bool = false
    var id: Int { qn }
}

struct DashVideoTrack: Hashable {
    let qn: Int
    let url: URL
    let codecid: Int
    let codecs: String
    let width: Int
    let height: Int
    let bandwidth: Int
    let frameRate: Int
    var fallbackURLs: [URL] = []
}

struct DashAudioTrack: Hashable {
    let id: Int
    let url: URL
    let codecs: String
    let bandwidth: Int
    var fallbackURLs: [URL] = []
}

struct PlayStream {
    let muxedURL: URL?
    let videoTracks: [DashVideoTrack]
    let audioTracks: [DashAudioTrack]
    let qualities: [PlayQuality]
    let duration: Double

    func bestVideoTrack(preferring qn: Int, codecPreference: Int = 0) -> DashVideoTrack? {
        guard !videoTracks.isEmpty else { return nil }
        let filtered = videoTracks.filter { $0.qn <= qn }
        let pool = filtered.isEmpty ? videoTracks : filtered
        guard let bestQuality = pool.map(\.qn).max() else { return nil }
        let sameQuality = pool.filter { $0.qn == bestQuality }
        return sameQuality.sorted { lhs, rhs in
            let lp = Self.codecPriority(lhs.codecid, preference: codecPreference)
            let rp = Self.codecPriority(rhs.codecid, preference: codecPreference)
            if lp != rp { return lp < rp }
            return lhs.bandwidth > rhs.bandwidth
        }.first
    }

    /// 候选视频轨排序：优先用户偏好的编码（默认 H.264/AVC，模拟器与旧设备兼容性最好），同编码内按画质从高到低，
    /// 再按带宽。播放器逐条尝试合成，主轨慢/不可用时回落到下一条 AVC 轨。
    func rankedVideoTracks(preferring qn: Int, codecPreference: Int = 0) -> [DashVideoTrack] {
        guard !videoTracks.isEmpty else { return [] }
        let filtered = videoTracks.filter { $0.qn <= qn }
        let pool = filtered.isEmpty ? videoTracks : filtered
        return pool.sorted { lhs, rhs in
            let lp = Self.codecPriority(lhs.codecid, preference: codecPreference)
            let rp = Self.codecPriority(rhs.codecid, preference: codecPreference)
            if lp != rp { return lp < rp }
            if lhs.qn != rhs.qn { return lhs.qn > rhs.qn }
            return lhs.bandwidth > rhs.bandwidth
        }
    }

    func audioTrack(preference: String = "highest") -> DashAudioTrack? {
        guard !audioTracks.isEmpty else { return nil }
        switch preference {
        case "64":
            if let track = audioTracks.first(where: { $0.id == 30216 }) { return track }
        case "132":
            if let track = audioTracks.first(where: { $0.id == 30232 }) { return track }
        case "192":
            if let track = audioTracks.first(where: { $0.id == 30280 }) { return track }
        default:
            break
        }
        return audioTracks.max { $0.bandwidth < $1.bandwidth }
    }

    private static func codecPriority(_ codecid: Int, preference: Int) -> Int {
        if preference != 0 {
            return codecid == preference ? 0 : (codecid == 7 ? 1 : 2)
        }
        switch codecid {
        case 7: return 0   // H.264 / AVC：兼容性最好
        case 12: return 1  // HEVC
        case 13: return 2  // AV1
        default: return 3
        }
    }
}

// MARK: - 响应模型

private struct WbiPlayURLData: Decodable {
    struct Dash: Decodable {
        struct Video: Decodable {
            let id: Int?
            let baseUrl: String?
            let backupUrl: [String]?
            let bandwidth: Int?
            let codecs: String?
            let codecid: Int?
            let width: Int?
            let height: Int?
            let frameRate: Int?

            private enum CodingKeys: String, CodingKey {
                case id, bandwidth, codecs, codecid, width, height
                case baseUrl
                case baseUrlSnake = "base_url"
                case backupUrl = "backup_url"
                case frameRate
                case frameRateSnake = "frame_rate"
            }

            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                id = try? c.decodeIfPresent(Int.self, forKey: .id)
                baseUrl = (try? c.decodeIfPresent(String.self, forKey: .baseUrl))
                    ?? (try? c.decodeIfPresent(String.self, forKey: .baseUrlSnake))
                backupUrl = try? c.decodeIfPresent([String].self, forKey: .backupUrl)
                bandwidth = try? c.decodeIfPresent(Int.self, forKey: .bandwidth)
                codecs = try? c.decodeIfPresent(String.self, forKey: .codecs)
                codecid = try? c.decodeIfPresent(Int.self, forKey: .codecid)
                width = try? c.decodeIfPresent(Int.self, forKey: .width)
                height = try? c.decodeIfPresent(Int.self, forKey: .height)
                frameRate = (try? c.decodeIfPresent(Int.self, forKey: .frameRate))
                    ?? (try? c.decodeIfPresent(Int.self, forKey: .frameRateSnake))
            }
        }

        struct Audio: Decodable {
            let id: Int?
            let baseUrl: String?
            let backupUrl: [String]?
            let bandwidth: Int?
            let codecs: String?

            private enum CodingKeys: String, CodingKey {
                case id, bandwidth, codecs
                case baseUrl
                case baseUrlSnake = "base_url"
                case backupUrl = "backup_url"
            }

            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                id = try? c.decodeIfPresent(Int.self, forKey: .id)
                baseUrl = (try? c.decodeIfPresent(String.self, forKey: .baseUrl))
                    ?? (try? c.decodeIfPresent(String.self, forKey: .baseUrlSnake))
                backupUrl = try? c.decodeIfPresent([String].self, forKey: .backupUrl)
                bandwidth = try? c.decodeIfPresent(Int.self, forKey: .bandwidth)
                codecs = try? c.decodeIfPresent(String.self, forKey: .codecs)
            }
        }

        let duration: Double?
        let video: [Video]?
        let audio: [Audio]?
    }

    struct Durl: Decodable {
        let url: String?
        let backupUrl: [String]?
        private enum CodingKeys: String, CodingKey {
            case url
            case backupUrl = "backup_url"
        }
    }

    struct Format: Decodable {
        let quality: Int?
        let newDescription: String?
        let displayDesc: String?
        let superscript: String?
        private enum CodingKeys: String, CodingKey {
            case quality
            case newDescription = "new_description"
            case displayDesc = "display_desc"
            case superscript
        }
    }

    let quality: Int?
    let timelength: Double?
    let dash: Dash?
    let durl: [Durl]?
    let supportFormats: [Format]?
    /// PGC 未登录/非大会员访问会员集时：is_preview=1、error_code=-10403、无 DASH 轨道，仅返回试看 durl
    let isPreview: Int?
    let errorCode: Int?
    let message: String?
    let hasPaid: Bool?
    let acceptQuality: [Int]?
    private enum CodingKeys: String, CodingKey {
        case quality, timelength, dash, durl, message
        case supportFormats = "support_formats"
        case isPreview = "is_preview"
        case errorCode = "error_code"
        case hasPaid = "has_paid"
        case acceptQuality = "accept_quality"
    }
}

/// PGC 播放失败原因：用于区分「需要大会员」与「暂无可播地址」，播放器据此显示明确文案而不是加载超时。
enum PGCFailure: Error {
    case needVip
    case unavailable(String)

    var message: String {
        switch self {
        case .needVip:
            return "该集需要大会员，当前账号无法播放"
        case .unavailable(let detail):
            return detail.isEmpty ? "该集暂无可用的播放地址" : detail
        }
    }
}

/// `/pgc/player/web/v2/playurl` 与 `/pgc/player/web/playurl` 都把内容放在顶层 `result`（不是 `data`）
private struct PGCPlayV2Envelope: Decodable {
    struct Result: Decodable {
        let videoInfo: WbiPlayURLData?
        private enum CodingKeys: String, CodingKey { case videoInfo = "video_info" }
    }
    let code: Int?
    let message: String?
    let result: Result?
}

private struct PGCPlayV1Envelope: Decodable {
    let code: Int?
    let message: String?
    let result: WbiPlayURLData?
}

extension BiliService {
    /// 获取 DASH 音视频轨与可用清晰度（WBI 签名），失败时回退到合流 MP4。
    func playStream(for video: Video, cid: Int?, preferredQuality: Int = 80) async -> PlayStream? {
        var targetCID = cid ?? video.cid
        if targetCID <= 0, !video.bvid.isEmpty,
           let detail = await self.video(bvid: video.bvid) {
            targetCID = detail.cid > 0 ? detail.cid : (detail.pages.first?.cid ?? 0)
        }
        guard targetCID > 0 else { return nil }

        var query: [String: String] = [
            "cid": "\(targetCID)",
            "qn": "120",
            "fnval": "4048",
            "fnver": "0",
            "fourk": "1",
            "try_look": "1",
        ]
        if !video.bvid.isEmpty {
            query["bvid"] = video.bvid
        } else if video.aid > 0 {
            query["avid"] = "\(video.aid)"
        }

        // 线路 1：WBI 签名 playurl（画质最全）
        if let envelope = try? await APIClient.shared.envelope(
            "/x/player/wbi/playurl",
            query: query,
            signed: true,
            as: WbiPlayURLData.self
        ), envelope.code == 0, let data = envelope.data {
            if let stream = makeStream(from: data) {
                return stream
            }
        }

        // 线路 2：不签名 playurl（WBI 签名失败时兜底）
        var plainQuery = query
        plainQuery["platform"] = "html5"
        plainQuery.removeValue(forKey: "fnval")
        if let envelope = try? await APIClient.shared.envelope(
            "/x/player/playurl",
            query: plainQuery,
            signed: false,
            as: WbiPlayURLData.self
        ), envelope.code == 0, let data = envelope.data {
            if let stream = makeStream(from: data) {
                return stream
            }
        }

        // 回退到合流 MP4
        if let muxed = await muxedPlayURL(for: video, cid: targetCID) {
            return PlayStream(
                muxedURL: muxed,
                videoTracks: [],
                audioTracks: [],
                qualities: [
                    PlayQuality(qn: 64, label: "720P"),
                    PlayQuality(qn: 32, label: "480P"),
                    PlayQuality(qn: 16, label: "360P"),
                ],
                duration: Double(video.duration)
            )
        }
        return nil
    }

    /// 从 baseUrl 与 backupUrl 中挑选更可靠的播放地址：
    /// 优先常规 CDN 域名/端口；带 4483 端口的 P2P 边缘节点（mountaintoys.cn）在本机代理网络下会被直接断开，
    /// 仅在没有任何常规候选时才退回使用。
    private static func orderedPlaybackURLs(base: String?, backups: [String]?, preferMirrors: Bool = false) -> [URL] {
        let candidates = ([base] + (backups ?? [])).compactMap { $0 }.compactMap { resolvedHTTPSURL($0) }
        var seen = Set<String>()
        let unique = candidates.filter { seen.insert($0.absoluteString).inserted }
        let badHosts = ["mountaintoys.cn", "mcdn.bilivideo.cn", "yirujs.com"]
        // PGC 等接口返回的 PCDN 边缘节点（mountaintoys:4483）与 upos-sz-mirrorhw* 会 302 到 yirujs 系 PCDN，
        // 在本机网络下不可用；同一 path+query 换到常规 upos 镜像即可正常 206 返回（已用 curl 验证）。
        let mirrorHosts = pgcMirrorHosts
        func mirrors(_ url: URL) -> [URL] {
            guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
            return mirrorHosts.compactMap { host in
                var copy = comps
                copy.host = host
                copy.port = nil
                return copy.url
            }
        }
        var result: [URL] = []
        var resultSeen = Set<String>()
        func append(_ url: URL) {
            if resultSeen.insert(url.absoluteString).inserted { result.append(url) }
        }
        for url in unique {
            let host = url.host ?? ""
            let isBad = url.port == 4483 || url.port == 8082 || badHosts.contains(where: { host.contains($0) })
            if isBad {
                // PCDN 路径（/v1/resource/upgcxcode/… 或 edge.mountaintoys:4483）换到 upos 镜像也会 403，
                // 直接跳过，使用同响应的常规 upos 备用地址（backupUrl）或对常规 upos 地址做镜像替换
                continue
            } else if preferMirrors, host.contains("bilivideo.com") {
                // PGC：upos-sz-mirrorhw* 会 302 到不可用的 yirujs PCDN，优先用常规镜像
                mirrors(url).forEach(append)
                append(url)
            } else {
                append(url)
                if host.contains("bilivideo.com") { mirrors(url).forEach(append) }
            }
        }
        return result
    }

    private func makeStream(from data: WbiPlayURLData, preferMirrors: Bool = false) -> PlayStream? {
        let videos: [DashVideoTrack] = (data.dash?.video ?? []).compactMap { item in
            let urls = Self.orderedPlaybackURLs(base: item.baseUrl, backups: item.backupUrl, preferMirrors: preferMirrors)
            guard let url = urls.first else { return nil }
            return DashVideoTrack(
                qn: item.id ?? 0,
                url: url,
                codecid: item.codecid ?? 0,
                codecs: item.codecs ?? "",
                width: item.width ?? 0,
                height: item.height ?? 0,
                bandwidth: item.bandwidth ?? 0,
                frameRate: item.frameRate ?? 0,
                fallbackURLs: Array(urls.dropFirst())
            )
        }
        let audios: [DashAudioTrack] = (data.dash?.audio ?? []).compactMap { item in
            let urls = Self.orderedPlaybackURLs(base: item.baseUrl, backups: item.backupUrl, preferMirrors: preferMirrors)
            guard let url = urls.first else { return nil }
            return DashAudioTrack(
                id: item.id ?? 0,
                url: url,
                codecs: item.codecs ?? "",
                bandwidth: item.bandwidth ?? 0,
                fallbackURLs: Array(urls.dropFirst())
            )
        }

        var seen = Set<Int>()
        var qualities: [PlayQuality] = []
        for format in data.supportFormats ?? [] {
            guard let qn = format.quality, seen.insert(qn).inserted else { continue }
            let label = (format.newDescription?.isEmpty == false ? format.newDescription! : nil)
                ?? (format.displayDesc?.isEmpty == false ? format.displayDesc! : nil)
                ?? Self.qualityLabel(qn)
            let superscript = format.superscript ?? ""
            let requiresVip = superscript.contains("大会员") || qn >= 112
            qualities.append(PlayQuality(qn: qn, label: label, requiresVip: requiresVip))
        }
        if qualities.isEmpty {
            for qn in Set(videos.map(\.qn)).sorted(by: >) {
                qualities.append(PlayQuality(qn: qn, label: Self.qualityLabel(qn), requiresVip: qn >= 112))
            }
        }
        qualities.sort { $0.qn > $1.qn }

        let muxed: URL?
        if preferMirrors {
            // PGC 的 durl 可能是 PCDN 边缘节点（mountaintoys:4483）或 302 到 yirujs，换 upos 镜像也 403，直接视为不可用
            muxed = (data.durl ?? []).compactMap { $0.url }.compactMap {
                Self.orderedPlaybackURLs(base: $0, backups: nil, preferMirrors: true).first
            }.first
        } else {
            muxed = (data.durl ?? []).compactMap { $0.url.flatMap(Self.resolvedHTTPSURL) }.first
        }
        let duration = data.dash?.duration ?? ((data.timelength ?? 0) / 1000.0)
        guard !videos.isEmpty || muxed != nil else { return nil }

        // CDN：自定义 > 手动选择 > 自动测速最快线路 > B 站默认线路
        let preferredHost = CDNService.preferredHost(settings: .shared)
        let rehost: (URL) -> URL = { url in
            guard let hostOnly = preferredHost, !hostOnly.isEmpty,
                  var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
            // PiliPlus 同款：Akamai 线路 URL 自带签名（hdnts），替换 host 会 403，保留原 URL。
            if hostOnly.contains("akamaized.net") { return url }
            if URL(string: "https://" + hostOnly) != nil {
                components.host = hostOnly
                components.scheme = "https"
                return components.url ?? url
            }
            return url
        }

        return PlayStream(
            muxedURL: muxed.map(rehost),
            videoTracks: videos.map {
                DashVideoTrack(qn: $0.qn, url: rehost($0.url), codecid: $0.codecid,
                               codecs: $0.codecs, width: $0.width, height: $0.height,
                               bandwidth: $0.bandwidth, frameRate: $0.frameRate)
            },
            audioTracks: audios.map {
                DashAudioTrack(id: $0.id, url: rehost($0.url), codecs: $0.codecs, bandwidth: $0.bandwidth)
            },
            qualities: qualities,
            duration: duration
        )
    }

    /// 把 PGC 合流 mp4 的单个 durl 转成可用播放地址：
    /// - durl 落在 PCDN（mountaintoys:4483 等）时，`/upgcxcode/…mp4` 路径换到常规 upos 镜像可直接 206 返回（curl 实测 video/mp4），
    ///   与 DASH 分轨的 `/v1/resource/upgcxcode` 不同，后者换镜像会 403；
    /// - 同时保留 durl 的 backup_url（estghw/mirrorhw 等）与原始常规地址作为兜底。
    private static func muxedPlaybackURLs(base: String?, backups: [String]?) -> [URL] {
        var result: [URL] = []
        var seen = Set<String>()
        func append(_ url: URL) {
            if seen.insert(url.absoluteString).inserted { result.append(url) }
        }
        func mirror(_ url: URL) {
            guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false), comps.path.hasPrefix("/upgcxcode/") else { return }
            for host in pgcMirrorHosts {
                var copy = comps
                copy.host = host
                copy.port = nil
                if let u = copy.url { append(u) }
            }
        }
        // mirrorhw* 系节点会 302 到 yirujs PCDN 或在模拟器上 TLS 握手失败（实测 upos-sz-mirrorhwo1 TLS 错误），
        // 与 mountaintoys/mcdn 一样只做镜像替换，不把原地址放进候选。
        let badHosts = ["mountaintoys.cn", "mcdn.bilivideo.cn", "yirujs.com", "mirrorhw"]
        func consider(_ raw: String?) {
            guard let raw, let url = resolvedHTTPSURL(raw) else { return }
            let host = url.host ?? ""
            let isBad = url.port == 4483 || url.port == 8082 || badHosts.contains(where: { host.contains($0) })
            if isBad {
                mirror(url)
            } else if host.contains("bilivideo.com") {
                // upos/estghw 等节点统一先试常规镜像（08c/cos/ali 实测均可 206 返回 mp4），原地址排后兜底
                mirror(url)
                append(url)
            } else {
                append(url)
            }
        }
        consider(base)
        (backups ?? []).forEach { consider($0) }
        return result
    }

    /// PGC 合流 MP4 优先线路：同一 ep 以 fnval=1 再请求一次 playurl，取单段 durl（完整 progressive mp4）。
    /// 可直接 AVPlayerItem(url:) 播放，绕过 AVURLAsset.loadTracks 的远端解析（慢网络下视频轨可达 36s+）。
    /// 会员试看集（is_preview=1 / error_code=-10403）或多段 durl 返回 nil，由 DASH 路径给出会员提示或继续回退。
    func pgcMuxedURL(episodeID: Int, seasonID: Int, cid: Int?, bvid: String) async -> URL? {
        guard episodeID > 0 else { return nil }
        var query: [String: String] = [
            "ep_id": "\(episodeID)",
            "season_id": "\(seasonID)",
            "qn": "64",
            "fnval": "1",
            "fnver": "0",
            "fourk": "1",
            "try_look": "1",
        ]
        if let cid, cid > 0 { query["cid"] = "\(cid)" }
        if !bvid.isEmpty { query["bvid"] = bvid }
        let referer = "https://www.bilibili.com/bangumi/play/ep\(episodeID)"
        do {
            let data = try await APIClient.shared.getData(
                "/pgc/player/web/v2/playurl",
                query: query,
                signed: true,
                referer: referer
            )
            let envelope = try JSONDecoder().decode(PGCPlayV2Envelope.self, from: data)
            guard envelope.code == 0, let videoInfo = envelope.result?.videoInfo else {
                NSLog("%@", "[PGCPlay] muxed ep=\(episodeID) code=\(envelope.code ?? -1) message=\(envelope.message ?? "") videoInfo=\(envelope.result?.videoInfo != nil)")
                return nil
            }
            let preview = videoInfo.isPreview == 1 || (videoInfo.errorCode ?? 0) == -10403
            let durls = videoInfo.durl ?? []
            var urls: [URL] = []
            if !preview, durls.count == 1 {
                urls = Self.muxedPlaybackURLs(base: durls.first?.url, backups: durls.first?.backupUrl)
            }
            NSLog("%@", "[PGCPlay] muxed ep=\(episodeID) fnval=1 qn=64 code=0 quality=\(videoInfo.quality ?? -1) durl=\(durls.count) isPreview=\(videoInfo.isPreview ?? -1) errorCode=\(videoInfo.errorCode ?? 0) hosts=\(urls.map { $0.host ?? "" }) picked=\(urls.first?.host ?? "nil")")
            return urls.first
        } catch {
            NSLog("%@", "[PGCPlay] muxed ep=\(episodeID) error=\(error.localizedDescription)")
            return nil
        }
    }

    /// 番剧/影视播放地址（PGC v2，result.video_info 中是 DASH）。
    /// 返回 Result：会员集（is_preview=1 / error_code=-10403）或无可播地址时返回明确失败原因，
    /// 不再把试看 PCDN durl 当有效合流地址交给播放器（否则 AVPlayer 报「错误的URL」后被误显示为加载超时）。
    func pgcPlayStream(
        episodeID: Int,
        seasonID: Int,
        cid: Int?,
        bvid: String,
        preferredQuality: Int = 80
    ) async -> Result<PlayStream, PGCFailure> {
        guard episodeID > 0 else { return .failure(.unavailable("剧集信息无效")) }
        var query: [String: String] = [
            "ep_id": "\(episodeID)",
            "season_id": "\(seasonID)",
            "qn": "120",
            "fnval": "4048",
            "fnver": "0",
            "fourk": "1",
            "try_look": "1",
        ]
        if let cid, cid > 0 { query["cid"] = "\(cid)" }
        if !bvid.isEmpty { query["bvid"] = bvid }

        let referer = "https://www.bilibili.com/bangumi/play/ep\(episodeID)"
        var failure: PGCFailure = .unavailable("该集暂无可用的播放地址")

        // 线路 1：v2 接口（顶层 result.video_info）
        do {
            let data = try await APIClient.shared.getData(
                "/pgc/player/web/v2/playurl",
                query: query,
                signed: true,
                referer: referer
            )
            let envelope = try JSONDecoder().decode(PGCPlayV2Envelope.self, from: data)
            if envelope.code == 0, let videoInfo = envelope.result?.videoInfo {
                let preview = videoInfo.isPreview == 1
                let errCode = videoInfo.errorCode ?? 0
                let dashVideos = videoInfo.dash?.video?.count ?? 0
                let dashAudios = videoInfo.dash?.audio?.count ?? 0
                let durlCount = videoInfo.durl?.count ?? 0
                let fieldSummary = "isPreview=\(videoInfo.isPreview ?? -1) errorCode=\(errCode) hasPaid=\(String(describing: videoInfo.hasPaid)) quality=\(videoInfo.quality ?? -1) accept=\(videoInfo.acceptQuality ?? []) dashV=\(dashVideos) dashA=\(dashAudios) durl=\(durlCount) message=\(videoInfo.message ?? "")"
                // 先判会员试看/受限，再决定是否取流：试看片段（is_preview=1 / error_code=-10403）的 durl 形态会随响应漂移，
                // 有时是 PCDN、有时能被镜像改写为可用地址；不论能否取到地址都不得当作完整可播流返回，统一给明确的大会员提示。
                if preview || errCode == -10403 {
                    NSLog("%@", "[PGCPlay] v2 ep=\(episodeID) code=0 result=needVip (rejected before makeStream) \(fieldSummary)")
                    return .failure(.needVip)
                }
                if let stream = makeStream(from: videoInfo, preferMirrors: true) {
                    NSLog("%@", "[PGCPlay] v2 ep=\(episodeID) code=0 qualities=\(stream.qualities.count) tracks=\(stream.videoTracks.count) audio=\(stream.audioTracks.count) muxed=\(stream.muxedURL != nil) \(fieldSummary)")
                    return .success(stream)
                }
                NSLog("%@", "[PGCPlay] v2 ep=\(episodeID) code=0 tracks=0 muxed=nil \(fieldSummary)")
                if errCode != 0 {
                    failure = .unavailable("该集暂不可播放（错误码 \(errCode)）")
                }
            } else {
                NSLog("%@", "[PGCPlay] v2 ep=\(episodeID) code=\(envelope.code ?? -1) message=\(envelope.message ?? "") videoInfo=\(envelope.result?.videoInfo != nil)")
            }
        } catch {
            NSLog("%@", "[PGCPlay] v2 ep=\(episodeID) error=\(error.localizedDescription)")
        }

        // 线路 2：旧版回退接口（顶层 result 即播放数据）
        do {
            let data = try await APIClient.shared.getData(
                "/pgc/player/web/playurl",
                query: query,
                signed: true,
                referer: referer
            )
            let envelope = try JSONDecoder().decode(PGCPlayV1Envelope.self, from: data)
            if envelope.code == 0, let playData = envelope.result {
                let fieldSummary = "isPreview=\(playData.isPreview ?? -1) errorCode=\(playData.errorCode ?? 0) hasPaid=\(String(describing: playData.hasPaid)) dashV=\(playData.dash?.video?.count ?? 0) dashA=\(playData.dash?.audio?.count ?? 0) durl=\(playData.durl?.count ?? 0)"
                // 同 v2：会员试看/受限先于 makeStream 判定，v1 同样只返回试看片段，不静默播放
                if playData.isPreview == 1 || (playData.errorCode ?? 0) == -10403 {
                    NSLog("%@", "[PGCPlay] v1 ep=\(episodeID) code=0 result=needVip (rejected before makeStream) \(fieldSummary)")
                    failure = .needVip
                } else {
                    if let stream = makeStream(from: playData, preferMirrors: true) {
                        NSLog("%@", "[PGCPlay] v1 ep=\(episodeID) code=0 qualities=\(stream.qualities.count) tracks=\(stream.videoTracks.count) audio=\(stream.audioTracks.count) muxed=\(stream.muxedURL != nil) \(fieldSummary)")
                        return .success(stream)
                    }
                    NSLog("%@", "[PGCPlay] v1 ep=\(episodeID) code=0 tracks=0 muxed=nil \(fieldSummary)")
                    if let code = playData.errorCode, code != 0 {
                        failure = .unavailable("该集暂不可播放（错误码 \(code)）")
                    }
                }
            } else {
                NSLog("%@", "[PGCPlay] v1 ep=\(episodeID) code=\(envelope.code ?? -1) message=\(envelope.message ?? "")")
            }
        } catch {
            NSLog("%@", "[PGCPlay] v1 ep=\(episodeID) error=\(error.localizedDescription)")
        }
        NSLog("%@", "[PGCPlay] ep=\(episodeID) result=failure reason=\(failure.message)")
        return .failure(failure)
    }

    private static func qualityLabel(_ qn: Int) -> String {
        switch qn {
        case 6: return "240P"
        case 16: return "360P"
        case 32: return "480P"
        case 64: return "720P"
        case 74: return "720P60"
        case 80: return "1080P"
        case 112: return "1080P+"
        case 116: return "1080P60"
        case 120: return "4K"
        case 125: return "HDR"
        case 126: return "杜比视界"
        case 127: return "8K"
        default: return "\(qn)P"
        }
    }

    private static func resolvedHTTPSURL(_ raw: String) -> URL? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.hasPrefix("//") { text = "https:" + text }
        if text.hasPrefix("http://") {
            text = "https://" + String(text.dropFirst("http://".count))
        }
        return URL(string: text)
    }
}
