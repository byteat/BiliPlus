import Foundation

struct QRLoginSession {
    let url: String
    let key: String
}

enum QRLoginResult {
    case waiting
    case scanned
    case succeeded(cookie: String)
    case expired
    case failed(String)
}

struct FavoritePage {
    let title: String
    let videos: [Video]
    let hasMore: Bool
    let total: Int
}

/// 收藏夹首条媒体封面的内存缓存（按 media_id，成功才写入；同 media_id 不重复请求）。
/// 仅在主线程访问（BiliService 为 @MainActor）。
@MainActor
private final class FavoriteFolderCoverCache {
    static let shared = FavoriteFolderCoverCache()
    private var covers: [Int: String] = [:]

    func cachedCover(for mediaID: Int) -> String? {
        guard let cover = covers[mediaID], !cover.isEmpty else { return nil }
        return cover
    }

    func store(_ cover: String, for mediaID: Int) {
        guard !cover.isEmpty else { return }
        covers[mediaID] = cover
    }
}

/// 历史记录游标分页的一页结果
struct HistoryPage {
    let entries: [HistoryEntry]
    let max: Int
    let viewAt: Int
    let hasMore: Bool
}

/// 稍后再看分页的一页结果
struct WatchLaterPage {
    let videos: [Video]
    let hasMore: Bool
    let total: Int
    var failed: Bool = false
}

/// 收藏夹内视频排序方式（对应 `/x/v3/fav/resource/list` 的 order 参数）
enum FavOrder: String, CaseIterable, Identifiable {
    case mtime
    case view
    case pubtime

    var id: String { rawValue }
    var title: String {
        switch self {
        case .mtime: return "最近收藏"
        case .view: return "最多播放"
        case .pubtime: return "最近投稿"
        }
    }
}

/// 收藏视频在收藏夹之间的移动 / 复制
enum FavTransferMode {
    case move
    case copy

    var title: String { self == .move ? "移动" : "复制" }
}

// MARK: - 响应模型

private struct QRGenerateData: Decodable {
    let url: String?
    let qrcodeKey: String?
    private enum CodingKeys: String, CodingKey {
        case url
        case qrcodeKey = "qrcode_key"
    }
}

private struct QRPollData: Decodable {
    let url: String?
    let code: Int?
    let message: String?
}

private struct NavProfileData: Decodable {
    struct LevelInfo: Decodable {
        let currentLevel: Int?
        let currentExp: Int?
        let nextExp: Int?
        private enum CodingKeys: String, CodingKey {
            case currentLevel = "current_level"
            case currentExp = "current_exp"
            case nextExp = "next_exp"
        }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            currentLevel = (try? c.decodeIfPresent(Int.self, forKey: .currentLevel)) ?? 0
            currentExp = (try? c.decodeIfPresent(Int.self, forKey: .currentExp)) ?? 0
            // LV6 的 next_exp 是字符串 "--"，按数值解析失败时置空（展示为 exp/exp 满进度）
            if let value = try? c.decodeIfPresent(Int.self, forKey: .nextExp) {
                nextExp = value
            } else if let text = try? c.decodeIfPresent(String.self, forKey: .nextExp) {
                nextExp = Int(text)
            } else {
                nextExp = nil
            }
        }
    }
    struct Vip: Decodable {
        let status: Int?
        let type: Int?
    }
    let isLogin: Bool?
    let mid: Int?
    let uname: String?
    let face: String?
    let money: Double?
    let levelInfo: LevelInfo?
    let vipStatus: Int?
    let vipType: Int?
    let vip: Vip?
    private enum CodingKeys: String, CodingKey {
        case isLogin, mid, uname, face, money, vipStatus, vipType, vip
        case levelInfo = "level_info"
    }
}

private struct RelationData: Decodable {
    let follower: Int?
    let following: Int?
}

private struct WatchLaterData: Decodable {
    struct Item: Decodable {
        struct Owner: Decodable {
            let mid: Int?
            let name: String?
            let face: String?
        }
        struct Stat: Decodable {
            let view: Int?
            let danmaku: Int?
        }
        let bvid: String?
        let aid: Int?
        let cid: Int?
        let title: String?
        let pic: String?
        let duration: Int?
        let progress: Int?
        let pubdate: Int?
        let owner: Owner?
        let stat: Stat?
    }
    let list: [Item]?
    let count: Int?
}

