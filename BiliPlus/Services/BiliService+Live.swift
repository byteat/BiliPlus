import Foundation

struct LiveRoomItem: Identifiable, Hashable {
    let id: Int          // room_id
    let uid: Int
    let title: String
    let uname: String
    let coverURL: String
    let faceURL: String
    let areaName: String
    let watchedText: String
}

struct LivePlayInfo {
    let roomID: Int
    let url: URL
}

/// 直播间真实详情（`/xlive/web-room/v1/index/getInfoByRoom`）
struct LiveRoomDetail {
    let roomID: Int
    let uid: Int
    let title: String
    let uname: String
    let faceURL: String
    let coverURL: String
    let areaName: String
    let online: Int
    let watchedText: String
    let liveStatus: Int
}

private struct LiveRoomInfoPayload: Decodable {
    let roomID: Int?
    let uid: Int?
    let title: String?
    let keyframe: String?
    let userCover: String?
    let areaName: String?
    let parentAreaName: String?
    let online: Int?
    let liveStatus: Int?
    private enum CodingKeys: String, CodingKey {
        case uid, title, keyframe, online
        case roomID = "room_id"
        case userCover = "user_cover"
        case areaName = "area_name"
        case parentAreaName = "parent_area_name"
        case liveStatus = "live_status"
    }
}

private struct LiveListPayload: Decodable {
    struct Item: Decodable {
        struct WatchedShow: Decodable {
            let textLarge: String?
            private enum CodingKeys: String, CodingKey { case textLarge = "text_large" }
        }
        let roomID: Int?
        let uid: Int?
        let uname: String?
        let face: String?
        let cover: String?
        let title: String?
        let areaName: String?
        let online: Int?
        let watchedShow: WatchedShow?
        private enum CodingKeys: String, CodingKey {
            case uid, uname, face, cover, title, online
            case roomID = "roomid"
            case areaName = "area_v2_name"
            case watchedShow = "watched_show"
        }
    }
    struct Module: Decodable {
        let list: [Item]?
    }
    let roomList: [Module]?
    let recommendRoomList: [Item]?
    private enum CodingKeys: String, CodingKey {
        case roomList = "room_list"
        case recommendRoomList = "recommend_room_list"
    }
}

private struct LivePlayInfoPayload: Decodable {
    struct PlayURLInfo: Decodable {
        struct PlayURL: Decodable {
            struct Stream: Decodable {
                struct Format: Decodable {
                    struct Codec: Decodable {
                        struct URLInfo: Decodable {
                            let host: String?
                            let extra: String?
                        }
                        let codecName: String?
                        let baseURL: String?
                        let urlInfo: [URLInfo]?
                        private enum CodingKeys: String, CodingKey {
                            case codecName = "codec_name"
                            case baseURL = "base_url"
                            case urlInfo = "url_info"
                        }
                    }
                    let formatName: String?
                    let codec: [Codec]?
                    private enum CodingKeys: String, CodingKey {
                        case formatName = "format_name"
                        case codec
                    }
                }
                let protocolName: String?
                let format: [Format]?
                private enum CodingKeys: String, CodingKey {
                    case protocolName = "protocol_name"
                    case format
                }
            }
            let stream: [Stream]?
        }
        let playurl: PlayURL?
    }
    let roomID: Int?
    let liveStatus: Int?
    let playurlInfo: PlayURLInfo?
    private enum CodingKeys: String, CodingKey {
        case roomID = "room_id"
        case liveStatus = "live_status"
        case playurlInfo = "playurl_info"
    }
}

extension BiliService {
    /// 直播推荐列表
    func liveRecommendations(page: Int = 1) async -> [LiveRoomItem] {
        await liveRecommendationsOutcome(page: page).rooms
    }

