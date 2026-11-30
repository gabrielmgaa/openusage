import Foundation

/// A color of the Baturité scene, each channel from 0 to 1.
struct SceneRGB: Hashable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// A color written as `0xRRGGBB`, the way the prototype's palette is written.
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    func mixed(with other: SceneRGB, by amount: Double) -> SceneRGB {
        SceneRGB(
            red: red + (other.red - red) * amount,
            green: green + (other.green - green) * amount,
            blue: blue + (other.blue - blue) * amount
        )
    }
}

enum SceneTime {
    /// The local hour of `date` with its minutes and seconds as a fraction: 17:45 is 17.75.
    static func hour(of date: Date, calendar: Calendar) -> Double {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
    }
}

/// The part of the day the scene shows, named the way the header reads it.
enum ScenePhase: String, CaseIterable, Sendable {
    case madrugada
    case amanhecer
    case dia
    case porDoSol
    case noite

    init(hour: Double) {
        switch hour {
        case ..<5: self = .madrugada
        case ..<8: self = .amanhecer
        case ..<17: self = .dia
        case ..<19.5: self = .porDoSol
        default: self = .noite
        }
    }

    init(date: Date, calendar: Calendar) {
        self.init(hour: SceneTime.hour(of: date, calendar: calendar))
    }

    /// The header's words for the phase. The scene is local, so they stay in Portuguese.
    var label: String {
        switch self {
        case .madrugada: "Madrugada"
        case .amanhecer: "Amanhecer"
        case .dia: "Dia"
        case .porDoSol: "Pôr do sol"
        case .noite: "Noite"
        }
    }
}

/// The light over the scene at an hour: what every surface color is multiplied by, and the sky's two ends.
struct SceneLight: Hashable, Sendable {
    /// Multiplies each channel of a surface lit at noon. Above 1 warms it, as the late-afternoon sun does.
    let tint: SceneRGB
    let skyTop: SceneRGB
    let skyHorizon: SceneRGB

    /// The prototype's light keys. The last key repeats the first so the light wraps at midnight.
    static let keys: [(hour: Double, light: SceneLight)] = [
        (0, SceneLight(tint: SceneRGB(red: 0.3, green: 0.35, blue: 0.58), skyTop: SceneRGB(hex: 0x0B1330), skyHorizon: SceneRGB(hex: 0x22305A))),
        (5, SceneLight(tint: SceneRGB(red: 0.34, green: 0.37, blue: 0.6), skyTop: SceneRGB(hex: 0x111A3C), skyHorizon: SceneRGB(hex: 0x3A3A68))),
        (6.3, SceneLight(tint: SceneRGB(red: 0.95, green: 0.78, blue: 0.74), skyTop: SceneRGB(hex: 0x6D7FB8), skyHorizon: SceneRGB(hex: 0xF6C09A))),
        (8.5, SceneLight(tint: SceneRGB(red: 1.02, green: 0.97, blue: 0.9), skyTop: SceneRGB(hex: 0x6AAEE0), skyHorizon: SceneRGB(hex: 0xDCEFF3))),
        (15.5, SceneLight(tint: SceneRGB(red: 1.02, green: 0.99, blue: 0.94), skyTop: SceneRGB(hex: 0x5EA6DC), skyHorizon: SceneRGB(hex: 0xE3EFE8))),
        (17.6, SceneLight(tint: SceneRGB(red: 1.1, green: 0.84, blue: 0.62), skyTop: SceneRGB(hex: 0xE88F5C), skyHorizon: SceneRGB(hex: 0xFCD9A0))),
        (18.9, SceneLight(tint: SceneRGB(red: 0.74, green: 0.56, blue: 0.7), skyTop: SceneRGB(hex: 0x463A78), skyHorizon: SceneRGB(hex: 0xE1806C))),
        (20.3, SceneLight(tint: SceneRGB(red: 0.32, green: 0.36, blue: 0.6), skyTop: SceneRGB(hex: 0x101838), skyHorizon: SceneRGB(hex: 0x2C2F5C))),
        (24, SceneLight(tint: SceneRGB(red: 0.3, green: 0.35, blue: 0.58), skyTop: SceneRGB(hex: 0x0B1330), skyHorizon: SceneRGB(hex: 0x22305A))),
    ]

    /// The light at a fractional hour, eased between the two keys around it.
    static func at(hour: Double) -> SceneLight {
        let hour = min(max(hour, 0), 24)
        guard let upper = keys.firstIndex(where: { $0.hour >= hour }), upper > 0 else { return keys[0].light }
        let (from, to) = (keys[upper - 1], keys[upper])
        if to.hour == hour { return to.light }
        let progress = (hour - from.hour) / (to.hour - from.hour)
        let eased = progress * progress * (3 - 2 * progress)
        return SceneLight(
            tint: from.light.tint.mixed(with: to.light.tint, by: eased),
            skyTop: from.light.skyTop.mixed(with: to.light.skyTop, by: eased),
            skyHorizon: from.light.skyHorizon.mixed(with: to.light.skyHorizon, by: eased)
        )
    }
}

/// What crosses the sky: the sun by day, the moon by night, each at its place along its arc (0 rising, 1 setting).
enum SceneSkyBody: Hashable, Sendable {
    case sun(arc: Double)
    case moon(arc: Double)

    init(hour: Double) {
        if (6...18).contains(hour) {
            self = .sun(arc: (hour - 6) / 12)
        } else {
            self = .moon(arc: (hour + 6).truncatingRemainder(dividingBy: 24) / 12)
        }
    }
}