private struct FavFoldersData: Decodable {
    struct Item: Decodable {
        let id: Int?
        let title: String?
        let mediaCount: Int?
        let cover: String?
        private enum CodingKeys: String, CodingKey {
            case id, title, cover
            case mediaCount = "media_count"
        }
    }
    let list: [Item]?
}

private struct FavResourceData: Decodable {
    struct Info: Decodable {
        let title: String?
        let mediaCount: Int?
        private enum CodingKeys: String, CodingKey {
            case title
            case mediaCount = "media_count"
        }
    }
    struct Media: Decodable {
        struct Upper: Decodable { let name: String? }
        struct CountInfo: Decodable {
            let play: Int?
            let danmaku: Int?
        }
        let id: Int?
        let bvid: String?
        let title: String?
        let cover: String?
        let duration: Int?
        let upper: Upper?
        let cntInfo: CountInfo?
        private enum CodingKeys: String, CodingKey {
            case id, bvid, title, cover, duration, upper
            case cntInfo = "cnt_info"
        }
    }
    let info: Info?
    let medias: [Media]?
    let hasMore: Bool?
    private enum CodingKeys: String, CodingKey {
        case info, medias
        case hasMore = "has_more"
    }
}

private struct HistoryData: Decodable {
    struct Item: Decodable {
        /// 历史游标接口把 bvid / cid / oid 放在嵌套的 history 对象里
        struct Ref: Decodable {
            let oid: Int?
            let bvid: String?
            let cid: Int?
            let business: String?
        }
        let title: String?
        let cover: String?
        let bvid: String?
        let aid: Int?
        let cid: Int?
        let progress: Int?
        let duration: Int?
        let viewAt: Int?
        let authorName: String?
        let authorMid: Int?
        let authorFace: String?
        let history: Ref?
        private enum CodingKeys: String, CodingKey {
            case title, cover, bvid, aid, cid, progress, duration, history
            case viewAt = "view_at"
            case authorName = "author_name"
            case authorMid = "author_mid"
            case authorFace = "author_face"
        }
    }
    struct Cursor: Decodable {
        let max: Int?
        let viewAt: Int?
        let business: String?
        let ps: Int?
        private enum CodingKeys: String, CodingKey {
            case max, business, ps
            case viewAt = "view_at"
        }
    }
    let list: [Item]?
    let cursor: Cursor?
}

// MARK: - 扫码登录

private struct SMSLoginData: Decodable {
    let url: String?
    let code: Int?
    let message: String?
    let refreshToken: String?
    private enum CodingKeys: String, CodingKey {
        case url, code, message
        case refreshToken = "refresh_token"
    }
}

extension BiliService {
    /// 发送短信登录验证码（真实接口 `/x/passport-login/web/sms/send`；B 站可能要求极验/图形验证，失败时原样返回服务端提示）
    func sendSMSLoginCode(tel: String, cid: Int = 86) async -> ActionResult {
        let phone = tel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard phone.count == 11, phone.allSatisfy({ $0.isNumber }) else {
            return .failure("请输入 11 位手机号")
        }
        do {
            let (data, _) = try await APIClient.shared.postGuestFormData(
                "/x/passport-login/web/sms/send",
                form: ["cid": "\(cid)", "tel": phone, "source": "main-fe-header"]
            )
            let envelope = try JSONDecoder().decode(APIEnvelope<ActionResponse>.self, from: data)
            if envelope.code == 0 {
                return .success("验证码已发送")
            }
            return .failure(envelope.message ?? "发送失败（\(envelope.code)）")
        } catch {
            return .failure("网络错误，请稍后重试")
        }
    }

