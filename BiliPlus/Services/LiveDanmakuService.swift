import Foundation
import Compression

private struct DanmuInfoPayload: Decodable {
    struct Host: Decodable {
        let host: String?
        let port: Int?
        let wssPort: Int?
        private enum CodingKeys: String, CodingKey {
            case host, port
            case wssPort = "wss_port"
        }
    }
    let token: String?
    let hostList: [Host]?
    private enum CodingKeys: String, CodingKey {
        case token
        case hostList = "host_list"
    }
}

/// 直播间弹幕 WebSocket 客户端（B 站直播开放协议）。
/// 协议要点（对照 PiliPlus `lib/tcp/live.dart`）：
/// - 认证包 op=7、version=1，body 含 uid/roomid/protover=2/key；服务端认证回复 op=8；
/// - 认证成功后每 30 秒发送心跳 op=2（version=1，空 body）；
/// - 服务端推送 op=5：version=2 的 body 是 zlib 压缩数据，解压后可能包含多个拼接包，需要循环解析；
/// - DANMU_MSG 的 `info[1]` 是弹幕文本，`info[2][1]` 是发送者昵称。
/// 旧实现用 op=2 认证、不处理 zlib 与多包、不心跳，且匿名直接不发认证包，导致收不到任何弹幕。
@MainActor
final class LiveDanmakuService: NSObject, URLSessionWebSocketDelegate {
    static let shared = LiveDanmakuService()

    private var socket: URLSessionWebSocketTask?
    private var session: URLSession?
    private var roomID = 0
    private var token = ""
    private var isConnected = false
    private var heartbeatTask: Task<Void, Never>?
    private var heartbeatSeq: UInt32 = 1
    private var receiveCount = 0
    private var danmakuCount = 0
    private var frameCount = 0

    /// 收到弹幕回调：(作者, 文本)
    var onMessage: ((String, String) -> Void)?
    /// 连接状态变化回调（用于界面展示）
    var onStatus: ((String) -> Void)?

    func connect(roomID: Int) async {
        disconnect()
        self.roomID = roomID
        do {
            let envelope = try await APIClient.shared.envelope(
                "/xlive/web-room/v1/index/getDanmuInfo",
                // 与 PiliPlus 一致：`id=<room_id>&web_location=444.8` + WBI 签名；旧的 room_id/type 参数匿名返回 -352
                query: ["id": "\(roomID)", "web_location": "444.8"],
                host: "https://api.live.bilibili.com",
                signed: true,
                referer: "https://live.bilibili.com/\(roomID)",
                as: DanmuInfoPayload.self
            )
            guard envelope.code == 0,
                  let data = envelope.data,
                  let token = data.token,
                  let hostItem = data.hostList?.first,
                  let host = hostItem.host else {
                NSLog("%@", "[LiveDM] getDanmuInfo failed room=\(roomID) code=\(envelope.code) message=\(envelope.message ?? "")")
                onStatus?("弹幕连接失败")
                return
            }
            self.token = token
            let port = hostItem.wssPort ?? hostItem.port ?? 443
            guard let url = URL(string: "wss://\(host):\(port)/sub") else { return }
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 30
            let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
            let socket = session.webSocketTask(with: url)
            self.session = session
            self.socket = socket
            receiveCount = 0
            danmakuCount = 0
            frameCount = 0
            socket.resume()
            listen()
            await sendAuth()
        } catch {
            isConnected = false
            NSLog("%@", "[LiveDM] connect error room=\(roomID) error=\(error.localizedDescription)")
            onStatus?("弹幕连接失败")
        }
    }

    func disconnect() {
        heartbeatTask?.cancel()
        heartbeatTask = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        isConnected = false
    }

