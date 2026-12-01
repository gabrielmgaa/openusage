import Foundation

/// The small life of the scene, drawn each frame behind the town: twinkling stars and a rare shooting star, the
/// waterfall's falling streaks, birds by day and fireflies by night. Everything steps whole pixels on a slow beat
/// (`step`), the way hand-animated pixel art holds its frames, so nothing shimmers between frames.
enum BaturiteAmbient {
    typealias G = BaturiteGeometry

    /// Time held to a beat of `fps` frames a second: small things change on twos or fours, not every frame.
    static func step(_ t: Double, fps: Double) -> Double { (t * fps).rounded(.down) / fps }

    static func stars(on canvas: inout PixelCanvas, night: Double, time t: Double, clip: @escaping (Int, Int) -> Bool) {
        guard night > 0.2 else { return }
        let beat = step(t, fps: 4)
        var random = SceneRandom(seed: 4)
        for i in 0..<44 {
            let (x, y, speed) = (random.next() * G.width, random.next() * (70 + G.skyLift) - G.skyLift, 0.6 + random.next())
            // Three brightness levels instead of on and off, so a star breathes rather than blinks.
            let level = (sin(beat * speed + Double(i)) + 1) / 2
            let alpha = night * (level < 0.33 ? 0.35 : level < 0.66 ? 0.7 : 1)
            let star = SceneRGB(hex: i % 7 == 0 ? 0xFFE6B4 : 0xF5F0DC)
            let p = canvas.snapped(x: x, y: y)
            canvas.rect(x: p.x, y: p.y, width: 1.4, height: 1.4, star, alpha: alpha, clip: clip)
            // A few bright ones get a small cross when they peak.
            if i % 9 == 0 && level > 0.75 {
                let arm = 1 / canvas.scale
                canvas.rect(x: p.x - arm, y: p.y, width: 1.4, height: 1.4, star, alpha: alpha * 0.45, clip: clip)
                canvas.rect(x: p.x + arm, y: p.y, width: 1.4, height: 1.4, star, alpha: alpha * 0.45, clip: clip)
                canvas.rect(x: p.x, y: p.y - arm, width: 1.4, height: 1.4, star, alpha: alpha * 0.45, clip: clip)
                canvas.rect(x: p.x, y: p.y + arm, width: 1.4, height: 1.4, star, alpha: alpha * 0.45, clip: clip)
            }
        }
        shootingStar(on: &canvas, night: night, time: t, clip: clip)
    }

    /// Once every 23 seconds, for under a second, a streak crosses the upper sky.
    private static func shootingStar(on canvas: inout PixelCanvas, night: Double, time t: Double, clip: @escaping (Int, Int) -> Bool) {
        guard night > 0.6 else { return }
        let period = 23.0, length = 0.7
        let local = t.truncatingRemainder(dividingBy: period)
        guard local < length else { return }
        let k = step(local, fps: 12) / length
        let pass = Int(t / period)
        let startX = 60 + Double((pass * 97) % 200), startY = -30 + Double((pass * 31) % 30)
        for trail in 0..<5 {
            let back = max(0, k - Double(trail) * 0.05)
            let p = canvas.snapped(x: startX + back * 90, y: startY + back * 34)
            canvas.rect(x: p.x, y: p.y, width: 1.6, height: 1.6, SceneRGB(hex: 0xFFF8E6),
                        alpha: night * (1 - Double(trail) * 0.2) * (1 - k * 0.5), clip: clip)
        }
    }

    /// The waterfall on the rock: a column of water with light streaks falling down it and foam at its foot.
    static func waterfall(on canvas: inout PixelCanvas, state: SceneState, time t: Double) {
        let water = BaturitePalette.lit(.water, by: state.light, fire: state.fire)
        let deep = water.mixed(with: BaturitePalette.lit(.rock, by: state.light, fire: state.fire), by: 0.45)
        let (x, top, bottom) = (335.0, 118.0, 154.0)
        canvas.rect(x: x, y: top, width: 6, height: bottom - top, deep)
        let pixel = 1 / canvas.scale
        let fall = step(t, fps: 8) * 14
        for streak in 0..<4 {
            let column = x + Double(streak % 3) * pixel
            let y = top + (fall + Double(streak) * 9).truncatingRemainder(dividingBy: bottom - top)
            canvas.rect(x: column, y: y, width: 1.4, height: min(6, bottom - y), water)
        }
        let beat = Int(step(t, fps: 6) * 6)
        for foam in 0..<3 {
            let wobble = Double((beat + foam * 2) % 3) - 1
            canvas.rect(x: x - 2 + Double(foam) * 3.5, y: bottom - 2 + wobble * pixel * 0.5, width: 2.4, height: 2.2, water)
        }
    }

    /// Three birds crossing the sky by day, wings up and down on a slow beat.
    static func birds(on canvas: inout PixelCanvas, night: Double, time t: Double, color: SceneRGB) {
        guard night < 0.3 else { return }
        let pixel = 1 / canvas.scale
        for bird in 0..<3 {
            let span = G.width + 80
            let x = (Double(bird) * 37 + t * (7 + Double(bird))).truncatingRemainder(dividingBy: span) - 40
            let y = 40 + Double(bird) * 9 + sin(t * 0.6 + Double(bird)) * 4
            let p = canvas.snapped(x: x, y: y)
            let up = Int(step(t, fps: 4) * 4 + Double(bird)) % 2 == 0
            canvas.rect(x: p.x, y: p.y, width: 1.4, height: 1.4, color)
            canvas.rect(x: p.x - pixel, y: p.y + (up ? -pixel : 0), width: 1.4, height: 1.4, color)
            canvas.rect(x: p.x + pixel, y: p.y + (up ? -pixel : 0), width: 1.4, height: 1.4, color)
        }
    }

    /// Fireflies over the forest at night, each blinking on its own slow rhythm.
    static func fireflies(on canvas: inout PixelCanvas, night: Double, time t: Double, fire: SceneFire) {
        guard night > 0.6, fire.intensity < 0.5, fire != .out else { return }
        let beat = step(t, fps: 6)
        var random = SceneRandom(seed: 17)
        for i in 0..<14 {
            let baseX = random.next() * G.width, baseY = 120 + random.next() * 50
            let glow = SceneNoise.value(Double(i) * 3.1, beat * 0.7)
            guard glow > 0.55 else { continue }
            let x = baseX + sin(beat * 0.5 + Double(i)) * 6
            let y = baseY + cos(beat * 0.4 + Double(i) * 1.7) * 3
            guard y > G.ridge(x) + 2 else { continue }
            let p = canvas.snapped(x: x, y: y)
            canvas.rect(x: p.x, y: p.y, width: 1.4, height: 1.4, SceneRGB(hex: 0xD8F27A), alpha: min(1, (glow - 0.55) * 4) * night)
        }
    }
}