    /// 短信验证码登录（真实接口 `/x/passport-login/web/login/sms`），成功时从响应头/跳转 URL 提取登录 Cookie
    func smsLogin(tel: String, code: String, cid: Int = 86) async -> QRLoginResult {
        let phone = tel.trimmingCharacters(in: .whitespacesAndNewlines)
        let smsCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard phone.count == 11, phone.allSatisfy({ $0.isNumber }) else {
            return .failed("请输入 11 位手机号")
        }
        guard !smsCode.isEmpty else { return .failed("请输入短信验证码") }
        do {
            let (data, http) = try await APIClient.shared.postGuestFormData(
                "/x/passport-login/web/login/sms",
                form: [
                    "cid": "\(cid)",
                    "tel": phone,
                    "code": smsCode,
                    "source": "main-fe-header",
                    "go_url": "https://www.bilibili.com",
                ]
            )
            let envelope = try JSONDecoder().decode(APIEnvelope<SMSLoginData>.self, from: data)
            guard envelope.code == 0 else {
                return .failed(envelope.message ?? "登录失败（\(envelope.code)）")
            }
            let cookie = Self.extractLoginCookie(response: http, redirectURL: envelope.data?.url)
            if !cookie.isEmpty { return .succeeded(cookie: cookie) }
            let detail = envelope.data?.message ?? envelope.data?.url ?? "登录成功但未获取到凭证"
            return .failed(detail)
        } catch {
            return .failed("网络错误，请稍后重试")
        }
    }

    func qrLoginGenerate() async -> QRLoginSession? {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/passport-login/web/qrcode/generate",
                query: ["source": "main-fe-header"],
                host: "https://passport.bilibili.com",
                bootstrapDevice: false,
                as: QRGenerateData.self
            )
            guard envelope.code == 0,
                  let data = envelope.data,
                  let url = data.url,
                  let key = data.qrcodeKey,
                  !key.isEmpty
            else { return nil }
            return QRLoginSession(url: url, key: key)
        } catch {
            return nil
        }
    }

    func qrLoginPoll(key: String) async -> QRLoginResult {
        do {
            let (envelope, http) = try await APIClient.shared.envelopeWithResponse(
                "/x/passport-login/web/qrcode/poll",
                query: ["qrcode_key": key, "source": "main-fe-header"],
                host: "https://passport.bilibili.com",
                bootstrapDevice: false,
                as: QRPollData.self
            )
            guard envelope.code == 0, let data = envelope.data else {
                return .failed(envelope.message ?? "登录状态查询失败")
            }
            switch data.code ?? -1 {
            case 0:
                let cookie = Self.extractLoginCookie(response: http, redirectURL: data.url)
                return cookie.isEmpty ? .failed("登录成功但未获取到凭证") : .succeeded(cookie: cookie)
            case 86101:
                return .waiting
            case 86090:
                return .scanned
            case 86038:
                return .expired
            default:
                return .failed(data.message ?? "登录失败")
            }
        } catch {
            return .failed("网络错误，请稍后重试")
        }
    }

    private static func extractLoginCookie(response: HTTPURLResponse, redirectURL: String?) -> String {
        let wanted: [String] = ["SESSDATA", "bili_jct", "DedeUserID", "DedeUserID__ckMd5", "sid"]
        var values: [String: String] = [:]

        var fields: [String: String] = [:]
        for (key, value) in response.allHeaderFields {
            if let key = key as? String, let value = value as? String {
                fields[key] = value
            }
        }
        let url = response.url ?? URL(string: "https://passport.bilibili.com")!
        for cookie in HTTPCookie.cookies(withResponseHeaderFields: fields, for: url) {
            if wanted.contains(cookie.name) {
                values[cookie.name] = cookie.value
            }
        }

        if values["SESSDATA"] == nil,
           let redirectURL,
           let components = URLComponents(string: redirectURL),
           let items = components.queryItems {
            for item in items where wanted.contains(item.name) {
                values[item.name] = item.value ?? ""
            }
        }

        return wanted.compactMap { name in
            guard let value = values[name], !value.isEmpty else { return nil }
            return "\(name)=\(value)"
        }.joined(separator: "; ")
    }
}

// MARK: - 账号资料 / 历史 / 稍后再看 / 收藏

