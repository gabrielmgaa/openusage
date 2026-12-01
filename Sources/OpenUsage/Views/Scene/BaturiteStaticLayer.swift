import Foundation

/// The parts of the scene that only change with the light, the season and how much has burnt. Drawn once per
/// change and reused every frame: the background (sky, sun or moon, serra, slope) goes under the moving parts,
/// the foreground (town, Matriz, plaza, station) over them.
enum BaturiteStaticLayer {
    typealias G = BaturiteGeometry

    static func background(for state: SceneState, canvas: inout PixelCanvas) {
        let night = BaturitePalette.nightness(hour: state.hour) > 0.5
        sky(state, &canvas)
        skyBody(state, &canvas)
        serra(state, &canvas)
        BaturiteBuildings.chapel(on: &canvas, state: state, night: night)
        BaturiteBuildings.mosteiro(on: &canvas, state: state, night: night)
        slopeHouses(state, night: night, &canvas)
    }

    static func foreground(for state: SceneState, canvas: inout PixelCanvas) {
        let night = BaturitePalette.nightness(hour: state.hour) > 0.5
        town(state, night: night, &canvas)
        plaza(state, &canvas)
        BaturiteBuildings.station(on: &canvas, state: state, night: night)
        BaturiteBuildings.matriz(on: &canvas, state: state, night: night)
        groundShade(state, &canvas)
    }

    /// The sky's two ends after the weather: overcast in the rains, orange with smoke while the slope burns,
    /// grey once the fire is out.
    static func skyColors(for state: SceneState) -> (top: SceneRGB, horizon: SceneRGB) {
        var (top, horizon) = (state.light.skyTop, state.light.skyHorizon)
        let night = BaturitePalette.nightness(hour: state.hour)
        if state.season == .rainy && night < 0.6 {
            top = top.mixed(with: SceneRGB(hex: 0x969EA8), by: 0.45)
            horizon = horizon.mixed(with: SceneRGB(hex: 0xCDD0D2), by: 0.35)
        }
        let smoke = state.fire == .out ? 0.4 : state.fire.intensity
        top = top.mixed(with: SceneRGB(hex: 0x78463C), by: smoke * 0.35)
        horizon = horizon.mixed(with: SceneRGB(hex: 0xE88046), by: smoke * 0.55)
        if state.fire == .out {
            top = top.mixed(with: SceneRGB(hex: 0x6E6C70), by: 0.6)
            horizon = horizon.mixed(with: SceneRGB(hex: 0xA09C96), by: 0.6)
        }
        return (top, horizon)
    }

    private static func sky(_ state: SceneState, _ canvas: inout PixelCanvas) {
        let (top, horizon) = skyColors(for: state)
        canvas.fill(horizon)
        // Flat bands from the panel's top to the serra, as a poster's sky.
        let bands = 10, step = (96 + G.skyLift) / Double(bands)
        for band in 0..<bands {
            canvas.rect(x: 0, y: Double(band) * step - G.skyLift, width: G.width, height: step + 1,
                        top.mixed(with: horizon, by: Double(band) / Double(bands - 1)))
        }
    }

    private static func skyBody(_ state: SceneState, _ canvas: inout PixelCanvas) {
        let (top, horizon) = skyColors(for: state)
        let (arc, isSun): (Double, Bool) = switch state.skyBody {
        case .sun(let arc): (arc, true)
        case .moon(let arc): (arc, false)
        }
        guard (0...1).contains(arc) else { return }
        // The sun and the moon cross the right half of the sky, clear of the clock on the left.
        let x = G.width * (0.46 + 0.46 * arc), y = 92 - sin(Double.pi * arc) * 66
        if isSun && state.season == .rainy {
            canvas.circle(x: x, y: y, radius: 14, horizon.mixed(with: SceneRGB(hex: 0xFFFAEB), by: 0.4))
            return
        }
        let low = min(max(1 - sin(Double.pi * arc) * 1.8, 0), 1)
        let disc = isSun ? SceneRGB(hex: 0xFFF6D6).mixed(with: SceneRGB(hex: 0xFFBE78), by: low) : SceneRGB(hex: 0xF4EED6)
        if isSun { canvas.circle(x: x, y: y, radius: 24, horizon.mixed(with: disc, by: 0.35)) }
        canvas.circle(x: x, y: y, radius: 13, disc)
        if !isSun { canvas.circle(x: x + 5, y: y - 3, radius: 11, top) }
    }

