import Foundation

/// The wildfire on the slope, drawn each frame: smoke drifting with the wind from the burning edge, flames in
/// clusters along the edge that climbs the serra, and embers. The burnt ground itself is static
/// (`BaturiteStaticLayer`); once the fire is out only thin smoke is left.
enum BaturiteFire {
    typealias G = BaturiteGeometry

    static func draw(on canvas: inout PixelCanvas, state: SceneState, time t: Double, skyHorizon: SceneRGB, night: Double = 0) {
        let radius = G.Burn.radius(for: state.fire)
        guard radius > 0 else { return }
        let front = burningEdge(radius: radius)
        let isOut = state.fire == .out
        let flames = state.fire.intensity
        let smoke = isOut ? SceneRGB(hex: 0x787678) : SceneRGB(hex: 0x463A3C)
        let lightSmoke = smoke.mixed(with: skyHorizon, by: 0.45)

        // The burning edge lights the slope around it, strongest at night.
        if flames > 0 {
            let glow = BaturitePalette.flameColors[1]
            for (index, point) in front.enumerated() where index % 3 == 1 {
                canvas.ellipse(x: point.x, y: point.y - 3, radiusX: 16, radiusY: 7, glow, alpha: (0.08 + night * 0.14) * flames)
            }
        }
        let ember = BaturitePalette.flameColors[1]
        for (index, point) in front.enumerated() where index % 3 == 0 {
            for puff in 0..<5 {
                let phase = (t * 0.12 + Double(puff) / 5 + Double(index) * 0.07).truncatingRemainder(dividingBy: 1)
                let p = canvas.snapped(x: point.x + phase * 70 + sin(t + Double(puff + index)) * 4, y: point.y - phase * 110)
                let alpha = (1 - phase) * (0.35 + flames * 0.4) * (isOut ? 0.6 : 1)
                // Low smoke catches the fire's light from below; higher up it fades into the sky.
                var color = phase > 0.5 ? lightSmoke : smoke
                if phase < 0.3 && flames > 0 { color = color.mixed(with: ember, by: (0.3 - phase) * (0.6 + night) * flames) }
                canvas.circle(x: p.x, y: p.y, radius: 4 + phase * 16, color, alpha: alpha)
                if phase < 0.6 {
                    canvas.circle(x: p.x - 1.5, y: p.y - 2, radius: (4 + phase * 16) * 0.55, color.mixed(with: skyHorizon, by: 0.25), alpha: alpha * 0.6)
                }
            }
        }
        guard flames > 0 else { return }

        // Flames change shape on a beat of eight a second, like hand-drawn frames, instead of melting every frame.
        let beat = BaturiteAmbient.step(t, fps: 8)
        for (index, point) in front.enumerated() {
            let alive = SceneNoise.value(point.angle * 5 + 11, beat * 0.25)
            guard alive >= 0.5 - flames * 0.3 else { continue }
            let height = (4 + flames * 18) * (0.45 + 0.55 * SceneNoise.value(Double(index) * 1.3, beat * 2.2)) * (0.6 + alive * 0.6)
            let base = canvas.snapped(x: point.x, y: point.y)
            for (layer, color) in BaturitePalette.flameColors.enumerated() {
                let h = height * (1 - Double(layer) * 0.24)
                let w = (4 + flames * 3) * (1 - Double(layer) * 0.2)
                let sway = sin(beat * 5 + Double(index + layer)) * 1.4
                canvas.polygon(tongue(x: base.x, y: base.y, width: w, height: h, sway: sway), color, hard: true)
            }
        }
        var random = SceneRandom(seed: 8)
        for i in 0..<Int(30 * flames) {
            let point = front[Int(random.next() * Double(front.count))]
            let phase = (t * (0.3 + random.next() * 0.3) + random.next()).truncatingRemainder(dividingBy: 1)
            let p = canvas.snapped(x: point.x + phase * 30 + sin(t * 3 + Double(i)) * 3, y: point.y - phase * 60)
            // Embers cool from pale yellow to orange as they rise.
            canvas.rect(x: p.x, y: p.y, width: 1.6, height: 1.6, BaturitePalette.flameColors[phase < 0.5 ? 3 : 2], alpha: 1 - phase * 0.6)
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
