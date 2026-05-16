import Foundation

// MARK: - Light

struct HueLight: Identifiable, Hashable {
    let id: String
    var name: String
    var isOn: Bool
    var brightness: Double      // 0–100
    var color: HueCIEColor?
    var colorTempMirek: Int?    // 153 (6500 K) – 500 (2000 K)
    var reachable: Bool
    var supportsDimming: Bool
    var supportsColor: Bool
    var supportsColorTemp: Bool

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (l: HueLight, r: HueLight) -> Bool { l.id == r.id }
}

// MARK: - Room / Zone

struct HueRoom: Identifiable {
    let id: String
    var name: String
    var lightIds: [String]
}

// MARK: - CLIP v2 API response types

struct CLIPv2Response<T: Decodable>: Decodable {
    let data: [T]
    let errors: [CLIPError]?
}

struct CLIPError: Decodable {
    let description: String
}

struct LightResource: Decodable {
    let id: String
    let metadata: NamedMetadata?
    let on: OnState?
    let dimming: DimmingState?
    let color: ColorState?
    let colorTemperature: ColorTempState?

    enum CodingKeys: String, CodingKey {
        case id, metadata, on, dimming, color
        case colorTemperature = "color_temperature"
    }

    func toHueLight() -> HueLight {
        HueLight(
            id: id,
            name: metadata?.name ?? "Light",
            isOn: on?.on ?? false,
            brightness: dimming?.brightness ?? 100,
            color: color.map { HueCIEColor(x: $0.xy.x, y: $0.xy.y) },
            colorTempMirek: colorTemperature?.mirek,
            reachable: true,
            supportsDimming: dimming != nil,
            supportsColor: color != nil,
            supportsColorTemp: colorTemperature != nil
        )
    }
}

struct NamedMetadata: Decodable { let name: String? }
struct OnState: Decodable { let on: Bool }
struct DimmingState: Decodable { let brightness: Double }
struct ColorState: Decodable { let xy: XYPoint }
struct XYPoint: Decodable { let x: Double; let y: Double }
struct ColorTempState: Decodable { let mirek: Int? }

struct RoomResource: Decodable {
    let id: String
    let metadata: NamedMetadata?
    let children: [ResourceRef]?
}

struct ResourceRef: Decodable { let rid: String; let rtype: String }

// MARK: - Pairing

struct PairResponseItem: Decodable {
    let success: PairSuccess?
    let error: PairError?
}
struct PairSuccess: Decodable { let username: String; let clientkey: String? }
struct PairError: Decodable { let type: Int; let address: String; let description: String }

// MARK: - Errors

enum HueError: LocalizedError {
    case notAuthenticated
    case pairingFailed(String)
    case apiError(String)

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:      return "Not authenticated with Hue Bridge."
        case .pairingFailed(let m): return "Pairing failed: \(m)"
        case .apiError(let m):      return "API error: \(m)"
        }
    }
}
