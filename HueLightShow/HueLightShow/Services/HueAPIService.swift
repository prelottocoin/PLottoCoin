import Foundation

// URLSession delegate that trusts the bridge's self-signed TLS cert.
private final class TrustAllDelegate: NSObject, URLSessionDelegate {
    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

// MARK: -

final class HueAPIService {
    private(set) var bridge: HueBridge
    private let session: URLSession

    init(bridge: HueBridge) {
        self.bridge = bridge
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        session = URLSession(configuration: config,
                             delegate: TrustAllDelegate(),
                             delegateQueue: nil)
    }

    // MARK: - Auth / pairing

    /// Call while the user presses the link button on the bridge.
    func pair() async throws -> (username: String, clientkey: String?) {
        let body: [String: Any] = ["devicetype": "HueLightShow#Mac",
                                   "generateclientkey": true]
        let data = try await post(path: "/api", body: body, authed: false)
        let items = try JSONDecoder().decode([PairResponseItem].self, from: data)
        if let s = items.first?.success {
            return (s.username, s.clientkey)
        }
        let msg = items.first?.error?.description ?? "Unknown"
        throw HueError.pairingFailed(msg)
    }

    // MARK: - Resources

    func getLights() async throws -> [HueLight] {
        let data = try await get("/clip/v2/resource/light")
        let resp = try decode(CLIPv2Response<LightResource>.self, from: data)
        return resp.data.map { $0.toHueLight() }
    }

    func getRooms() async throws -> [HueRoom] {
        let data = try await get("/clip/v2/resource/room")
        let resp = try decode(CLIPv2Response<RoomResource>.self, from: data)
        return resp.data.map {
            HueRoom(id: $0.id,
                    name: $0.metadata?.name ?? "Room",
                    lightIds: ($0.children ?? []).map { $0.rid })
        }
    }

    // MARK: - Control

    func setLight(
        id: String,
        on: Bool? = nil,
        brightness: Double? = nil,
        color: HueCIEColor? = nil,
        colorTempMirek: Int? = nil,
        transitionMs: Int? = nil
    ) async throws {
        var body: [String: Any] = [:]
        if let on         { body["on"]      = ["on": on] }
        if let brightness { body["dimming"] = ["brightness": brightness] }
        if let color      { body["color"]   = ["xy": ["x": color.x, "y": color.y]] }
        if let ct         = colorTempMirek  { body["color_temperature"] = ["mirek": ct] }
        if let ms         = transitionMs    { body["dynamics"] = ["duration": ms] }
        try await put(path: "/clip/v2/resource/light/\(id)", body: body)
    }

    func setGroupedLight(
        id: String,
        on: Bool? = nil,
        brightness: Double? = nil,
        transitionMs: Int? = nil
    ) async throws {
        var body: [String: Any] = [:]
        if let on         { body["on"]      = ["on": on] }
        if let brightness { body["dimming"] = ["brightness": brightness] }
        if let ms         = transitionMs    { body["dynamics"] = ["duration": ms] }
        try await put(path: "/clip/v2/resource/grouped_light/\(id)", body: body)
    }

    // MARK: - HTTP helpers

    private func baseURL() -> String { "https://\(bridge.internalIpAddress)" }
    private var appKey: String { bridge.applicationKey ?? "" }

    private func get(_ path: String) async throws -> Data {
        let url = URL(string: baseURL() + path)!
        var req = URLRequest(url: url)
        req.setValue(appKey, forHTTPHeaderField: "hue-application-key")
        let (data, _) = try await session.data(for: req)
        return data
    }

    @discardableResult
    private func put(path: String, body: [String: Any]) async throws -> Data {
        let url = URL(string: baseURL() + path)!
        var req = URLRequest(url: url)
        req.httpMethod = "PUT"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(appKey, forHTTPHeaderField: "hue-application-key")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, _) = try await session.data(for: req)
        return data
    }

    @discardableResult
    private func post(path: String, body: [String: Any], authed: Bool) async throws -> Data {
        let url = URL(string: baseURL() + path)!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if authed { req.setValue(appKey, forHTTPHeaderField: "hue-application-key") }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, _) = try await session.data(for: req)
        return data
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            let raw = String(data: data, encoding: .utf8) ?? "<binary>"
            throw HueError.apiError("Decode failed: \(error). Body: \(raw)")
        }
    }
}
