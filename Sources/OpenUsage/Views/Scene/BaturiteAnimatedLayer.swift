import Foundation

/// The parts of the scene that move, drawn each frame into two small transparent layers: `behind` goes under
/// the town (stars, clouds, waterfall, morning mist, the wildfire), `front` over it (the car, the festivities).
enum BaturiteAnimatedLayer {
    typealias G = BaturiteGeometry

    static func behind(for state: SceneState, time t: Double, canvas: inout PixelCanvas) {
        let night = BaturitePalette.nightness(hour: state.hour)
        let sky = BaturiteStaticLayer.skyColors(for: state)
        let probe = canvas
        let aboveRidge: (Int, Int) -> Bool = { px, py in let p = probe.point(px: px, py: py); return p.y < G.ridge(p.x) }

        if night > 0.2 {
            var random = SceneRandom(seed: 4)
            for i in 0..<40 {
                let (x, y, speed) = (random.next() * G.width, random.next() * (70 + G.skyLift) - G.skyLift, 0.6 + random.next())
                if sin(t * speed + Double(i)) > -0.2 {
                    canvas.rect(x: x, y: y, width: 1.4, height: 1.4, SceneRGB(hex: 0xF5F0DC), alpha: night, clip: aboveRidge)
                }
            }
        }
        clouds(state, sky: sky, time: t, clip: aboveRidge, &canvas)
        for y in stride(from: 118.0, to: 154, by: 3) {
            canvas.rect(x: 337 + (sin(y * 0.7 + t * 6) * 1.2).rounded(), y: y, width: 2.4, height: 2.4,
                        BaturitePalette.lit(.water, by: state.light, fire: state.fire))
        }
        mist(state, sky: sky, time: t, &canvas)
        BaturiteFire.draw(on: &canvas, state: state, time: t, skyHorizon: sky.horizon)
    }

    static func front(for state: SceneState, time t: Double, canvas: inout PixelCanvas) {
        let night = BaturitePalette.nightness(hour: state.hour)
        let carX = 186 - (t * 6).truncatingRemainder(dividingBy: 140)
        canvas.rect(x: carX, y: 310 + (186 - carX) * 2.9, width: 8, height: 5, SceneRGB(hex: 0xC42828))
        BaturiteFestivities.draw(on: &canvas, state: state, time: t, night: night)
    }

    private static func clouds(_ state: SceneState, sky: (top: SceneRGB, horizon: SceneRGB), time t: Double,
                               clip: @escaping (Int, Int) -> Bool, _ canvas: inout PixelCanvas) {
        let rainy = state.season == .rainy
        let shade = SceneRGB(red: min(state.light.tint.red, 1), green: min(state.light.tint.green, 1), blue: min(state.light.tint.blue, 1))
        let tinted: (SceneRGB) -> SceneRGB = { SceneRGB(red: $0.red * shade.red, green: $0.green * shade.green, blue: $0.blue * shade.blue) }
        let light = tinted(SceneRGB(hex: 0xFFFFFF).mixed(with: sky.horizon, by: 0.2))
        let heavy = tinted((rainy ? SceneRGB(hex: 0x969AA0) : SceneRGB(hex: 0xFAFAF8)).mixed(with: sky.top, by: 0.35))
        for i in 0..<(rainy ? 5 : 2) {
            let length = 90 + Double((i * 37) % 70)
            let x = (Double(i * 97) + t * (2 + Double(i) * 0.6)).truncatingRemainder(dividingBy: G.width + length + 40) - length - 20
            let y = 16 + Double((i * 23) % 40)
            let color = i % 2 == 1 ? heavy : light
            canvas.ellipse(x: x + length / 2, y: y + 4.5, radiusX: length / 2, radiusY: 4.5, color, clip: clip)
            canvas.ellipse(x: x + length * 0.45, y: y - 1.5, radiusX: length * 0.25, radiusY: 5, color, clip: clip)
        }
    }

    /// Morning mist crossing the serra; in the rains a thinner veil stays all day.
    private static func mist(_ state: SceneState, sky: (top: SceneRGB, horizon: SceneRGB), time t: Double, _ canvas: inout PixelCanvas) {
        let morning = max(0, 1 - abs(state.hour - 7) / 2.2) * (state.season == .rainy ? 1 : 0.6)
        let amount = max(morning, state.season == .rainy ? 0.35 : 0)
        guard amount > 0.05 else { return }
        let color = SceneRGB(hex: 0xF4F4F0).mixed(with: sky.horizon, by: 0.25)
        let bands: [(y: Double, x0: Double, length: Double)] = [(84, 40, 180), (116, 210, 160), (142, 20, 120)]
        for (i, band) in bands.enumerated() {
            let x = (band.x0 + t * (3 + Double(i))).truncatingRemainder(dividingBy: G.width + band.length + 40) - band.length - 20
            canvas.ellipse(x: x + band.length / 2, y: band.y + 3.5, radiusX: band.length / 2, radiusY: 3.5, color, alpha: min(1, amount * 1.2))
        }
    }
}

