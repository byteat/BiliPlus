import Foundation

// MARK: - App 推荐流（app.bilibili.com/x/v2/feed/index）

/// App 推荐返回的条目：只解码用到的字段，其余忽略。
struct AppFeedResponse: Decodable {
    let items: [AppFeedItem]?
}

/// 宽松 JSON 值：`ad_info` 等字段在不同卡片上可能是对象、字符串或 null，统一接住避免整页解码失败。
enum JSONValue: Decodable {
    case string(String), number(Double), bool(Bool), object([String: JSONValue]), array([JSONValue]), null

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([String: JSONValue].self) { self = .object(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else { self = .null }
    }
}

struct AppFeedItem: Decodable {
    struct PlayerArgs: Decodable {
        let aid: Int?
        let cid: Int?
        let duration: Int?
    }
    struct Args: Decodable {
        let upId: Int?
        let upName: String?
        let tid: Int?
        let tname: String?
        let aid: Int?

        private enum CodingKeys: String, CodingKey {
            case upId = "up_id"
            case upName = "up_name"
            case tid, tname, aid
        }
    }
    let cardGoto: String?
    let goto: String?
    let bvid: String?
    let cover: String?
    let title: String?
    let canPlay: Int?
    let adInfo: JSONValue?
    let playerArgs: PlayerArgs?
    let args: Args?
    let coverLeftText1: String?
    let coverLeftText2: String?
    let param: String?
    let uri: String?

    private enum CodingKeys: String, CodingKey {
        case cardGoto = "card_goto"
        case goto, bvid, cover, title, param, uri
        case canPlay = "can_play"
        case adInfo = "ad_info"
        case playerArgs = "player_args"
        case args
        case coverLeftText1 = "cover_left_text_1"
        case coverLeftText2 = "cover_left_text_2"
    }
}

/// av 号 → BV 号（B 站公开的混淆规则，与 PiliPlus `IdUtils.av2bv` 等价实现）。
enum BvId {
    static func fromAid(_ aid: Int) -> String {
        let table = Array("FcwAPNKTMug3GV5Lj7EJnHpWsx4tb8haYeviqBz6rkCy12mUSDQX9RdoZf")
        let xorCode: Int64 = 23442827791579
        let maxAid: Int64 = 1 << 51
        let base: Int64 = 58
        var bytes = Array("BV1000000000")
        var tmp = (maxAid | Int64(aid)) ^ xorCode
        var i = bytes.count - 1
        while tmp > 0, i >= 0 {
            bytes[i] = table[Int(tmp % base)]
            tmp /= base
            i -= 1
        }
        bytes.swapAt(3, 9)
        bytes.swapAt(4, 7)
        return String(bytes)
    }

    /// 播放量/弹幕数文案（如「17.2万」「1.3亿」「636」）→ 整数
    static func parseCount(_ text: String?) -> Int {
        guard let raw = text?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return 0 }
        var multiplier = 1.0
        var number = raw
        if raw.hasSuffix("亿") { multiplier = 100_000_000; number = String(raw.dropLast()) }
        else if raw.hasSuffix("万") { multiplier = 10_000; number = String(raw.dropLast()) }
        guard let value = Double(number) else { return 0 }
        return Int((value * multiplier).rounded())
    }
}

/// 一次推荐请求的结果：区分「接口失败」与「真实返回」，失败时不拿热门冒充。
struct RecommendOutcome {
    let videos: [Video]
    let failed: Bool
    let message: String?
    let source: String
}

extension BiliService {
    /// 首页推荐统一入口：按设置里的推荐来源分发到 App 或 Web 接口，并打印实际来源日志。
    func recommendedOutcome(page: Int) async -> RecommendOutcome {
        let source = SettingsStore.shared.recommendSource == "web" ? "web" : "app"
        let started = Date()
        let outcome = source == "web" ? await recommendedWeb(page: page) : await recommendedApp(page: page)
        let elapsed = String(format: "%.2f", Date().timeIntervalSince(started))
        let signedIn = CredentialStore.current != nil
        let firstTitle = outcome.videos.first?.title.prefix(24) ?? ""
        if outcome.failed {
            NSLog("%@", "[Recommend] source=\(source) page=\(page) signedIn=\(signedIn) failed=true items=\(outcome.videos.count) message=\(outcome.message ?? "") elapsed=\(elapsed)s")
        } else {
            NSLog("%@", "[Recommend] source=\(source) page=\(page) signedIn=\(signedIn) failed=false items=\(outcome.videos.count) first=\(firstTitle) elapsed=\(elapsed)s")
        }
        return outcome
    }

