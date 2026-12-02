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
        BaturiteBuildings.station(on: &canvas, state: state, night: night)
        plaza(state, night: night, &canvas)
        avenueFurniture(state, night: night, &canvas)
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

    /// The serra with form: a hazier range behind, gullies running down it in shadow, each crown shaded on the
    /// side away from the sun and lit on the side toward it, granite showing through, and the rock face with the
    /// waterfall.
    private static func serra(_ state: SceneState, _ canvas: inout PixelCanvas) {
        let horizon = skyColors(for: state).horizon
        let far = BaturitePalette.lit(.farRange, by: state.light, fire: state.fire)
        canvas.polygon(profile({ G.farRidge($0) - 7 + sin($0 / 37) * 3 }, bottom: 200), far.mixed(with: horizon, by: 0.6))
        canvas.polygon(profile(G.farRidge, bottom: 200), far.mixed(with: horizon, by: 0.35))
        canvas.polygon(profile(G.ridge, bottom: 200), lit(.forestDeep, state))
        let burnt = G.Burn.radius(for: state.fire)
        let sunny = state.light.tint.red > 0.7
        let green: [BaturitePalette.Base] = [.forestDeep, .forest, .forestLight, .forestSun]
        let dry: [BaturitePalette.Base] = [.dryDeep, .dry, .dryLight, .dryPale]
        let shadowTint = SceneRGB(hex: 0x0E2414)
        for crown in G.crowns {
            let lower = crown.y > G.dryLine(crown.x)
            let isBurnt = G.Burn.contains(x: crown.x, y: crown.y, radius: burnt)
            let gully = G.gullyDepth(x: crown.x, y: crown.y)
            let palette = state.season == .dry && lower ? dry : green
            // Crowns in a gully sit lower in tone; the ones on a spur catch more light.
            let tone = max(0, min(0.999, crown.tone - gully * 0.55))
            let base: BaturitePalette.Base = if isBurnt {
                crown.tone < 0.6 ? .charred : .burnt
            } else if palette == dry {
                dry[Int(tone * 4)]
            } else {
                green[min(3, Int(tone * 3.3))]
            }
            let body = lit(base, state)
            if !isBurnt {
                canvas.circle(x: crown.x - crown.size * 0.25, y: crown.y + crown.size * 0.3, radius: crown.size,
                              body.mixed(with: shadowTint, by: 0.35 + gully * 0.2))
            }
            canvas.circle(x: crown.x, y: crown.y, radius: crown.size * 0.92, body)
            if !isBurnt && crown.highlight > 0.45 && sunny && gully < 0.5 {
                let light: BaturitePalette.Base = palette == dry ? .dryPale : .forestSun
                canvas.circle(x: crown.x + crown.size * 0.3, y: crown.y - crown.size * 0.35, radius: crown.size * 0.42,
                              lit(light, state, boost: 1.06))
            }
        }
        for rock in G.outcrops where !G.Burn.contains(x: rock.x, y: rock.y, radius: burnt) {
            canvas.polygon([(rock.x - rock.size, rock.y + rock.size * 0.5), (rock.x - rock.size * 0.4, rock.y - rock.size * 0.6),
                            (rock.x + rock.size * 0.5, rock.y - rock.size * 0.4), (rock.x + rock.size, rock.y + rock.size * 0.5)],
                           lit(.rock, state))
            canvas.polygon([(rock.x - rock.size * 0.4, rock.y - rock.size * 0.6), (rock.x + rock.size * 0.5, rock.y - rock.size * 0.4),
                            (rock.x + rock.size * 0.2, rock.y)], lit(.rockLight, state))
        }
        canvas.polygon([(328, 118), (348, 113), (354, 154), (324, 158)], lit(.rock, state))
        canvas.polygon([(328, 118), (338, 116), (334, 156), (324, 158)], lit(.rock, state, boost: 0.8))
        canvas.polygon([(342, 116), (348, 113), (352, 140)], lit(.rockLight, state))
    }

    private static func slopeHouses(_ state: SceneState, night: Bool, _ canvas: inout PixelCanvas) {
        let walls: [BaturitePalette.Base] = [.wall, .wallPink, .wallYellow, .wall]
        for house in G.slopeHouses {
            canvas.rect(x: house.x, y: house.y, width: house.width, height: 4.5, lit(walls[house.wall], state))
            canvas.rect(x: house.x - 1, y: house.y - 2.4, width: house.width + 2, height: 2.6, lit(.roof, state))
            if night && house.lit > 0.35 { canvas.rect(x: house.x + 2, y: house.y + 1.4, width: 2, height: 2, BaturitePalette.lamp) }
        }
    }

    /// The town in rows: each house a pastel facade with a door and a window under its terracotta roof, the
    /// roof lit along its ridge and shadowed at the eave. At night the windows light up.
    private static func town(_ state: SceneState, night: Bool, _ canvas: inout PixelCanvas) {
        canvas.rect(x: 0, y: G.townTop, width: G.width, height: canvas.logicalHeight - G.townTop, lit(.street, state))
        let tones: [BaturitePalette.Base] = [.roofDeep, .roof, .roofLight]
        let walls: [BaturitePalette.Base] = [.wall, .wallPink, .wallYellow, .wall, .wallBlue]
        let glass = lit(.glass, state, boost: 0.9)
        for roof in G.roofs where !roof.isStreet && roof.y < canvas.logicalHeight {
            let wallHeight = roof.wallHeight
            let wallTop = roof.y + roof.height
            let wall = lit(walls[Int(roof.lit * 97) % walls.count], state)
            canvas.rect(x: roof.x + 0.6, y: wallTop, width: roof.width - 1.2, height: wallHeight, wall)
            canvas.rect(x: roof.x + 0.6, y: wallTop, width: roof.width - 1.2, height: 1, wall.mixed(with: SceneRGB(hex: 0x3A2A22), by: 0.3))
            let windowLit = night && roof.lit > 0.45
            if wallHeight > 3.4 {
                let doorWidth = min(3, roof.width * 0.18)
                canvas.rect(x: roof.x + roof.width * 0.25, y: wallTop + wallHeight * 0.3, width: doorWidth, height: wallHeight * 0.7, glass)
                canvas.rect(x: roof.x + roof.width * 0.6, y: wallTop + wallHeight * 0.3, width: min(3, roof.width * 0.2), height: max(1.4, wallHeight * 0.35),
                            windowLit ? BaturitePalette.lamp : glass)
            } else if windowLit {
                canvas.rect(x: roof.x + roof.width * 0.4, y: wallTop + 0.6, width: 2, height: 2, BaturitePalette.lamp)
            }
            canvas.rect(x: roof.x, y: roof.y, width: roof.width, height: roof.height, lit(tones[roof.tone], state))
            canvas.rect(x: roof.x, y: roof.y, width: roof.width, height: max(1.4, roof.height * 0.3),
                        lit(roof.tone == 2 ? .roofLight : .roof, state, boost: 1.1))
            canvas.rect(x: roof.x, y: roof.y + roof.height - 1.2, width: roof.width, height: 1.2, lit(.roofDeep, state, boost: 0.75))
        }
    }

    /// The plaza before the Matriz: paving, garden beds, shade trees and lamp posts lit at night.
    private static func plaza(_ state: SceneState, night: Bool, _ canvas: inout PixelCanvas) {
        let plazaLeft = G.Plaza.left
        canvas.rect(x: plazaLeft, y: G.Plaza.top, width: G.Plaza.right - plazaLeft, height: G.Plaza.bottom - G.Plaza.top, lit(.plaza, state))
        for x in stride(from: plazaLeft + 2, to: G.Plaza.right, by: 9) {
            canvas.rect(x: x, y: 250, width: 0.9, height: 34, lit(.street, state, boost: 1.05), alpha: 0.5)
        }
        for bed in [(plazaLeft + 4, 46.0), (plazaLeft + 142, 64.0)] {
            canvas.rect(x: bed.0, y: 266, width: bed.1, height: 7, lit(.forest, state))
            canvas.rect(x: bed.0, y: 272, width: bed.1, height: 1.4, lit(.churchWhite, state, boost: 0.9))
        }
        avenueRoad(state, &canvas)
        obelisk(x: plazaLeft + 86, state, &canvas)
        for lamp in [plazaLeft + 18, plazaLeft + 64, plazaLeft + 120, plazaLeft + 166, plazaLeft + 202] {
            canvas.rect(x: lamp, y: 254, width: 1.2, height: 18, lit(.locomotive, state))
            canvas.rect(x: lamp - 1, y: 252, width: 3.2, height: 2.6, night ? BaturitePalette.lamp : lit(.churchWhite, state, boost: 0.8))
            if night { canvas.circle(x: lamp + 0.6, y: 254, radius: 7, BaturitePalette.lamp, alpha: 0.16) }
        }
        for tree in [(plazaLeft + 10, 258.0, 8.0), (plazaLeft + 34, 261.0, 7.0), (plazaLeft + 150, 259.0, 8.0), (plazaLeft + 190, 260.0, 9.0)] {
            canvas.rect(x: tree.0 - 0.8, y: tree.1, width: 1.8, height: 12, lit(.trunk, state, boost: 0.8))
            canvas.ellipse(x: tree.0, y: tree.1 - 2, radiusX: tree.2, radiusY: tree.2 * 0.75, lit(.forest, state))
            canvas.ellipse(x: tree.0 - tree.2 * 0.25, y: tree.1 - 3.5, radiusX: tree.2 * 0.7, radiusY: tree.2 * 0.5, lit(.forestLight, state))
            canvas.ellipse(x: tree.0 - tree.2 * 0.4, y: tree.1 - 5, radiusX: tree.2 * 0.3, radiusY: tree.2 * 0.22, lit(.forestSun, state))
        }
        for leaf in 0..<9 {
            let angle = Double.pi * 0.9 + Double(leaf) / 8 * Double.pi * 1.2
            canvas.ellipse(x: 352 + cos(angle) * 16, y: 430 + sin(angle) * 8, radiusX: 14, radiusY: 3.5, lit(.palm, state))
        }
        canvas.rect(x: 351, y: 430, width: 3, height: 110, lit(.trunk, state))
    }

    private static func avenueOutline(from top: Double, to bottom: Double, margin: Double = 0) -> [(x: Double, y: Double)] {
        let topReach = G.Avenue.halfWidth(at: top) + margin
        let bottomReach = G.Avenue.halfWidth(at: bottom) + margin
        let axis = G.Avenue.axisX
        return [(axis - topReach, top), (axis + topReach, top), (axis + bottomReach, bottom), (axis - bottomReach, bottom)]
    }

    private static func avenueRoad(_ state: SceneState, _ canvas: inout PixelCanvas) {
        let top = G.Avenue.apexY
        let bottom = canvas.logicalHeight
        canvas.polygon(avenueOutline(from: top, to: bottom, margin: 1.8), lit(.plaza, state, boost: 1.04))
        canvas.polygon(avenueOutline(from: top, to: bottom), lit(.street, state, boost: 0.78))

        var dashY = top + 8
        var dashLength = 6.0
        while dashY < bottom {
            canvas.rect(x: G.Avenue.axisX - 0.6, y: dashY, width: 1.2, height: dashLength * 0.55, lit(.plaza, state))
            dashY += dashLength
            dashLength *= 1.12
        }
    }

    private static func obelisk(x: Double, _ state: SceneState, _ canvas: inout PixelCanvas) {
        canvas.rect(x: x - 4, y: 266, width: 8, height: 3, lit(.churchYellowShade, state))
        canvas.rect(x: x - 3, y: 263, width: 6, height: 3, lit(.churchYellow, state))
        canvas.polygon([(x - 1.8, 263), (x + 1.8, 263), (x + 1.1, 241), (x - 1.1, 241)], lit(.wall, state))
        canvas.polygon([(x - 1.1, 241), (x + 1.1, 241), (x, 237)], lit(.wall, state, boost: 1.05))
    }

    private static func avenueFurniture(_ state: SceneState, night: Bool, _ canvas: inout PixelCanvas) {
        let depths = stride(from: 300.0, to: canvas.logicalHeight, by: 46)
        for (row, depth) in depths.enumerated() {
            let size = 0.6 + (depth - G.Avenue.apexY) / 300
            for (sideIndex, side) in [-1.0, 1.0].enumerated() {
                let x = G.Avenue.axisX + side * (G.Avenue.halfWidth(at: depth) + 5 * size)
                if (row + sideIndex).isMultiple(of: 2) {
                    royalPalm(x: x, baseY: depth, size: size, state, &canvas)
                } else {
                    lampPost(x: x, baseY: depth, size: size, state, night: night, &canvas)
                }
            }
        }
    }

    private static func royalPalm(x: Double, baseY: Double, size: Double, _ state: SceneState, _ canvas: inout PixelCanvas) {
        let crownY = baseY - 34 * size
        canvas.rect(x: x - 0.8 * size, y: crownY, width: 1.6 * size, height: 34 * size, lit(.trunk, state, boost: 1.1))
        for (frondX, frondY) in [(-8.0, 2.5), (-4.5, 0.5), (0.0, -1.0), (4.5, 0.5), (8.0, 2.5)] {
            canvas.ellipse(x: x + frondX * size, y: crownY + frondY * size, radiusX: 5.5 * size, radiusY: 1.5 * size, lit(.palm, state))
        }
        canvas.ellipse(x: x, y: crownY - 1.5 * size, radiusX: 3 * size, radiusY: 1.2 * size, lit(.palm, state, boost: 1.3))
    }

    private static func lampPost(x: Double, baseY: Double, size: Double, _ state: SceneState, night: Bool, _ canvas: inout PixelCanvas) {
        canvas.rect(x: x - 0.5 * size, y: baseY - 18 * size, width: size, height: 18 * size, lit(.locomotive, state))
        canvas.rect(x: x - 1.6 * size, y: baseY - 19.5 * size, width: 3.2 * size, height: 2.2 * size,
                    night ? BaturitePalette.lamp : lit(.churchWhite, state, boost: 0.8))
        if night { canvas.circle(x: x, y: baseY - 18 * size, radius: 8 * size, BaturitePalette.lamp, alpha: 0.16) }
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
