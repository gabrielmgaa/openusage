import Foundation

/// The parts of the scene that move, drawn each frame into two small transparent layers: `behind` goes under
/// the town (stars, clouds, waterfall, morning mist, the wildfire), `front` over it (the car, the festivities).
enum BaturiteAnimatedLayer {
    typealias G = BaturiteGeometry

    static func behind(for state: SceneState, time t: Double, canvas: inout PixelCanvas) {
        let night = BaturitePalette.nightness(hour: state.hour)
        let sky = BaturiteStaticLayer.skyColors(for: state)
        let skyClip = BaturiteSkyClip(width: canvas.width, scale: canvas.scale, lift: canvas.lift)
        let aboveRidge: (Int, Int) -> Bool = { px, py in skyClip.isAboveRidge(px: px, py: py) }

        BaturiteAmbient.stars(on: &canvas, night: night, time: t, clip: aboveRidge)
        clouds(state, sky: sky, time: t, clip: aboveRidge, &canvas)
        BaturiteAmbient.birds(on: &canvas, night: night, time: t, color: sky.top.mixed(with: SceneRGB(hex: 0x1E1A1C), by: 0.75))
        BaturiteAmbient.waterfall(on: &canvas, state: state, time: t)
        mist(state, sky: sky, time: t, &canvas)
        BaturiteFestivities.drawInSky(on: &canvas, state: state, time: t, night: night, clip: aboveRidge)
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
        let carHalfWidth = 4.5
        let roadY = G.Avenue.apexY + 6 + travel * 2.9
        let p = canvas.snapped(x: G.Avenue.carLane(at: roadY) - carHalfWidth, y: roadY)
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