    /// 直播推荐列表（带失败标记与日志，供列表错误态/分页使用）
    func liveRecommendationsOutcome(page: Int = 1) async -> (rooms: [LiveRoomItem], failed: Bool) {
        do {
            // `/xlive/web-interface/v1/second/getList` 匿名访问会返回 -352 风控；
            // 改用官网直播首页同款 `/xlive/web-interface/v1/index/getList`（匿名 code=0，支持 page 分页）。
            let envelope = try await APIClient.shared.envelope(
                "/xlive/web-interface/v1/index/getList",
                query: [
                    "platform": "web",
                    "page": "\(max(1, page))",
                ],
                host: "https://api.live.bilibili.com",
                referer: "https://live.bilibili.com/",
                as: LiveListPayload.self
            )
            let moduleLists = envelope.data?.roomList ?? []
            let rawList = moduleLists.flatMap { $0.list ?? [] }
            let recommend = page == 1 ? (envelope.data?.recommendRoomList ?? []) : []
            NSLog("%@", "[Live] index/getList page=\(page) code=\(envelope.code) message=\(envelope.message ?? "") modules=\(moduleLists.count) rooms=\(rawList.count) recommend=\(recommend.count)")
            guard envelope.code == 0 else { return ([], true) }
            var seen = Set<Int>()
            let rooms = (recommend + rawList).compactMap { item -> LiveRoomItem? in
                guard let roomID = item.roomID, roomID > 0 else { return nil }
                guard seen.insert(roomID).inserted else { return nil }
                let watched: String
                if let text = item.watchedShow?.textLarge, !text.isEmpty {
                    watched = text
                } else if let online = item.online, online > 0 {
                    watched = "\(online) 人看过"
                } else {
                    watched = ""
                }
                return LiveRoomItem(
                    id: roomID,
                    uid: item.uid ?? 0,
                    title: item.title ?? "直播间",
                    uname: item.uname ?? "主播",
                    coverURL: item.cover ?? "",
                    faceURL: item.face ?? "",
                    areaName: item.areaName ?? "直播",
                    watchedText: watched
                )
            }
            return (rooms, false)
        } catch {
            NSLog("%@", "[Live] getList page=\(page) error=\(error.localizedDescription)")
            return ([], true)
        }
    }

    /// 直播间真实详情：主播昵称/头像、标题、封面、分区、人气、开播状态
    func liveRoomDetail(roomID: Int) async -> LiveRoomDetail? {
        guard roomID > 0 else { return nil }
        do {
            // `/xlive/web-room/v1/index/getInfoByRoom` 匿名返回 -352 风控；改用公开的 `/room/v1/Room/get_info`
            // 拿标题/封面/人气/开播状态，再通过公开名片的 `/x/web-interface/card` 补主播昵称与头像。
            let envelope = try await APIClient.shared.envelope(
                "/room/v1/Room/get_info",
                query: ["room_id": "\(roomID)"],
                host: "https://api.live.bilibili.com",
                referer: "https://live.bilibili.com/\(roomID)",
                as: LiveRoomInfoPayload.self
            )
            guard envelope.code == 0, let info = envelope.data else {
                NSLog("%@", "[Live] Room/get_info room=\(roomID) code=\(envelope.code) message=\(envelope.message ?? "")")
                return nil
            }
            let uid = info.uid ?? 0
            var uname = ""
            var face = ""
            if uid > 0, let card = await userCard(mid: uid) {
                uname = card.name
                face = card.face
            }
            let cover = (info.keyframe?.isEmpty == false ? info.keyframe : nil)
                ?? (info.userCover?.isEmpty == false ? info.userCover : nil) ?? ""
            let area = [info.parentAreaName, info.areaName].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            let detail = LiveRoomDetail(
                roomID: info.roomID ?? roomID,
                uid: uid,
                title: info.title ?? "",
                uname: uname,
                faceURL: face,
                coverURL: cover,
                areaName: area.isEmpty ? "直播" : area,
                online: info.online ?? 0,
                watchedText: (info.online ?? 0) > 0 ? "\(info.online ?? 0) 人气" : "",
                liveStatus: info.liveStatus ?? 0
            )
            NSLog("%@", "[Live] Room/get_info room=\(roomID) code=0 title=\(detail.title.prefix(30)) uname=\(detail.uname) online=\(detail.online) liveStatus=\(detail.liveStatus)")
            return detail
        } catch {
            NSLog("%@", "[Live] Room/get_info room=\(roomID) error=\(error.localizedDescription)")
            return nil
        }
    }