    /// 发送弹幕：走真实 HTTP 接口 `/msg/sendmsg`（需登录 + csrf）。WS op=4 并非发送接口，旧实现无效。
    /// 未在登录态实测（按群规不实际公开发送），失败时返回 false 由界面提示。
    func send(_ text: String, color: Int = 0xFFFFFF, fontSize: Int = 25) async -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        guard CredentialStore.current != nil else { return false }
        let rnd = Int(Date().timeIntervalSince1970 * 1_000_000)
        do {
            let response = try await APIClient.shared.postForm(
                "/msg/sendmsg",
                form: [
                    "roomid": "\(roomID)",
                    "msg": trimmed,
                    "color": "\(color)",
                    "fontsize": "\(fontSize)",
                    "mode": "1",
                    "rnd": "\(rnd)",
                    "bubble": "0",
                ],
                host: "https://api.live.bilibili.com"
            )
            NSLog("%@", "[LiveDM] send room=\(roomID) code=\(response.code) message=\(response.message ?? "")")
            return response.code == 0
        } catch {
            NSLog("%@", "[LiveDM] send room=\(roomID) error=\(error.localizedDescription)")
            return false
        }
    }

    // MARK: - 协议包

    private func sendAuth() async {
        let uid = AccountStore.shared.profile.mid
        let auth: [String: Any] = [
            "uid": uid,
            "roomid": roomID,
            "protover": 2,
            "platform": "web",
            "clientver": "2.15.0",
            "type": 2,
            "key": token,
        ]
        guard let json = try? JSONSerialization.data(withJSONObject: auth) else { return }
        let packet = makePacket(body: json, operation: 7, version: 1)
        let ok = await sendData(packet)
        NSLog("%@", "[LiveDM] auth sent room=\(roomID) uid=\(uid) ok=\(ok) bytes=\(packet.count)")
    }

    private func startHeartbeat() {
        heartbeatTask?.cancel()
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard let self, !Task.isCancelled, self.isConnected else { return }
                let seq = self.heartbeatSeq
                self.heartbeatSeq += 1
                let packet = self.makePacket(body: Data(), operation: 2, version: 1, seq: seq)
                _ = await self.sendData(packet)
            }
        }
    }

    private func sendData(_ data: Data) async -> Bool {
        do {
            try await socket?.send(.data(data))
            return true
        } catch {
            NSLog("%@", "[LiveDM] send error room=\(roomID) error=\(error.localizedDescription)")
            return false
        }
    }

    private func makePacket(body: Data, operation: UInt32, version: UInt16, seq: UInt32 = 1) -> Data {
        var packet = Data()
        var length = UInt32(16 + body.count).bigEndian
        var headerLen = UInt16(16).bigEndian
        var ver = version.bigEndian
        var op = operation.bigEndian
        var sequence = seq.bigEndian
        packet.append(contentsOf: withUnsafeBytes(of: &length) { $0 })
        packet.append(contentsOf: withUnsafeBytes(of: &headerLen) { $0 })
        packet.append(contentsOf: withUnsafeBytes(of: &ver) { $0 })
        packet.append(contentsOf: withUnsafeBytes(of: &op) { $0 })
        packet.append(contentsOf: withUnsafeBytes(of: &sequence) { $0 })
        packet.append(body)
        return packet
    }

    private func readUInt16(_ bytes: [UInt8], _ offset: Int) -> UInt16 {
        (UInt16(bytes[offset]) << 8) | UInt16(bytes[offset + 1])
    }

    private func readUInt32(_ bytes: [UInt8], _ offset: Int) -> UInt32 {
        (UInt32(bytes[offset]) << 24) | (UInt32(bytes[offset + 1]) << 16)
            | (UInt32(bytes[offset + 2]) << 8) | UInt32(bytes[offset + 3])
    }

    private func listen() {
        socket?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                if case .data(let data) = message {
                    Task { @MainActor in self.handle(data) }
                }
                Task { @MainActor in self.listen() }
            case .failure(let error):
                Task { @MainActor in
                    self.isConnected = false
                    self.heartbeatTask?.cancel()
                    NSLog("%@", "[LiveDM] receive failed room=\(self.roomID) error=\(error.localizedDescription)")
                    self.onStatus?("弹幕连接已断开")
                }
            }
        }
    }

    /// 解析一段完整数据（可能包含多个拼接包；解压后的数据递归走这里）
    private func handle(_ data: Data, nested: Bool = false) {
        let bytes = [UInt8](data)
        if !nested {
            frameCount += 1
        }
        if !nested && frameCount <= 4 {
            let head = bytes.prefix(20).map { String(format: "%02x", $0) }.joined(separator: " ")
            NSLog("%@", "[LiveDM] frame room=\(roomID) n=\(frameCount) len=\(bytes.count) head=[\(head)]")
        }
        var offset = 0
        while offset + 16 <= bytes.count {
            let total = Int(readUInt32(bytes, offset))
            let headerLen = Int(readUInt16(bytes, offset + 4))
            let version = readUInt16(bytes, offset + 6)
            let op = readUInt32(bytes, offset + 8)
            guard total >= headerLen, headerLen >= 16, offset + total <= bytes.count else {
                NSLog("%@", "[LiveDM] bad packet room=\(roomID) offset=\(offset) total=\(total) len=\(bytes.count)")
                break
            }
            let body = Data(bytes[(offset + headerLen)..<(offset + total)])
            offset += total
            receiveCount += 1
            switch op {
            case 3:
                continue
            case 8:
                let text = String(data: body, encoding: .utf8) ?? ""
                NSLog("%@", "[LiveDM] auth reply room=\(roomID) \(text.prefix(160))")
                isConnected = true
                startHeartbeat()
                onStatus?("弹幕已连接")
            case 5:
                if version == 2 {
                    if let inflated = inflate(body) {
                        if frameCount <= 6 {
                            let head = inflated.prefix(24).map { String(format: "%02x", $0) }.joined(separator: " ")
                            let text = String(data: inflated.prefix(80), encoding: .utf8) ?? ""
                            NSLog("%@", "[LiveDM] inflated room=\(roomID) in=\(body.count) out=\(inflated.count) head=[\(head)] text=[\(text.replacingOccurrences(of: "\n", with: " "))]")
                        }
                        handle(inflated, nested: true)
                    } else {
                        NSLog("%@", "[LiveDM] inflate failed room=\(roomID) bytes=\(body.count)")
                    }
                } else if version == 0 || version == 1 {
                    parseCommand(body)
                }
            default:
                continue
            }
        }
    }

    private func parseCommand(_ body: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let cmd = object["cmd"] as? String else { return }
        if frameCount <= 6 {
            NSLog("%@", "[LiveDM] cmd room=\(roomID) \(cmd.prefix(40))")
        }
        if cmd.hasPrefix("DANMU_MSG"), let info = object["info"] as? [Any], info.count > 1,
           let text = info[1] as? String {
            var author = "观众"
            if info.count > 2, let user = info[2] as? [Any], user.count > 1, let name = user[1] as? String, !name.isEmpty {
                author = name
            }
            danmakuCount += 1
            if danmakuCount <= 5 || danmakuCount % 20 == 0 {
                NSLog("%@", "[LiveDM] danmaku room=\(roomID) n=\(danmakuCount) author=\(author) text=\(text.prefix(40))")
            }
            onMessage?(author, text)
        }
    }

    /// zlib 解压（COMPRESSION_ZLIB 处理 RFC1950 zlib 头）
    private func inflate(_ data: Data) -> Data? {
        guard data.count > 6 else { return nil }
        // Apple 的 COMPRESSION_ZLIB 是 raw DEFLATE；B 站推送的 body 是带 0x78 头与 adler32 尾的 zlib 流，
        // 需剥掉 2 字节头与 4 字节尾（否则会把 zlib 头当 deflate 数据解出 1:1 的垃圾）。
        var payload = data
        if payload[payload.startIndex] == 0x78 {
            payload = Data(payload.dropFirst(2).dropLast(4))
        }
        var capacity = max(payload.count * 8, 128 * 1024)
        for _ in 0..<6 {
            var output = Data(count: capacity)
            let written = output.withUnsafeMutableBytes { dst -> Int in
                payload.withUnsafeBytes { src -> Int in
                    guard let dstBase = dst.bindMemory(to: UInt8.self).baseAddress,
                          let srcBase = src.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                    return compression_decode_buffer(dstBase, capacity, srcBase, payload.count, nil, COMPRESSION_ZLIB)
                }
            }
            if written > 0 && written < capacity {
                return output.prefix(written)
            }
            capacity *= 2
        }
        return nil
    }
}