extension BiliService {
    func fetchProfile() async -> AccountProfile? {
        guard let credential = CredentialStore.current else { return nil }
        var mid = credential.mid
        var name = credential.name
        var avatar = ""
        var level = 0
        var coins = 0
        var exp = 0
        var nextExp = 0
        var isVip = false

        do {
            let nav = try await APIClient.shared.envelope(
                "/x/web-interface/nav",
                as: NavProfileData.self
            )
            if let data = nav.data {
                if let id = data.mid, id > 0 { mid = id }
                if let uname = data.uname, !uname.isEmpty { name = uname }
                avatar = data.face ?? ""
                level = data.levelInfo?.currentLevel ?? 0
                coins = Int(data.money ?? 0)
                exp = data.levelInfo?.currentExp ?? 0
                nextExp = data.levelInfo?.nextExp ?? 0
                // 只认生效状态：nav 的 vipStatus / vip.status 为 1 才是大会员；
                // vipType 仅表示套餐类型（过期/非会员账号也可能非 0），不能单独据此显示「大会员」
                isVip = (data.vipStatus ?? 0) == 1 || (data.vip?.status ?? 0) == 1
                NSLog("%@", "[Account] nav mid=\(mid) level=\(level) exp=\(exp)/\(nextExp) vipStatus=\(data.vipStatus ?? -1) vipType=\(data.vipType ?? -1) isVip=\(isVip)")
            }
        } catch {
            // 保留凭证里的基础信息
            NSLog("%@", "[Account] nav error=\(error.localizedDescription)")
        }

        var followers = 0
        var following = 0
        if mid > 0 {
            do {
                let relation = try await APIClient.shared.envelope(
                    "/x/relation/stat",
                    query: ["vmid": "\(mid)"],
                    as: RelationData.self
                )
                followers = relation.data?.follower ?? 0
                following = relation.data?.following ?? 0
            } catch {
                // ignore
            }
        }

        if name.isEmpty { name = "B 站用户" }
        return AccountProfile(
            mid: mid,
            name: name,
            avatar: avatar,
            level: level,
            coins: coins,
            followers: followers,
            following: following,
            exp: exp,
            nextExp: nextExp,
            isVip: isVip
        )
    }

    /// 稍后再看分页（真实接口 `/x/v2/history/toview/web`，支持关键词 `key` 与分页 `pn/ps`）。
    func watchLaterPage(page: Int = 1, keyword: String = "", pageSize: Int = 20) async -> WatchLaterPage {
        guard CredentialStore.current != nil else {
            return WatchLaterPage(videos: [], hasMore: false, total: 0, failed: true)
        }
        let current = max(1, page)
        let query: [String: String] = [
            "pn": "\(current)",
            "ps": "\(pageSize)",
            "key": keyword,
            "viewed": "0",
            "asc": "false",
            "need_split": "true",
            "web_location": "333.881",
        ]
        var envelope: APIEnvelope<WatchLaterData>?
        var lastFailure = "unknown"
        // 保留签名接口失败回退未签名接口；仅在两次都失败、非 0 code 或解码失败时标 failed，
        // 取消（CancellationError）同样按失败返回 failed=true，绝不伪装成「空列表成功」。
        for signed in [true, false] {
            if Task.isCancelled {
                NSLog("%@", "[WatchLater] cancelled page=\(current)")
                return WatchLaterPage(videos: [], hasMore: false, total: 0, failed: true)
            }
            do {
                let candidate = try await APIClient.shared.envelope(
                    "/x/v2/history/toview/web",
                    query: query,
                    signed: signed,
                    as: WatchLaterData.self
                )
                if candidate.code == 0 {
                    envelope = candidate
                    break
                }
                lastFailure = "signed=\(signed) code=\(candidate.code) message=\(candidate.message ?? "")"
            } catch {
                if Task.isCancelled || error is CancellationError {
                    NSLog("%@", "[WatchLater] cancelled page=\(current)")
                    return WatchLaterPage(videos: [], hasMore: false, total: 0, failed: true)
                }
                lastFailure = "signed=\(signed) error=\(error.localizedDescription)"
            }
        }
        guard let data = envelope?.data, let list = data.list else {
            NSLog("%@", "[WatchLater] page=\(current) failed: \(lastFailure)")
            return WatchLaterPage(videos: [], hasMore: false, total: 0, failed: true)
        }
        let videos = list.compactMap { item -> Video? in
            guard let bvid = item.bvid, !bvid.isEmpty else { return nil }
            return Video(
                bvid: bvid,
                aid: item.aid ?? 0,
                cid: item.cid ?? 0,
                title: (item.title ?? "未命名视频").strippingBiliHTML,
                coverURL: item.pic ?? "",
                duration: item.duration ?? 0,
                publishedAt: item.pubdate.map { Date(timeIntervalSince1970: TimeInterval($0)) },
                uploader: Uploader(
                    id: item.owner?.mid ?? 0,
                    name: item.owner?.name ?? "",
                    face: item.owner?.face ?? ""
                ),
                stats: VideoStats(
                    view: item.stat?.view ?? 0,
                    danmaku: item.stat?.danmaku ?? 0
                )
            )
        }
        let total = max(data.count ?? videos.count, videos.count)
        let hasMore = videos.count >= pageSize && (data.count.map { _ in total > current * pageSize } ?? true)
        return WatchLaterPage(videos: videos, hasMore: hasMore, total: total)
    }