/// The town's dates, drawn into the scene: bunting, a bonfire and paper lanterns for São João, lights on the
/// Matriz and a star on the serra at Christmas, string lights over the plaza on Friday night.
enum BaturiteFestivities {
    typealias G = BaturiteGeometry

    static func draw(on canvas: inout PixelCanvas, state: SceneState, time t: Double, night: Double) {
        switch state.festivity {
        case .none: return
        case .saoJoao: saoJoao(&canvas, time: t)
        case .christmas: christmas(&canvas, time: t)
        case .fridayNight: if night > 0.3 { fridayLights(&canvas, time: t) }
        }
    }

    private static func saoJoao(_ canvas: inout PixelCanvas, time t: Double) {
        let colors = [SceneRGB(hex: 0xE63946), SceneRGB(hex: 0xFFC828), SceneRGB(hex: 0x28A0DC), SceneRGB(hex: 0x3CB45A), SceneRGB(hex: 0xF07828)]
        for line in 0..<3 {
            for i in 0..<26 {
                let x = 150 + Double(i) * 8.5
                let y = 222 + Double(line) * 14 + sin(Double(i) / 25 * .pi) * 6 + sin(t * 2 + Double(i + line)) * 0.6
                canvas.polygon([(x, y), (x + 6, y), (x + 3, y + 5)], colors[(i + line) % 5])
            }
        }
        let flicker = Double(Int(t * 8) % 3) - 1
        canvas.rect(x: 300, y: 270, width: 10, height: 3, BaturitePalette.Base.burnt.color)
        for (i, color) in BaturitePalette.flameColors.reversed().prefix(3).enumerated() {
            canvas.polygon([(301 + Double(i), 270), (305 + flicker, 258 + Double(i) * 3), (309 - Double(i), 270)], color)
        }
        for lantern in 0..<3 {
            let y = 150 - (t * 5 + Double(lantern) * 40).truncatingRemainder(dividingBy: 150)
            let x = 60 + Double(lantern) * 110 + sin(t + Double(lantern)) * 6
            canvas.rect(x: x, y: y, width: 5, height: 7, SceneRGB(hex: 0xFF963C))
            canvas.rect(x: x + 1.5, y: y + 7, width: 2, height: 2, SceneRGB(hex: 0xFFE678))
        }
    }

    private static func christmas(_ canvas: inout PixelCanvas, time t: Double) {
        let m = G.Matriz.self
        var points: [(Double, Double)] = []
        for y in stride(from: m.towerTop, to: m.base, by: 6) { points += [(m.left - 1, y), (m.right, y)] }
        for x in stride(from: m.left, to: m.right, by: 6) { points.append((x, m.bodyTop - 2)) }
        let colors = [SceneRGB(hex: 0xFF4646), SceneRGB(hex: 0x50DC78), SceneRGB(hex: 0xFFDC5A), SceneRGB(hex: 0x5AA0FF)]
        for (i, point) in points.enumerated() where (i + Int(t * 2)) % 3 != 0 {
            canvas.rect(x: point.0, y: point.1, width: 1.8, height: 1.8, colors[i % 4])
        }
        let (cx, cy, size) = (255.0, G.ridge(255) - 10, 6 + sin(t * 3) * 0.6)
        let star = (0..<10).map { i -> (x: Double, y: Double) in
            let angle = -Double.pi / 2 + Double(i) * .pi / 5
            let r = i % 2 == 1 ? size * 0.45 : size
            return (cx + cos(angle) * r, cy + sin(angle) * r)
        }
        canvas.polygon(star, SceneRGB(hex: 0xFFE26E))
    }

    private static func fridayLights(_ canvas: inout PixelCanvas, time t: Double) {
        let colors = [SceneRGB(hex: 0xFFD682), SceneRGB(hex: 0xFFB45A)]
        for line in 0..<2 {
            for i in 0..<24 where (i + Int(t * 3)) % 4 != 0 {
                canvas.rect(x: 152 + Double(i) * 9, y: 228 + Double(line) * 16 + sin(Double(i) / 23 * .pi) * 5,
                            width: 1.8, height: 1.8, colors[(i + line) % 2])
            }
        }
    }
}
