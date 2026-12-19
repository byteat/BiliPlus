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
        let watchedShow: WatchedShow?
        private enum CodingKeys: String, CodingKey {
            case uid, uname, face, cover, title
            case roomID = "roomid"
            case areaName = "area_name"
            case watchedShow = "watched_show"
        }
    }
    let list: [Item]?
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
        do {
            let envelope = try await APIClient.shared.envelope(
                "/xlive/web-interface/v1/second/getList",
                query: [
                    "platform": "web",
                    "parent_area_id": "0",
                    "area_id": "0",
                    "sort_type": "",
                    "page": "\(max(1, page))",
                ],
                host: "https://api.live.bilibili.com",
                as: LiveListPayload.self
            )
            guard envelope.code == 0, let list = envelope.data?.list else { return [] }
            return list.compactMap { item in
                guard let roomID = item.roomID, roomID > 0 else { return nil }
                return LiveRoomItem(
                    id: roomID,
                    uid: item.uid ?? 0,
                    title: item.title ?? "直播间",
                    uname: item.uname ?? "主播",
                    coverURL: item.cover ?? "",
                    faceURL: item.face ?? "",
                    areaName: item.areaName ?? "直播",
                    watchedText: item.watchedShow?.textLarge ?? ""
                )
            }
        } catch {
            return []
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
                return nil
            }
            let hlsStreams = streams.filter { $0.protocolName == "http_hls" }
            for stream in hlsStreams + streams {
                guard let format = stream.format?.first else { continue }
                let codecs = format.codec ?? []
                let ordered = codecs.filter { $0.codecName == "avc" } + codecs.filter { $0.codecName != "avc" }
                for codec in ordered {
                    guard let baseURL = codec.baseURL,
                          let info = codec.urlInfo?.first,
                          let host = info.host else { continue }
                    let combined = host + baseURL + (info.extra ?? "")
                    if let url = URL(string: combined) {
                        return LivePlayInfo(roomID: roomID, url: url)
                    }
                }
            }
            return nil
        } catch {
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