    /// App 推荐：`GET https://app.bilibili.com/x/v2/feed/index`（Android 端参数与请求头）。
    /// 过滤广告与不可播放卡片，av 卡归一化为 `Video`；接口失败返回 failed，不回退热门。
    func recommendedApp(page: Int) async -> RecommendOutcome {
        let idx = max(0, (page - 1) * 20)
        let signedIn = CredentialStore.current != nil
        let query: [String: String] = [
            "build": "8430300",
            "c_locale": "zh_CN",
            "channel": "master",
            "column": "2",
            "device": "phone",
            "device_name": "android",
            "device_type": "0",
            "disable_rcmd": "0",
            "flush": "8",
            "fnval": "976",
            "fnver": "0",
            "force_host": "2",
            "fourk": "1",
            // 登录态关闭新用户引导，让 App 推荐走账号个性化流；未登录保持冷启动引导
            "guidance": signedIn ? "0" : "1",
            "https_url_req": "1",
            "idx": "\(idx)",
            "mobi_app": "android_i",
            "network": "wifi",
            "platform": "android",
            "player_net": "1",
            "pull": idx == 0 ? "true" : "false",
            "qn": "32",
            "recsys_mode": "0",
            "s_locale": "zh_CN",
            "splash_id": "",
            "statistics": "{\"appId\":1,\"platform\":3,\"version\":\"8.43.0\",\"abtest\":\"\"}",
            "voice_balance": "0",
        ]
        let fp = String(repeating: "1", count: 64)
        let headers: [String: String] = [
            "buvid": APIClient.deviceBuvid,
            "fp_local": fp,
            "fp_remote": fp,
            "session_id": "11111111",
            "env": "prod",
            "app-key": "android_hd",
            "User-Agent": "Mozilla/5.0 BiliDroid/8.43.0 (bbcallen@gmail.com) os/android model/android mobi_app/android build/8430300 channel/master innerVer/8430300 osVer/15 network/2",
            "x-bili-trace-id": "11111111111111111111111111111111:1111111111111111:0:0",
            "bili-http-engine": "cronet",
            "x-bili-aurora-eid": "",
            "x-bili-aurora-zone": "",
        ]
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/v2/feed/index",
                query: query,
                host: "https://app.bilibili.com",
                signed: false,
                bootstrapDevice: true,
                referer: "https://www.bilibili.com/",
                origin: "https://www.bilibili.com",
                extraHeaders: headers,
                as: AppFeedResponse.self
            )
            guard envelope.code == 0, let items = envelope.data?.items else {
                return RecommendOutcome(videos: [], failed: true, message: "App 推荐接口返回 code=\(envelope.code) \(envelope.message ?? "")", source: "app")
            }
            let videos = items.compactMap(Self.video(fromAppFeedItem:))
            guard !videos.isEmpty else {
                return RecommendOutcome(videos: [], failed: true, message: "App 推荐接口返回 \(items.count) 条，其中没有可播放的视频卡", source: "app")
            }
            return RecommendOutcome(videos: videos, failed: false, message: nil, source: "app")
        } catch {
            return RecommendOutcome(videos: [], failed: true, message: "App 推荐请求失败：\(error.localizedDescription)", source: "app")
        }
    }

    /// Web 推荐：`/x/web-interface/wbi/index/top/feed/rcmd`（WBI 签名）。
    func recommendedWeb(page: Int) async -> RecommendOutcome {
        let fresh = max(0, (page - 1) * 20)
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/wbi/index/top/feed/rcmd",
                query: [
                    "ps": "20",
                    "fresh_type": "4",
                    "feed_version": "V8",
                    "fresh_idx": "\(fresh)",
                    "fresh_idx_1h": "\(fresh)",
                    "fetch_row": "1",
                    "homepage_ver": "1",
                ],
                signed: true,
                as: RecommendList.self
            )
            guard envelope.code == 0, let items = envelope.data?.item, !items.isEmpty else {
                return RecommendOutcome(videos: [], failed: true, message: "Web 推荐接口返回 code=\(envelope.code) \(envelope.message ?? "")", source: "web")
            }
            return RecommendOutcome(videos: items, failed: false, message: nil, source: "web")
        } catch {
            return RecommendOutcome(videos: [], failed: true, message: "Web 推荐请求失败：\(error.localizedDescription)", source: "web")
        }
    }

    /// App 卡片 → Video：只保留 `card_goto == "av"`、可播放、非广告的卡片。
    static func video(fromAppFeedItem item: AppFeedItem) -> Video? {
        guard item.cardGoto == "av" || item.goto == "av" else { return nil }
        guard item.canPlay == 1 else { return nil }
        if let ad = item.adInfo, case .null = ad {} else if item.adInfo != nil { return nil }
        let aid = item.playerArgs?.aid ?? item.args?.aid ?? Int(item.param ?? "") ?? 0
        guard aid > 0 else { return nil }
        let bvid = (item.bvid?.isEmpty == false) ? item.bvid! : BvId.fromAid(aid)
        let cover = (item.cover ?? "").replacingOccurrences(of: "http://", with: "https://")
        let title = (item.title ?? "未命名视频").strippingBiliHTML
        return Video(
            bvid: bvid,
            aid: aid,
            cid: item.playerArgs?.cid ?? 0,
            title: title,
            coverURL: cover,
            description: "",
            duration: item.playerArgs?.duration ?? 0,
            publishedAt: nil,
            uploader: Uploader(id: item.args?.upId ?? 0, name: item.args?.upName ?? "未命名 UP"),
            stats: VideoStats(view: BvId.parseCount(item.coverLeftText1), danmaku: BvId.parseCount(item.coverLeftText2)),
            pages: [],
            tname: item.args?.tname ?? "",
            tid: item.args?.tid ?? 0
        )
    }
}
