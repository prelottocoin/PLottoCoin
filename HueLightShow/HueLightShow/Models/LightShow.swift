import Foundation

// MARK: - Show

struct LightShow: Codable, Identifiable {
    var id: UUID = .init()
    var name: String
    var duration: Double        // seconds
    var bpm: Double?
    var tracks: [LightTrack]
    var createdAt: Date = .init()
    var modifiedAt: Date = .init()

    mutating func touch() { modifiedAt = Date() }
}

// MARK: - Track  (one per light)

struct LightTrack: Codable, Identifiable {
    var id: UUID = .init()
    var lightId: String
    var lightName: String
    var keyframes: [Keyframe]
    var isEnabled: Bool = true
    var isSolo: Bool = false

    var sortedKeyframes: [Keyframe] { keyframes.sorted { $0.time < $1.time } }
}

// MARK: - Keyframe

struct Keyframe: Codable, Identifiable {
    var id: UUID = .init()
    var time: Double            // seconds into show
    var color: HueCIEColor
    var brightness: Double      // 0–100
    var isOn: Bool = true
    var transitionMs: Int       // ms to transition TO this keyframe
    var easing: EasingType = .linear
}

// MARK: - Easing

enum EasingType: String, Codable, CaseIterable, Identifiable {
    case linear, easeIn, easeOut, easeInOut, snap
    var id: String { rawValue }

    var label: String {
        switch self {
        case .linear:    return "Linear"
        case .easeIn:    return "Ease In"
        case .easeOut:   return "Ease Out"
        case .easeInOut: return "Ease In/Out"
        case .snap:      return "Snap"
        }
    }

    func apply(_ t: Double) -> Double {
        switch self {
        case .linear:    return t
        case .easeIn:    return t * t
        case .easeOut:   return 1 - (1 - t) * (1 - t)
        case .easeInOut: return t < 0.5 ? 2*t*t : 1 - pow(-2*t + 2, 2) / 2
        case .snap:      return t < 1 ? 0 : 1
        }
    }
}

// MARK: - Interpolated state (what the engine sends to the API)

struct LightState {
    let isOn: Bool
    let brightness: Double
    let color: HueCIEColor
}

extension LightTrack {
    func state(at time: Double) -> LightState? {
        let kf = sortedKeyframes
        guard !kf.isEmpty else { return nil }

        if time <= kf[0].time {
            let k = kf[0]
            return LightState(isOn: k.isOn, brightness: k.brightness, color: k.color)
        }
        if time >= kf[kf.count - 1].time {
            let k = kf[kf.count - 1]
            return LightState(isOn: k.isOn, brightness: k.brightness, color: k.color)
        }

        for i in 0 ..< kf.count - 1 {
            let k0 = kf[i], k1 = kf[i + 1]
            guard time >= k0.time, time < k1.time else { continue }
            let raw = (time - k0.time) / (k1.time - k0.time)
            let t = k1.easing.apply(raw)
            return LightState(
                isOn: raw < 0.5 ? k0.isOn : k1.isOn,
                brightness: k0.brightness + (k1.brightness - k0.brightness) * t,
                color: HueCIEColor.lerp(k0.color, k1.color, t: t)
            )
        }
        return nil
    }
}