    func watchLaterVideos() async -> [Video] {
        await watchLaterPage().videos
    }

    /// 查询单个视频是否在稍后再看：逐页读取 `/x/v2/history/toview/web`（每页 20 条，最多 100 页 = 2000 条），
    /// 找到即返回 true；确认翻完仍没有返回 false；未登录、接口失败或超过翻页上限返回 nil
    /// （调用方不得当作「不在列表」，WatchLaterStore 对 nil 不做加入/移出，避免重复加入）。
    func watchLaterContains(aid: Int, bvid: String) async -> Bool? {
        guard CredentialStore.current != nil else { return nil }
        guard aid > 0 || !bvid.isEmpty else { return nil }
        let maxPages = 100
        for page in 1...maxPages {
            let result = await watchLaterPage(page: page, keyword: "", pageSize: 20)
            if result.failed { return nil }
            if result.videos.contains(where: { item in
                (aid > 0 && item.aid == aid) || (!bvid.isEmpty && item.bvid == bvid)
            }) {
                return true
            }
            if !result.hasMore { return false }
        }
        NSLog("%@", "[WatchLater] contains unknown: exceeded \(maxPages) pages aid=\(aid) bvid=\(bvid)")
        return nil
    }

    /// 用户收藏夹列表（`/x/v3/fav/folder/created/list-all`；公开收藏夹无需登录即可读取）
    func favoriteFolders(mid: Int) async -> [FavoriteFolder] {
        await favoriteFoldersOutcome(mid: mid).folders
    }