    /// 直播间播放地址：优先取 HLS（AVPlayer 原生支持），FLV 无法直接播放。
    func livePlayInfo(roomID: Int) async -> LivePlayInfo? {
        do {
            let envelope = try await APIClient.shared.envelope(
                "/xlive/web-room/v2/index/getRoomPlayInfo",
                query: [
                    "room_id": "\(roomID)",
                    "protocol": "0,1",
                    "format": "0,1,2",
                    "codec": "0,1",
                    "qn": "10000",
                    "platform": "web",
                    "ptype": "8",
                    "dolby": "5",
                    "panorama": "1",
                    "web_location": "444.8",
                ],
                host: "https://api.live.bilibili.com",
                as: LivePlayInfoPayload.self
            )
            guard envelope.code == 0, let streams = envelope.data?.playurlInfo?.playurl?.stream else {
                NSLog("%@", "[Live] getRoomPlayInfo room=\(roomID) code=\(envelope.code) message=\(envelope.message ?? "") liveStatus=\(envelope.data?.liveStatus ?? -1) hasPlayurl=\(envelope.data?.playurlInfo?.playurl != nil)")
                return nil
            }
            let protocols = streams.compactMap(\.protocolName).joined(separator: ",")
            NSLog("%@", "[Live] getRoomPlayInfo room=\(roomID) code=0 liveStatus=\(envelope.data?.liveStatus ?? -1) protocols=[\(protocols)]")
            let hlsStreams = streams.filter { $0.protocolName == "http_hls" }
            let orderedStreams = hlsStreams + streams.filter { $0.protocolName != "http_hls" }
            var candidates: [LivePlayInfo] = []
            for stream in orderedStreams {
                // 同一协议下遍历所有 format / codec / urlInfo，而不是只看第一个 format
                let formats = (stream.format ?? []).sorted { lhs, rhs in
                    let a = lhs.formatName ?? ""
                    let b = rhs.formatName ?? ""
                    let rank: (String) -> Int = { $0.contains("ts") ? 0 : ($0.contains("fmp4") ? 1 : 2) }
                    return rank(a) < rank(b)
                }
                for format in formats {
                    let codecs = format.codec ?? []
                    let ordered = codecs.filter { $0.codecName == "avc" } + codecs.filter { $0.codecName != "avc" }
                    for codec in ordered {
                        for info in (codec.urlInfo ?? []) {
                            guard let baseURL = codec.baseURL, let host = info.host, !host.isEmpty, !baseURL.isEmpty else { continue }
                            let combined = host + baseURL + (info.extra ?? "")
                            if let url = URL(string: combined), url.scheme?.hasPrefix("http") == true {
                                NSLog("%@", "[Live] playURL room=\(roomID) protocol=\(stream.protocolName ?? "") format=\(format.formatName ?? "") codec=\(codec.codecName ?? "") host=\(host)")
                                candidates.append(LivePlayInfo(roomID: roomID, url: url))
                            }
                        }
                    }
                }
            }
            if let first = candidates.first {
                NSLog("%@", "[Live] playURL room=\(roomID) candidates=\(candidates.count) picked=\(first.url.host ?? "")")
                return first
            }
            NSLog("%@", "[Live] playURL room=\(roomID) no usable url")
            return nil
        } catch {
            NSLog("%@", "[Live] getRoomPlayInfo room=\(roomID) error=\(error.localizedDescription)")
            return nil
        }
    }
}

struct LiveChatMessage: Identifiable, Hashable {
    let id: String
    let author: String
    let text: String
    let timeText: String
    let isMine: Bool
}

private struct LiveHistoryPayload: Decodable {
    struct Item: Decodable {
        let text: String?
        let uid: Int?
        let nickname: String?
        let timeline: String?
    }
    let room: [Item]?
}

extension BiliService {
    /// 直播间最近聊天记录（HTTP 轮询）
    func liveChatHistory(roomID: Int) async -> [LiveChatMessage] {
        guard roomID > 0 else { return [] }
        do {
            let envelope = try await APIClient.shared.envelope(
                "/xlive/web-room/v1/dM/gethistory",
                query: ["roomid": "\(roomID)", "room_type": "0"],
                host: "https://api.live.bilibili.com",
                as: LiveHistoryPayload.self
            )
            guard envelope.code == 0, let list = envelope.data?.room else { return [] }
            return list.compactMap { item in
                guard let text = item.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return nil
                }
                let time: String
                if let timeline = item.timeline, timeline.count >= 8 {
                    time = String(timeline.suffix(8))
                } else {
                    time = ""
                }
                let author = item.nickname?.isEmpty == false ? item.nickname! : "观众"
                return LiveChatMessage(
                    id: "\(item.uid ?? 0)-\(item.timeline ?? "")-\(text)",
                    author: author,
                    text: text,
                    timeText: time,
                    isMine: false
                )
            }
        } catch {
            return []
        }
    }
}
