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

        BaturiteAmbient.stars(on: &canvas, night: night, time: t, clip: aboveRidge)
        clouds(state, sky: sky, time: t, clip: aboveRidge, &canvas)
        BaturiteAmbient.birds(on: &canvas, night: night, time: t, color: sky.top.mixed(with: SceneRGB(hex: 0x1E1A1C), by: 0.75))
        BaturiteAmbient.waterfall(on: &canvas, state: state, time: t)
        mist(state, sky: sky, time: t, &canvas)
        BaturiteFire.draw(on: &canvas, state: state, time: t, skyHorizon: sky.horizon, night: night)
        BaturiteAmbient.fireflies(on: &canvas, night: night, time: t, fire: state.fire)
    }

    static func front(for state: SceneState, time t: Double, canvas: inout PixelCanvas) {
        let night = BaturitePalette.nightness(hour: state.hour)
        car(on: &canvas, night: night, time: t)
        BaturiteFestivities.draw(on: &canvas, state: state, time: t, night: night)
    }

    /// A small red car driving down the road out of the plaza, its headlights on after dark.
    private static func car(on canvas: inout PixelCanvas, night: Double, time t: Double) {
        let travel = (t * 6).truncatingRemainder(dividingBy: 140)
        let p = canvas.snapped(x: 186 - travel, y: 310 + travel * 2.9)
        canvas.rect(x: p.x, y: p.y + 2, width: 9, height: 4, SceneRGB(hex: 0xC42828))
        canvas.rect(x: p.x + 2, y: p.y, width: 5, height: 2.4, SceneRGB(hex: 0x8E1C1C))
        canvas.rect(x: p.x + 3, y: p.y + 0.4, width: 3, height: 1.6, SceneRGB(hex: 0x9CC6E0).mixed(with: SceneRGB(hex: 0x202830), by: night))
        if night > 0.4 {
            canvas.rect(x: p.x - 1, y: p.y + 3, width: 1.6, height: 1.6, BaturitePalette.lamp)
            canvas.polygon([(p.x - 1, p.y + 3), (p.x - 14, p.y + 12), (p.x - 4, p.y + 15)], BaturitePalette.lamp, alpha: 0.22 * night)
        }
    }

    /// Puffy clouds drifting a pixel at a time: a shaded body with lit lobes on top.
    private static func clouds(_ state: SceneState, sky: (top: SceneRGB, horizon: SceneRGB), time t: Double,
                               clip: @escaping (Int, Int) -> Bool, _ canvas: inout PixelCanvas) {
        let rainy = state.season == .rainy
        let shade = SceneRGB(red: min(state.light.tint.red, 1), green: min(state.light.tint.green, 1), blue: min(state.light.tint.blue, 1))
        let tinted: (SceneRGB) -> SceneRGB = { SceneRGB(red: $0.red * shade.red, green: $0.green * shade.green, blue: $0.blue * shade.blue) }
        let lit = tinted((rainy ? SceneRGB(hex: 0xC4C8CC) : SceneRGB(hex: 0xFFFFFF)).mixed(with: sky.horizon, by: 0.15))
        let under = tinted((rainy ? SceneRGB(hex: 0x8A8E96) : SceneRGB(hex: 0xDCE2EA)).mixed(with: sky.top, by: 0.4))
        for i in 0..<(rainy ? 5 : 3) {
            let length = 70 + Double((i * 37) % 60)
            let drift = (Double(i * 97) + t * (2 + Double(i) * 0.6)).truncatingRemainder(dividingBy: G.width + length + 40) - length - 20
            let p = canvas.snapped(x: drift, y: 16 + Double((i * 23) % 40))
            let (x, y) = p
            canvas.ellipse(x: x + length / 2, y: y + 5, radiusX: length / 2, radiusY: 4, under, clip: clip)
            canvas.ellipse(x: x + length * 0.35, y: y + 1, radiusX: length * 0.2, radiusY: 5, lit, clip: clip)
            canvas.ellipse(x: x + length * 0.6, y: y + 2, radiusX: length * 0.16, radiusY: 4, lit, clip: clip)
            canvas.ellipse(x: x + length / 2, y: y + 4, radiusX: length * 0.42, radiusY: 2.6, lit, clip: clip)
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
            let drift = (band.x0 + t * (3 + Double(i))).truncatingRemainder(dividingBy: G.width + band.length + 40) - band.length - 20
            let p = canvas.snapped(x: drift, y: band.y)
            canvas.ellipse(x: p.x + band.length / 2, y: p.y + 3.5, radiusX: band.length / 2, radiusY: 3.5, color, alpha: min(1, amount * 1.2))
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