    /// 收藏夹列表（带失败标记与日志）：供收藏夹选择面板区分「加载失败」与「真实为空」
    func favoriteFoldersOutcome(mid: Int) async -> (folders: [FavoriteFolder], failed: Bool) {
        guard mid > 0 else { return ([], true) }
        let started = Date()
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/v3/fav/folder/created/list-all",
                query: ["up_mid": "\(mid)"],
                as: FavFoldersData.self
            )
            let elapsed = Date().timeIntervalSince(started)
            NSLog("%@", String(format: "[FavPicker] api favoriteFolders mid=%d code=%d raw=%d elapsed=%.2fs", mid, envelope.code, envelope.data?.list?.count ?? -1, elapsed))
            guard envelope.code == 0, let list = envelope.data?.list else { return ([], true) }
            let baseFolders = list.compactMap { item -> FavoriteFolder? in
                guard let id = item.id else { return nil }
                return FavoriteFolder(
                    id: id,
                    title: item.title ?? "收藏夹",
                    mediaCount: item.mediaCount ?? 0,
                    coverURL: item.cover ?? ""
                )
            }
            // list-all 实测不返回收藏夹封面：为有内容且封面为空的收藏夹补抓首条媒体封面。
            // 内存缓存命中不发请求；仅在有缺失封面时进入，最多 4 并发、总计最多等待 5 秒。
            let coverIDs = baseFolders.filter { $0.mediaCount > 0 && $0.coverURL.isEmpty }.map(\.id)
            var covers: [Int: String] = [:]
            if !coverIDs.isEmpty {
                let coverStarted = Date()
                covers = await fetchFavoriteFolderCovers(mediaIDs: coverIDs)
                let filled = baseFolders.filter { $0.coverURL.isEmpty && covers[$0.id] != nil }.count
                NSLog("%@", String(format: "[FavPicker] covers mid=%d requested=%d filled=%d elapsed=%.2fs", mid, coverIDs.count, filled, Date().timeIntervalSince(coverStarted)))
            }
            let folders = baseFolders.map { folder -> FavoriteFolder in
                guard folder.coverURL.isEmpty, let cover = covers[folder.id], !cover.isEmpty else { return folder }
                return FavoriteFolder(
                    id: folder.id,
                    title: folder.title,
                    mediaCount: folder.mediaCount,
                    coverURL: cover
                )
            }
            return (folders, false)
        } catch {
            NSLog("%@", "[FavPicker] api favoriteFolders mid=\(mid) error=\(error.localizedDescription)")
            return ([], true)
        }
    }

    // MARK: - 收藏夹封面补抓

    /// 补抓收藏夹封面：先查内存缓存，缺失项整体最多等待 `deadline` 秒，超时先返回已有结果；
    /// 超时后取消仍在途任务，不让列表长时间空等。
    private func fetchFavoriteFolderCovers(
        mediaIDs: [Int],
        maxConcurrent: Int = 4,
        deadline: TimeInterval = 5
    ) async -> [Int: String] {
        var result: [Int: String] = [:]
        var pending: [Int] = []
        for id in mediaIDs {
            if let cached = FavoriteFolderCoverCache.shared.cachedCover(for: id) {
                result[id] = cached
            } else {
                pending.append(id)
            }
        }
        guard !pending.isEmpty else { return result }
        let worker = Task { @MainActor in
            await self.loadFavoriteFolderCovers(pending, maxConcurrent: maxConcurrent)
        }
        let fetched = await withTaskGroup(of: [Int: String].self) { group in
            group.addTask { await worker.value }
            group.addTask {
                try? await Task.sleep(for: .seconds(deadline))
                return [:]
            }
            let first = await group.next() ?? [:]
            group.cancelAll()
            worker.cancel()
            return first
        }
        for (id, cover) in fetched where !cover.isEmpty {
            result[id] = cover
        }
        return result
    }

    /// 有界并发加载：同时最多 `maxConcurrent` 个请求，每完成一个再补下一个。
    /// 成功的封面立即写入内存缓存；失败/空结果不写缓存（下次进入可重试）。
    private func loadFavoriteFolderCovers(_ ids: [Int], maxConcurrent: Int) async -> [Int: String] {
        var result: [Int: String] = [:]
        let limit = max(1, maxConcurrent)
        await withTaskGroup(of: (Int, String?).self) { group in
            var nextIndex = 0
            while nextIndex < min(limit, ids.count) {
                let id = ids[nextIndex]
                nextIndex += 1
                group.addTask { [self] in
                    (id, await self.favoriteFolderFirstCover(mediaID: id))
                }
            }
            while let finished = await group.next() {
                let (id, cover) = finished
                if let cover, !cover.isEmpty {
                    result[id] = cover
                    FavoriteFolderCoverCache.shared.store(cover, for: id)
                }
                if nextIndex < ids.count {
                    let nextID = ids[nextIndex]
                    nextIndex += 1
                    group.addTask { [self] in
                        (nextID, await self.favoriteFolderFirstCover(mediaID: nextID))
                    }
                }
            }
        }
        return result
    }

    /// `/x/v3/fav/resource/list` 第一页第一条（pn=1&ps=1）的 `data.medias[0].cover`。
    /// 返回 nil 表示接口失败、code 非 0、无媒体或封面为空；调用方保留空字符串，不伪造封面。
    private func favoriteFolderFirstCover(mediaID: Int) async -> String? {
        if let cached = FavoriteFolderCoverCache.shared.cachedCover(for: mediaID) { return cached }
        guard !Task.isCancelled else { return nil }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/v3/fav/resource/list",
                query: [
                    "media_id": "\(mediaID)",
                    "pn": "1",
                    "ps": "1",
                    "platform": "web",
                    "order": "mtime",
                    "type": "0",
                    "tid": "0",
                ],
                as: FavResourceData.self
            )
            guard envelope.code == 0 else {
                NSLog("%@", "[FavPicker] cover mediaID=\(mediaID) code=\(envelope.code) message=\(envelope.message ?? "")")
                return nil
            }
            let cover = envelope.data?.medias?.first?.cover?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !cover.isEmpty else {
                NSLog("%@", "[FavPicker] cover mediaID=\(mediaID) empty")
                return nil
            }
            return cover
        } catch {
            NSLog("%@", "[FavPicker] cover mediaID=\(mediaID) error=\(error.localizedDescription)")
            return nil
        }
    }

    func favoriteVideos(
        mediaID: Int,
        page: Int = 1,
        order: FavOrder = .mtime,
        keyword: String = ""
    ) async -> FavoritePage {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/v3/fav/resource/list",
                query: [
                    "media_id": "\(mediaID)",
                    "pn": "\(max(1, page))",
                    "ps": "20",
                    "platform": "web",
                    "order": order.rawValue,
                    "type": "0",
                    "tid": "0",
                    "keyword": keyword,
                ],
                as: FavResourceData.self
            )
            guard envelope.code == 0, let data = envelope.data else {
                return FavoritePage(title: "收藏夹", videos: [], hasMore: false, total: 0)
            }
            let videos = (data.medias ?? []).compactMap { media -> Video? in
                guard let bvid = media.bvid, !bvid.isEmpty else { return nil }
                return Video(
                    bvid: bvid,
                    aid: media.id ?? 0,
                    title: (media.title ?? "已失效视频").strippingBiliHTML,
                    coverURL: media.cover ?? "",
                    duration: media.duration ?? 0,
                    uploader: Uploader(name: media.upper?.name ?? ""),
                    stats: VideoStats(
                        view: media.cntInfo?.play ?? 0,
                        danmaku: media.cntInfo?.danmaku ?? 0
                    )
                )
            }
            return FavoritePage(
                title: data.info?.title ?? "收藏夹",
                videos: videos,
                hasMore: data.hasMore ?? false,
                total: data.info?.mediaCount ?? videos.count
            )
        } catch {
            return FavoritePage(title: "收藏夹", videos: [], hasMore: false, total: 0)
        }
    }

    /// 历史记录游标分页（真实接口 `/x/web-interface/history/cursor`，`max`/`view_at` 来自上一页 cursor）。
    func historyPage(max: Int = 0, viewAt: Int = 0) async -> HistoryPage {
        guard CredentialStore.current != nil else {
            return HistoryPage(entries: [], max: 0, viewAt: 0, hasMore: false)
        }
        let query = [
            "type": "archive",
            "ps": "20",
            "max": "\(max)",
            "view_at": "\(viewAt)",
        ]

        var data: HistoryData?
        do {
            let envelope = try await APIClient.shared.envelope(
                "/x/web-interface/history/cursor",
                query: query,
                signed: true,
                as: HistoryData.self
            )
            NSLog("%@", "[History] cursor signed code=\(envelope.code) list=\(envelope.data?.list?.count ?? -1) message=\(envelope.message ?? "")")
            if envelope.code == 0 { data = envelope.data }
        } catch {
            NSLog("%@", "[History] cursor signed error=\(error.localizedDescription)")
        }
        if data == nil {
            do {
                let envelope = try await APIClient.shared.envelope(
                    "/x/web-interface/history/cursor",
                    query: query,
                    as: HistoryData.self
                )
                NSLog("%@", "[History] cursor plain code=\(envelope.code) list=\(envelope.data?.list?.count ?? -1) message=\(envelope.message ?? "")")
                if envelope.code == 0 { data = envelope.data }
            } catch {
                NSLog("%@", "[History] cursor plain error=\(error.localizedDescription)")
            }
        }
        guard let data, let list = data.list else {
            return HistoryPage(entries: [], max: 0, viewAt: 0, hasMore: false)
        }

        let entries: [HistoryEntry] = list.compactMap { item -> HistoryEntry? in
            let resolvedBVID = (item.bvid?.isEmpty == false) ? item.bvid : item.history?.bvid
            guard let bvid = resolvedBVID, !bvid.isEmpty else { return nil }
            let duration = Swift.max(item.duration ?? 0, 1)
            // B 站历史接口用 progress = -1 表示已看完；映射为满进度，供封面进度条显示满格
            let rawProgress = item.progress ?? 0
            let progress = rawProgress < 0 ? duration : Swift.max(0, Swift.min(rawProgress, duration))
            let video = Video(
                bvid: bvid,
                aid: item.aid ?? item.history?.oid ?? 0,
                cid: item.cid ?? item.history?.cid ?? 0,
                title: (item.title ?? "未命名视频").strippingBiliHTML,
                coverURL: item.cover ?? "",
                duration: duration,
                uploader: Uploader(
                    id: item.authorMid ?? 0,
                    name: item.authorName ?? "",
                    face: item.authorFace ?? ""
                )
            )
            return HistoryEntry(
                id: bvid,
                video: video,
                watchedAt: Date(timeIntervalSince1970: TimeInterval(item.viewAt ?? 0)),
                progress: Double(progress) / Double(duration),
                duration: Double(duration),
                cid: video.cid
            )
        }
        let cursorMax = data.cursor?.max ?? 0
        let cursorViewAt = data.cursor?.viewAt ?? 0
        let hasMore = entries.count >= 20 && (cursorMax != 0 || cursorViewAt != 0)
        NSLog("%@", "[History] parsed entries=\(entries.count) raw=\(list.count) firstBvid=\(list.first?.bvid ?? "-")")
        return HistoryPage(entries: entries, max: cursorMax, viewAt: cursorViewAt, hasMore: hasMore)
    }

    func historyEntries() async -> [HistoryEntry] {
        await historyPage().entries
    }
}


