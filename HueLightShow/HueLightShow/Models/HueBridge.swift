import Foundation
import SwiftUI

struct HueBridge: Codable, Identifiable, Equatable {
    var id: String
    var internalIpAddress: String
    var port: Int
    var applicationKey: String?
    var clientKey: String?
    var name: String?

    enum CodingKeys: String, CodingKey {
        case id, port, name
        case internalIpAddress = "internalipaddress"
        case applicationKey, clientKey
    }
}

// MARK: - CIE xy color (Hue v2 native color space)

struct HueCIEColor: Codable, Equatable {
    var x: Double
    var y: Double

    static let white = HueCIEColor(x: 0.3127, y: 0.3290)
    static let red   = HueCIEColor(x: 0.6750, y: 0.3220)
    static let green = HueCIEColor(x: 0.2090, y: 0.7200)
    static let blue  = HueCIEColor(x: 0.1380, y: 0.0800)

    func toColor(brightness: Double = 1.0) -> Color {
        let (r, g, b) = xyYtoRGB(x: x, y: y, Y: brightness)
        return Color(red: r, green: g, blue: b)
    }

    static func from(_ color: Color) -> HueCIEColor {
        let r = Double(color.resolve(in: EnvironmentValues()).red)
        let g = Double(color.resolve(in: EnvironmentValues()).green)
        let b = Double(color.resolve(in: EnvironmentValues()).blue)
        let (cx, cy) = rgbToXY(r: r, g: g, b: b)
        return HueCIEColor(x: cx, y: cy)
    }

    static func lerp(_ a: HueCIEColor, _ b: HueCIEColor, t: Double) -> HueCIEColor {
        HueCIEColor(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
}

// MARK: - Color conversion helpers

func rgbToXY(r: Double, g: Double, b: Double) -> (Double, Double) {
    // Gamma correction to linear
    let rl = r > 0.04045 ? pow((r + 0.055) / 1.055, 2.4) : r / 12.92
    let gl = g > 0.04045 ? pow((g + 0.055) / 1.055, 2.4) : g / 12.92
    let bl = b > 0.04045 ? pow((b + 0.055) / 1.055, 2.4) : b / 12.92

    // Wide-gamut D65
    let X = rl * 0.664511 + gl * 0.154324 + bl * 0.162028
    let Y = rl * 0.283881 + gl * 0.668433 + bl * 0.047685
    let Z = rl * 0.000088 + gl * 0.072310 + bl * 0.986039

    let sum = X + Y + Z
    guard sum > 0 else { return (0.3127, 0.3290) }
    return (X / sum, Y / sum)
}

func xyYtoRGB(x: Double, y: Double, Y: Double) -> (Double, Double, Double) {
    guard y > 0 else { return (0, 0, 0) }
    let X = (Y / y) * x
    let Z = (Y / y) * (1.0 - x - y)

    var r =  X * 1.656492 - Y * 0.354851 - Z * 0.255038
    var g = -X * 0.707196 + Y * 1.655397 + Z * 0.036152
    var b =  X * 0.051713 - Y * 0.121364 + Z * 1.011530

    // Clamp negatives
    let mn = min(r, g, b, 0)
    r -= mn; g -= mn; b -= mn

    // Normalise if any channel > 1
    let mx = max(r, g, b)
    if mx > 1 { r /= mx; g /= mx; b /= mx }

    // Gamma encode
    func enc(_ v: Double) -> Double {
        v <= 0.0031308 ? 12.92 * v : 1.055 * pow(v, 1.0 / 2.4) - 0.055
    }
    return (enc(r), enc(g), enc(b))
}
