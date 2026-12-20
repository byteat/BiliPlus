import Foundation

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
    struct Data: Decodable {
        let token: String?
        let hostList: [Host]?
        private enum CodingKeys: String, CodingKey {
            case token
            case hostList = "host_list"
        }
    }
    let data: Data?
}

/// 直播间弹幕 WebSocket 客户端（B 站直播开放协议）
@MainActor
final class LiveDanmakuService: NSObject, URLSessionWebSocketDelegate {
    static let shared = LiveDanmakuService()

    private var socket: URLSessionWebSocketTask?
    private var session: URLSession?
    private var roomID = 0
    private var token = ""
    private var host = ""
    private var port = 443
    private var isConnected = false

    var onMessage: ((String) -> Void)?

    func connect(roomID: Int) async {
        disconnect()
        self.roomID = roomID

        do {
            let envelope = try await APIClient.shared.envelope(
                "/xlive/web-room/v1/index/getDanmuInfo",
                query: ["room_id": "\(roomID)", "type": "0"],
                host: "https://api.live.bilibili.com",
                as: DanmuInfoPayload.self
            )
            guard envelope.code == 0,
                  let data = envelope.data,
                  let token = data.token,
                  let hostItem = data.hostList?.first,
                  let host = hostItem.host else { return }
            self.token = token
            self.host = host
            self.port = hostItem.wssPort ?? hostItem.port ?? 443

            let urlString = "wss://\(host):\(port)/sub"
            guard let url = URL(string: urlString) else { return }
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 30
            let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
            let socket = session.webSocketTask(with: url)
            self.session = session
            self.socket = socket
            socket.resume()
            listen()

            await sendAuth()
            isConnected = true
        } catch {
            isConnected = false
        }
    }

    func disconnect() {
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        isConnected = false
    }

    /// 发送文本弹幕
    func send(_ text: String, color: Int = 0xFFFFFF, fontSize: Int = 25) async -> Bool {
        guard isConnected, !text.isEmpty else { return false }
        let content: [String: Any] = [
            "roomid": roomID,
            "msg": text,
            "colors": color,
            "fontsize": fontSize,
            "mode": 1,
            "bubble": 0,
            "clientver": "2.15.0",
        ]
        guard let json = try? JSONSerialization.data(withJSONObject: content),
              let body = String(data: json, encoding: .utf8) else { return false }
        let packet = makePacket(body: body, operation: 4)
        return await sendData(packet)
    }

    private func sendAuth() async {
        guard let mid = AccountStore.shared.profile.mid as Int?, mid > 0 else { return }
        let auth: [String: Any] = [
            "uid": mid,
            "roomid": roomID,
            "protover": 2,
            "platform": "web",
            "clientver": "2.15.0",
            "type": 2,
            "key": token,
        ]
        guard let json = try? JSONSerialization.data(withJSONObject: auth),
              let body = String(data: json, encoding: .utf8) else { return }
        let packet = makePacket(body: body, operation: 2)
        _ = await sendData(packet)
    }

    private func sendData(_ data: Data) async -> Bool {
        do {
            try await socket?.send(.data(data))
            return true
        } catch {
            return false
        }
    }

    private func makePacket(body: String, operation: Int) -> Data {
        let bodyData = Data(body.utf8)
        var packet = Data()
        var length = UInt32(16 + bodyData.count).bigEndian
        var headerLen = UInt16(16).bigEndian
        var version = UInt16(1).bigEndian
        var op = UInt32(operation).bigEndian
        var seq = UInt32(1).bigEndian
        packet.append(contentsOf: withUnsafeBytes(of: &length) { $0 })
        packet.append(contentsOf: withUnsafeBytes(of: &headerLen) { $0 })
        packet.append(contentsOf: withUnsafeBytes(of: &version) { $0 })
        packet.append(contentsOf: withUnsafeBytes(of: &op) { $0 })
        packet.append(contentsOf: withUnsafeBytes(of: &seq) { $0 })
        packet.append(bodyData)
        return packet
    }

    private func listen() {
        socket?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                if case .data(let data) = message,
                   data.count > 16,
                   let body = String(data: data.dropFirst(16), encoding: .utf8),
                   let object = try? JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any] {
                    if let cmd = object["cmd"] as? String, cmd == "DANMU_MSG",
                       let info = object["info"] as? [Any], info.count > 1,
                       let text = info[1] as? String {
                        Task { @MainActor in self.onMessage?(text) }
                    }
                }
                Task { @MainActor in self.listen() }
            case .failure:
                Task { @MainActor in self.isConnected = false }
            }
        }
    }
}
