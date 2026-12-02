import Foundation

/// The town's dates, drawn into the scene. In the sky behind the serra: fireworks at New Year. Over the town:
/// bunting, a bonfire and paper lanterns for São João; lights on the Matriz, a tree in the plaza and a star on
/// the serra at Christmas; confetti and streamers at Carnival; green and yellow bunting and the flag on
/// 7 September; string lights over the plaza on Friday night. Small things change on a beat, as the rest of
/// the scene does.
enum BaturiteFestivities {
    typealias G = BaturiteGeometry

    /// The parts that belong behind the serra and the town.
    static func drawInSky(on canvas: inout PixelCanvas, state: SceneState, time t: Double, night: Double,
                          clip: @escaping (Int, Int) -> Bool) {
        if state.festivity == .newYear { fireworks(&canvas, time: t, night: night, clip: clip) }
    }

    /// The parts over the town.
    static func draw(on canvas: inout PixelCanvas, state: SceneState, time t: Double, night: Double) {
        switch state.festivity {
        case .none, .newYear: return
        case .saoJoao: saoJoao(&canvas, time: t)
        case .christmas: christmas(&canvas, time: t, night: night)
        case .carnival: carnival(&canvas, time: t)
        case .independence: independence(&canvas, time: t)
        case .fridayNight: if night > 0.3 { fridayLights(&canvas, time: t) }
        }
    }

    // MARK: - New Year

    /// Four shells taking turns: a trail climbs, bursts into a ring of sparks that spreads, falls and fades.
    private static func fireworks(_ canvas: inout PixelCanvas, time t: Double, night: Double, clip: @escaping (Int, Int) -> Bool) {
        let colors = [SceneRGB(hex: 0xFFD23C), SceneRGB(hex: 0xFF5A6E), SceneRGB(hex: 0x7CE0FF), SceneRGB(hex: 0xB4FF8C), SceneRGB(hex: 0xFFFFFF)]
        let beat = BaturiteAmbient.step(t, fps: 12)
        let period = 3.2
        for shell in 0..<4 {
            let local = beat + Double(shell) * period / 4
            let round = Int(local / period)
            let k = local.truncatingRemainder(dividingBy: period) / period
            let seed = round * 7 + shell * 13
            let x = 40 + Double((seed * 53) % 290), top = -24 + Double((seed * 29) % 50)
            let color = colors[seed % colors.count]
            if k < 0.25 {
                let rise = k / 0.25
                let p = canvas.snapped(x: x, y: 150 - (150 - top) * rise)
                canvas.rect(x: p.x, y: p.y, width: 1.4, height: 2.8, SceneRGB(hex: 0xFFE6B4), alpha: 0.9, clip: clip)
                continue
            }
            let burst = (k - 0.25) / 0.75
            let spread = 1 - pow(1 - burst, 3)
            let fade = 1 - burst
            for spark in 0..<14 {
                let angle = Double(spark) / 14 * 2 * .pi + Double(seed)
                let radius = 4 + spread * 26
                let p = canvas.snapped(x: x + cos(angle) * radius, y: top + sin(angle) * radius * 0.85 + burst * burst * 10)
                canvas.rect(x: p.x, y: p.y, width: 1.6, height: 1.6, color, alpha: fade, clip: clip)
                if burst < 0.6 {
                    let tail = canvas.snapped(x: x + cos(angle) * radius * 0.7, y: top + sin(angle) * radius * 0.6 + burst * burst * 8)
                    canvas.rect(x: tail.x, y: tail.y, width: 1.4, height: 1.4, color, alpha: fade * 0.45, clip: clip)
                }
            }
            // A burst lights the sky around it for a moment.
            if burst < 0.2 { canvas.circle(x: x, y: top, radius: 30, color, alpha: (0.2 - burst) * 0.4 * night, clip: clip) }
        }
    }

    // MARK: - São João

