import Foundation

/// The wildfire on the slope, drawn each frame: smoke drifting with the wind from the burning edge, flames in
/// clusters along the edge that climbs the serra, and embers. The burnt ground itself is static
/// (`BaturiteStaticLayer`); once the fire is out only thin smoke is left.
enum BaturiteFire {
    typealias G = BaturiteGeometry

    static func draw(on canvas: inout PixelCanvas, state: SceneState, time t: Double, skyHorizon: SceneRGB) {
        let radius = G.Burn.radius(for: state.fire)
        guard radius > 0 else { return }
        let front = burningEdge(radius: radius)
        let isOut = state.fire == .out
        let flames = state.fire.intensity
        let smoke = isOut ? SceneRGB(hex: 0x787678) : SceneRGB(hex: 0x463A3C)
        let lightSmoke = smoke.mixed(with: skyHorizon, by: 0.45)

        for (index, point) in front.enumerated() where index % 3 == 0 {
            for puff in 0..<6 {
                let phase = (t * 0.12 + Double(puff) / 6 + Double(index) * 0.07).truncatingRemainder(dividingBy: 1)
                let x = point.x + phase * 70 + sin(t + Double(puff + index)) * 4
                let y = point.y - phase * 110
                let alpha = (1 - phase) * (0.35 + flames * 0.4) * (isOut ? 0.6 : 1)
                canvas.circle(x: x, y: y, radius: 4 + phase * 16, phase > 0.5 ? lightSmoke : smoke, alpha: alpha)
            }
        }
        guard flames > 0 else { return }

        for (index, point) in front.enumerated() {
            let alive = SceneNoise.value(point.angle * 5 + 11, t * 0.25)
            guard alive >= 0.5 - flames * 0.3 else { continue }
            let height = (4 + flames * 18) * (0.45 + 0.55 * SceneNoise.value(Double(index) * 1.3, t * 2.2)) * (0.6 + alive * 0.6)
            for (layer, color) in BaturitePalette.flameColors.enumerated() {
                let h = height * (1 - Double(layer) * 0.24)
                let w = (4 + flames * 3) * (1 - Double(layer) * 0.2)
                let sway = sin(t * 5 + Double(index + layer)) * 1.4
                canvas.polygon(tongue(x: point.x, y: point.y, width: w, height: h, sway: sway), color)
            }
        }
        var random = SceneRandom(seed: 8)
        for i in 0..<Int(30 * flames) {
            let point = front[Int(random.next() * Double(front.count))]
            let phase = (t * (0.3 + random.next() * 0.3) + random.next()).truncatingRemainder(dividingBy: 1)
            canvas.rect(x: point.x + phase * 30 + sin(t * 3 + Double(i)) * 3, y: point.y - phase * 60, width: 1.6, height: 1.6,
                        BaturitePalette.flameColors[3])
        }
    }

    /// The upper edge of the burnt area, the part that climbs the serra, jittered so it never reads as an arc.
    static func burningEdge(radius: Double) -> [(x: Double, y: Double, angle: Double)] {
        stride(from: Double.pi * 1.02, to: Double.pi * 1.98, by: 0.07).compactMap { angle in
            let r = G.Burn.edge(angle: angle, radius: radius)
            let x = G.Burn.centerX + cos(angle) * r
            let y = G.Burn.centerY + sin(angle) * r * 0.42 + (SceneNoise.value(angle * 9, 3.3) - 0.5) * 16
            guard y > G.ridge(x) + 3, y < G.serraBase, x > -4, x < G.width + 4 else { return nil }
            return (x, y, angle)
        }
    }

    private static func tongue(x: Double, y: Double, width w: Double, height h: Double, sway: Double) -> [(x: Double, y: Double)] {
        [(x - w, y + 1), (x - w * 0.7, y - h * 0.35), (x - w * 0.3, y - h * 0.75), (x + sway, y - h),
         (x + w * 0.3, y - h * 0.75), (x + w * 0.7, y - h * 0.35), (x + w, y + 1)]
    }
}