extension BiliService {
    /// 播放进度心跳上报（`/x/v2/history/report`）：登录后把 BiliPlus 的观看进度同步到服务端，
    /// 网页与其他设备即可接续，封面进度条也从服务端历史读到进度。失败静默，不打扰播放。
    /// - Parameters:
    ///   - progress: 已观看秒数（夹在 0...duration）
    func reportHistoryProgress(
        video: Video,
        cid: Int,
        progress: Double,
        seasonID: Int? = nil,
        episodeID: Int? = nil
    ) async {
        guard CredentialStore.current != nil, cid > 0 else { return }
        let duration = max(Double(video.duration), 1)
        let clamped = Int(min(max(progress, 0), duration))
        var form: [String: String] = [
            "aid": String(video.aid),
            "cid": String(cid),
            "progress": String(clamped),
            "platform": "pc",
        ]
        if video.bvid.isEmpty == false { form["bvid"] = video.bvid }
        if let seasonID, let episodeID, seasonID > 0, episodeID > 0 {
            // 番剧/影视按 season/episode 上报，保证服务端归到正片历史
            form["type"] = "4"
            form["sub_type"] = "1"
            form["sid"] = String(seasonID)
            form["epid"] = String(episodeID)
        } else {
            form["type"] = "3"
        }
        do {
            let response = try await APIClient.shared.postForm("/x/v2/history/report", form: form)
            if response.code != 0 {
                NSLog("%@", "[HistoryReport] code=\(response.code) message=\(response.message ?? "")")
            }
        } catch {
            NSLog("%@", "[HistoryReport] error=\(error.localizedDescription)")
        }
    }