    private static func saoJoao(_ canvas: inout PixelCanvas, time t: Double) {
        let colors = [SceneRGB(hex: 0xE63946), SceneRGB(hex: 0xFFC828), SceneRGB(hex: 0x28A0DC), SceneRGB(hex: 0x3CB45A), SceneRGB(hex: 0xF07828)]
        bunting(&canvas, colors: colors, time: t, lines: 3)
        let beat = BaturiteAmbient.step(t, fps: 8)
        let flicker = Double(Int(beat * 8) % 3) - 1
        let bonfireLeft = G.Plaza.left + 148
        canvas.rect(x: bonfireLeft, y: 270, width: 14, height: 3, BaturitePalette.Base.trunk.color)
        canvas.rect(x: bonfireLeft + 2, y: 267, width: 10, height: 3, BaturitePalette.Base.burnt.color)
        for (i, color) in BaturitePalette.flameColors.reversed().prefix(3).enumerated() {
            let (leftBase, tip, rightBase) = (bonfireLeft + 2 + Double(i) * 1.5, bonfireLeft + 7 + flicker, bonfireLeft + 12 - Double(i) * 1.5)
            canvas.polygon([(leftBase, 268), (tip, 253 + Double(i) * 4), (rightBase, 268)], color, hard: true)
        }
        for lantern in 0..<3 {
            let rise = (t * 5 + Double(lantern) * 40).truncatingRemainder(dividingBy: 150)
            let p = canvas.snapped(x: 60 + Double(lantern) * 110 + sin(t + Double(lantern)) * 6, y: 150 - rise)
            canvas.rect(x: p.x, y: p.y, width: 5, height: 7, SceneRGB(hex: 0xFF963C))
            canvas.rect(x: p.x + 1, y: p.y + 1.5, width: 3, height: 3, SceneRGB(hex: 0xFFD27A))
            canvas.rect(x: p.x + 1.5, y: p.y + 7, width: 2, height: 2, SceneRGB(hex: 0xFFE678))
        }
    }

    // MARK: - Christmas

    private static func christmas(_ canvas: inout PixelCanvas, time t: Double, night: Double) {
        let m = G.Matriz.self
        let beat = Int(BaturiteAmbient.step(t, fps: 2) * 2)
        let colors = [SceneRGB(hex: 0xFF4646), SceneRGB(hex: 0x50DC78), SceneRGB(hex: 0xFFDC5A), SceneRGB(hex: 0x5AA0FF)]
        // Lights along both towers' outer edges, up the pediment and around each dome.
        var points: [(Double, Double)] = []
        for y in stride(from: m.towerTop, to: m.base, by: 6) { points += [(m.left - 1, y), (m.right, y)] }
        for i in 0...10 {
            let k = Double(i) / 10, from = m.left + m.tower, center = (m.left + m.right) / 2
            let y = m.bodyTop - 22 * (0.5 - 0.5 * cos(k * .pi))
            points += [(from + (center - from) * k, y - 1), (2 * center - from - (center - from) * k, y - 1)]
        }
        for towerX in [m.left, m.right - m.tower] { points += [(towerX + 2, m.towerTop - 10), (towerX + m.tower - 3, m.towerTop - 10)] }
        for (i, point) in points.enumerated() where (i + beat) % 3 != 0 {
            canvas.rect(x: point.0, y: point.1, width: 1.8, height: 1.8, colors[i % 4])
        }
        // A tree in the plaza with blinking lights and a star.
        let (tx, base) = (G.Plaza.left + 178, 284.0)
        canvas.polygon([(tx - 13, base), (tx, base - 30), (tx + 13, base)], SceneRGB(hex: 0x1F6B3A), hard: true)
        canvas.polygon([(tx - 9, base - 12), (tx, base - 30), (tx + 9, base - 12)], SceneRGB(hex: 0x2F8A4A), hard: true)
        canvas.rect(x: tx - 1.5, y: base, width: 3, height: 3, BaturitePalette.Base.trunk.color)
        for i in 0..<9 where (i + beat) % 2 == 0 {
            let row = Double(i / 3), col = Double(i % 3) - 1
            canvas.rect(x: tx + col * (4 + row * 3), y: base - 22 + row * 7, width: 1.8, height: 1.8, colors[(i + 2) % 4])
        }
        star(&canvas, x: tx, y: base - 31, size: 3.4 + Double(beat % 2) * 0.6)
        let serraStarX = 300.0
        star(&canvas, x: serraStarX, y: G.ridge(serraStarX) - 10, size: 6 + Double(beat % 2) * 0.8)
        if night > 0.4 { canvas.circle(x: serraStarX, y: G.ridge(serraStarX) - 10, radius: 12, SceneRGB(hex: 0xFFE26E), alpha: 0.12) }
    }

    private static func star(_ canvas: inout PixelCanvas, x cx: Double, y cy: Double, size: Double) {
        let points = (0..<10).map { i -> (x: Double, y: Double) in
            let angle = -Double.pi / 2 + Double(i) * .pi / 5
            let r = i % 2 == 1 ? size * 0.45 : size
            return (cx + cos(angle) * r, cy + sin(angle) * r)
        }
        canvas.polygon(points, SceneRGB(hex: 0xFFE26E), hard: true)
    }

    // MARK: - Carnival

