import Foundation

/// A seeded random sequence (mulberry32), so the scene's trees, houses and roofs land in the same place on
/// every launch.
struct SceneRandom {
    private var state: UInt32

    init(seed: UInt32) {
        state = seed
    }

    /// The next number in 0..<1.
    mutating func next() -> Double {
        state &+= 0x6D2B_79F5
        var value = state
        value = (value ^ (value >> 15)) &* (value | 1)
        value ^= value &+ ((value ^ (value >> 7)) &* (value | 61))
        return Double(value ^ (value >> 14)) / 4_294_967_296
    }
}

enum SceneNoise {
    /// Smooth value noise in 0..<1: the same `x, y` always gives the same value, and nearby points give
    /// nearby values. Ridges, the burnt area's edge and the flames' flicker are shaped by it.
    static func value(_ x: Double, _ y: Double = 0) -> Double {
        let (xi, yi) = (Int32(truncatingIfNeeded: Int(x.rounded(.down))), Int32(truncatingIfNeeded: Int(y.rounded(.down))))
        let (xf, yf) = (x - x.rounded(.down), y - y.rounded(.down))
        let (u, v) = (smooth(xf), smooth(yf))
        let top = lerp(hash(xi, yi), hash(xi &+ 1, yi), u)
        let bottom = lerp(hash(xi, yi &+ 1), hash(xi &+ 1, yi &+ 1), u)
        return lerp(top, bottom, v)
    }

    private static func hash(_ i: Int32, _ j: Int32) -> Double {
        var n = UInt32(bitPattern: i) &* 374_761_393 &+ UInt32(bitPattern: j) &* 668_265_263
        n = (n ^ (n >> 13)) &* 1_274_126_177
        return Double(n ^ (n >> 16)) / 4_294_967_296
    }

    private static func smooth(_ k: Double) -> Double { k * k * (3 - 2 * k) }
    private static func lerp(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
}