    /// 删除单条历史记录
    func deleteHistoryEntry(aid: Int) async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let result = await performAction(
            "/x/v2/history/delete",
            form: ["kind": "2", "rid": "\(aid)"]
        )
        return result.ok ? .success("已删除记录") : result
    }

    /// 清空历史记录
    func clearHistory() async -> ActionResult {
        guard CredentialStore.current != nil else { return .failure("请先登录") }
        let result = await performAction("/x/v2/history/clear", form: [:])
        return result.ok ? .success("已清空历史记录") : result
    }
}

// MARK: - 关注列表（推荐流「已关注 UP 豁免」用）

private struct FollowingMidsPayload: Decodable {
    struct Item: Decodable { let mid: Int? }
    let list: [Item]?
    let total: Int?
}

extension BiliService {
    /// 当前登录账号关注的 UP 主 mid 集合（`/x/relation/followings?type=0&pn=&ps=50&order=desc`），最多翻 maxPages 页。
    /// 仅用于推荐流「已关注 UP 豁免推荐过滤」；匿名未登录或接口失败返回空集合（豁免不生效，其它过滤照常）。
    func followingMids(mid: Int, maxPages: Int = 4) async -> Set<Int> {
        guard mid > 0 else { return [] }
        var result = Set<Int>()
        var page = 1
        while page <= maxPages {
            do {
                let envelope = try await APIClient.shared.envelope(
                    "/x/relation/followings",
                    query: [
                        "vmid": "\(mid)",
                        "pn": "\(page)",
                        "ps": "50",
                        "order": "desc",
                        "order_type": "",
                    ],
                    as: FollowingMidsPayload.self
                )
                guard envelope.code == 0, let list = envelope.data?.list, !list.isEmpty else {
                    NSLog("%@", "[Recommend] followings mid=\(mid) page=\(page) code=\(envelope.code) failed=true")
                    break
                }
                let before = result.count
                for item in list { if let m = item.mid, m > 0 { result.insert(m) } }
                NSLog("%@", "[Recommend] followings mid=\(mid) page=\(page) code=0 items=\(list.count) total=\(envelope.data?.total ?? -1) collected=\(result.count)")
                if result.count == before || list.count < 50 { break }
                page += 1
            } catch {
                NSLog("%@", "[Recommend] followings mid=\(mid) page=\(page) error=\(error.localizedDescription)")
                break
            }
        }
        return result
    }
}