    /// Confetti drifting down over the plaza and streamers strung between the lamps.
    private static func carnival(_ canvas: inout PixelCanvas, time t: Double) {
        let colors = [SceneRGB(hex: 0xFF3C8C), SceneRGB(hex: 0xFFD23C), SceneRGB(hex: 0x3CC8FF), SceneRGB(hex: 0x8CE650), SceneRGB(hex: 0xB45AFF)]
        let beat = BaturiteAmbient.step(t, fps: 8)
        for line in 0..<3 {
            for i in 0..<30 {
                let x = G.Plaza.left - 4 + Double(i) * 7.5
                let y = 222 + Double(line) * 13 + sin(Double(i) / 29 * .pi) * 7 + sin(beat * 2 + Double(i + line * 3)) * 0.8
                canvas.rect(x: x, y: y, width: 2, height: 1.6, colors[(i + line * 2) % colors.count])
            }
        }
        var random = SceneRandom(seed: 29)
        for i in 0..<46 {
            let (x0, speed, offset) = (G.Plaza.left - 10 + random.next() * 232, 8 + random.next() * 8, random.next() * 120)
            let fall = (beat * speed + offset).truncatingRemainder(dividingBy: 120)
            let p = canvas.snapped(x: x0 + sin(beat * 1.5 + Double(i)) * 4, y: 200 + fall)
            // Pieces turn as they fall: wide, then on edge.
            let flat = Int(beat * 4 + Double(i)) % 2 == 0
            canvas.rect(x: p.x, y: p.y, width: flat ? 2.2 : 1.2, height: flat ? 1.2 : 2.2, colors[i % colors.count])
        }
    }

    // MARK: - 7 September

    private static func independence(_ canvas: inout PixelCanvas, time t: Double) {
        let green = SceneRGB(hex: 0x009C3B), yellow = SceneRGB(hex: 0xFFDF00), blue = SceneRGB(hex: 0x002776)
        bunting(&canvas, colors: [green, yellow, green, yellow, blue], time: t, lines: 2)
        // The flag on a pole in the plaza, its cloth waving a pixel at a time.
        let (poleX, poleTop) = (G.Plaza.left + 156, 226.0)
        canvas.rect(x: poleX, y: poleTop, width: 1.4, height: 60, BaturitePalette.Base.churchWhite.color)
        let beat = BaturiteAmbient.step(t, fps: 6)
        let (w, h) = (24.0, 16.0)
        let column = 1 / canvas.scale
        var x = 0.0
        while x < w {
            let wave = canvas.snapped(x: 0, y: sin(beat * 3 - x / 6) * 1.4 * (x / w)).y
            let top = poleTop + 1 + wave
            canvas.rect(x: poleX + 1.4 + x, y: top, width: column, height: h, green)
            let mid = abs(x - w / 2) / (w / 2)
            let diamond = (1 - mid) * (h / 2 - 2)
            if diamond > 0.4 { canvas.rect(x: poleX + 1.4 + x, y: top + h / 2 - diamond, width: column, height: diamond * 2, yellow) }
            if mid < 0.36 { canvas.rect(x: poleX + 1.4 + x, y: top + h / 2 - 3.4, width: column, height: 6.8, blue) }
            x += column
        }
    }

    // MARK: - Friday night and shared pieces

    private static func fridayLights(_ canvas: inout PixelCanvas, time t: Double) {
        let colors = [SceneRGB(hex: 0xFFD682), SceneRGB(hex: 0xFFB45A)]
        let beat = Int(BaturiteAmbient.step(t, fps: 3) * 3)
        for line in 0..<2 {
            for i in 0..<24 where (i + beat) % 4 != 0 {
                canvas.rect(x: G.Plaza.left + 2 + Double(i) * 9, y: 228 + Double(line) * 16 + sin(Double(i) / 23 * .pi) * 5,
                            width: 1.8, height: 1.8, colors[(i + line) % 2])
            }
        }
    }

    /// Strings of little triangular flags across the plaza, swaying on a slow beat.
    private static func bunting(_ canvas: inout PixelCanvas, colors: [SceneRGB], time t: Double, lines: Int) {
        let beat = BaturiteAmbient.step(t, fps: 4)
        for line in 0..<lines {
            for i in 0..<26 {
                let x = G.Plaza.left + Double(i) * 8.5
                let y = 222 + Double(line) * 14 + sin(Double(i) / 25 * .pi) * 6 + sin(beat * 2 + Double(i + line)) * 0.6
                canvas.polygon([(x, y), (x + 6, y), (x + 3, y + 5)], colors[(i + line) % colors.count], hard: true)
            }
        }
    }
}
