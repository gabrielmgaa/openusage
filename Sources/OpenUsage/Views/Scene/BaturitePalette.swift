import Foundation

/// The scene's colors as they look at noon, taken from the photos the owner shared, and the same colors under
/// the light of any other hour.
enum BaturitePalette {
    enum Base: CaseIterable {
        case farRange, forestDeep, forest, forestLight, forestSun
        case dryDeep, dry, dryLight, dryPale
        case rock, rockLight, water
        case roofDeep, roof, roofLight, wall, wallPink, wallYellow, wallBlue, street, plaza
        case churchYellow, churchYellowShade, churchWhite, glass
        case stone, windowBlue, monasteryRoof, palm, trunk
        case coral, coralShade, locomotive, locomotiveRed
        case charred, burnt

        var color: SceneRGB {
            switch self {
            case .farRange: SceneRGB(hex: 0x7D9A8F)
            case .forestDeep: SceneRGB(hex: 0x1F4D2C)
            case .forest: SceneRGB(hex: 0x2F6B3A)
            case .forestLight: SceneRGB(hex: 0x4F8F45)
            case .forestSun: SceneRGB(hex: 0x7CB35A)
            case .dryDeep: SceneRGB(hex: 0x5E5345)
            case .dry: SceneRGB(hex: 0x8A7A62)
            case .dryLight: SceneRGB(hex: 0xAD9A78)
            case .dryPale: SceneRGB(hex: 0xC9B48C)
            case .rock: SceneRGB(hex: 0x8C8C86)
            case .rockLight: SceneRGB(hex: 0xB9B8AE)
            case .water: SceneRGB(hex: 0xE9F3F6)
            case .roofDeep: SceneRGB(hex: 0xA9472C)
            case .roof: SceneRGB(hex: 0xC8643C)
            case .roofLight: SceneRGB(hex: 0xE08A58)
            case .wall: SceneRGB(hex: 0xEFE6D6)
            case .wallPink: SceneRGB(hex: 0xE9A7A0)
            case .wallYellow: SceneRGB(hex: 0xEFCF6A)
            case .wallBlue: SceneRGB(hex: 0xA9C8D8)
            case .street: SceneRGB(hex: 0xB9AD9C)
            case .plaza: SceneRGB(hex: 0xD8D0BF)
            case .churchYellow: SceneRGB(hex: 0xF0BF33)
            case .churchYellowShade: SceneRGB(hex: 0xC8941F)
            case .churchWhite: SceneRGB(hex: 0xFBF5E6)
            case .glass: SceneRGB(hex: 0x4A3A30)
            case .stone: SceneRGB(hex: 0xB39674)
            case .windowBlue: SceneRGB(hex: 0x5B9FD6)
            case .monasteryRoof: SceneRGB(hex: 0x9A4B35)
            case .palm: SceneRGB(hex: 0x4C7A3A)
            case .trunk: SceneRGB(hex: 0x8F8A7C)
            case .coral: SceneRGB(hex: 0xE2786A)
            case .coralShade: SceneRGB(hex: 0xB85A50)
            case .locomotive: SceneRGB(hex: 0x22252B)
            case .locomotiveRed: SceneRGB(hex: 0xA33A2E)
            case .charred: SceneRGB(hex: 0x2A2421)
            case .burnt: SceneRGB(hex: 0x4A3C33)
            }
        }
    }

    /// Lamps and windows at night keep their own warm color whatever the hour.
    static let lamp = SceneRGB(hex: 0xFFD27A)
    static let flameColors = [SceneRGB(hex: 0x961E18), SceneRGB(hex: 0xE2521E), SceneRGB(hex: 0xFFAA32), SceneRGB(hex: 0xFFECA0)]

    /// A surface lit by the hour: the noon color times the light's tint, greyed once a limit is used up.
    static func lit(_ base: Base, by light: SceneLight, fire: SceneFire, boost: Double = 1) -> SceneRGB {
        var color = SceneRGB(
            red: min(base.color.red * light.tint.red * boost, 1),
            green: min(base.color.green * light.tint.green * boost, 1),
            blue: min(base.color.blue * light.tint.blue * boost, 1)
        )
        if fire == .out { color = ashen(color) }
        return color
    }

    /// The ash grade of a burnt-out scene: most of the color drained, a cold cast left.
    static func ashen(_ color: SceneRGB) -> SceneRGB {
        let luminance = 0.2126 * color.red + 0.7152 * color.green + 0.0722 * color.blue
        return color.mixed(with: SceneRGB(red: luminance * 0.92, green: luminance * 0.92, blue: luminance * 0.96), by: 0.6)
    }

    /// How dark the hour is, 0 by day to 1 at night, the way the sky dims around sunset.
    static func nightness(hour: Double) -> Double {
        min(max((0.08 - sin(Double.pi * (hour - 6) / 12)) / 0.3, 0), 1)
    }
}