    private static func serra(_ state: SceneState, _ canvas: inout PixelCanvas) {
        let horizon = skyColors(for: state).horizon
        let far = BaturitePalette.lit(.farRange, by: state.light, fire: state.fire).mixed(with: horizon, by: 0.35)
        canvas.polygon(profile(G.farRidge, bottom: 200), far)
        canvas.polygon(profile(G.ridge, bottom: 200), lit(.forestDeep, state))
        let burnt = G.Burn.radius(for: state.fire)
        let sunny = state.light.tint.red > 0.7
        let green: [BaturitePalette.Base] = [.forestDeep, .forest, .forestLight, .forestSun]
        let dry: [BaturitePalette.Base] = [.dryDeep, .dry, .dryLight, .dryPale]
        for crown in G.crowns {
            let lower = crown.y > G.dryLine(crown.x)
            let isBurnt = G.Burn.contains(x: crown.x, y: crown.y, radius: burnt)
            let base: BaturitePalette.Base = if isBurnt {
                crown.tone < 0.6 ? .charred : .burnt
            } else if state.season == .dry && lower {
                dry[Int(crown.tone * 4)]
            } else {
                green[min(3, Int(crown.tone * 3.3))]
            }
            canvas.circle(x: crown.x, y: crown.y, radius: crown.size, lit(base, state))
            if !isBurnt && crown.highlight > 0.6 && sunny {
                let light: BaturitePalette.Base = state.season == .dry && lower ? .dryPale : .forestSun
                canvas.circle(x: crown.x - crown.size * 0.3, y: crown.y - crown.size * 0.35, radius: crown.size * 0.45, lit(light, state, boost: 1.08))
            }
        }
        canvas.polygon([(330, 120), (346, 116), (352, 152), (326, 156)], lit(.rock, state))
        canvas.rect(x: 333, y: 124, width: 9, height: 28, lit(.rockLight, state))
    }

    private static func slopeHouses(_ state: SceneState, night: Bool, _ canvas: inout PixelCanvas) {
        let walls: [BaturitePalette.Base] = [.wall, .wallPink, .wallYellow, .wall]
        for house in G.slopeHouses {
            canvas.rect(x: house.x, y: house.y, width: house.width, height: 4.5, lit(walls[house.wall], state))
            canvas.rect(x: house.x - 1, y: house.y - 2.4, width: house.width + 2, height: 2.6, lit(.roof, state))
            if night && house.lit > 0.35 { canvas.rect(x: house.x + 2, y: house.y + 1.4, width: 2, height: 2, BaturitePalette.lamp) }
        }
    }

    private static func town(_ state: SceneState, night: Bool, _ canvas: inout PixelCanvas) {
        canvas.rect(x: 0, y: G.townTop, width: G.width, height: canvas.logicalHeight - G.townTop, lit(.street, state))
        let tones: [BaturitePalette.Base] = [.roofDeep, .roof, .roofLight]
        for roof in G.roofs where !roof.isStreet && roof.y < canvas.logicalHeight {
            canvas.rect(x: roof.x, y: roof.y, width: roof.width, height: roof.height, lit(tones[roof.tone], state))
            canvas.rect(x: roof.x, y: roof.y, width: roof.width, height: max(1.4, roof.height * 0.3),
                        lit(roof.tone == 2 ? .roofLight : .roof, state, boost: 1.1))
            if night && roof.lit > 0.55 {
                canvas.rect(x: roof.x + roof.width * 0.4, y: roof.y + roof.height * 0.6, width: 2, height: 2, BaturitePalette.lamp)
            }
        }
    }

    private static func plaza(_ state: SceneState, _ canvas: inout PixelCanvas) {
        canvas.rect(x: 150, y: 246, width: 210, height: 40, lit(.plaza, state))
        canvas.rect(x: 150, y: 286, width: 222, height: 24, lit(.street, state))
        canvas.polygon([(150, 310), (200, 310), (120, 540), (40, 540)], lit(.street, state))
        canvas.rect(x: 236, y: 254, width: 6, height: 14, lit(.churchWhite, state))
        canvas.rect(x: 238.2, y: 246, width: 1.6, height: 9, lit(.churchWhite, state))
        for leaf in 0..<9 {
            let angle = Double.pi * 0.9 + Double(leaf) / 8 * Double.pi * 1.2
            canvas.ellipse(x: 352 + cos(angle) * 16, y: 430 + sin(angle) * 8, radiusX: 14, radiusY: 3.5, lit(.palm, state))
        }
        canvas.rect(x: 351, y: 430, width: 3, height: 110, lit(.trunk, state))
    }

    /// The near town fades into shadow toward the panel's bottom, where the cards sit, so no bright empty ground
    /// shows under them and the glass stays dark.
    private static func groundShade(_ state: SceneState, _ canvas: inout PixelCanvas) {
        let (start, end) = (330.0, max(canvas.logicalHeight, 331))
        let dusk = SceneRGB(hex: 0x1C1410)
        let steps = 14, step = (end - start) / Double(steps)
        for i in 0..<steps {
            canvas.rect(x: 0, y: start + Double(i) * step, width: G.width, height: step, dusk,
                        alpha: 0.7 * Double(i + 1) / Double(steps))
        }
    }

    private static func profile(_ height: (Double) -> Double, bottom: Double) -> [(x: Double, y: Double)] {
        [(-2, bottom)] + stride(from: -2.0, through: G.width + 2, by: 2).map { (x: $0, y: height($0)) } + [(G.width + 2, bottom)]
    }

    private static func lit(_ base: BaturitePalette.Base, _ state: SceneState, boost: Double = 1) -> SceneRGB {
        BaturitePalette.lit(base, by: state.light, fire: state.fire, boost: boost)
    }
}
