import Foundation

/// The landmarks from the photos: the chapel on the ridge, the stone Mosteiro with its blue windows and
/// imperial palms, the yellow Matriz with its two pointed domes, and the coral station with the black locomotive.
enum BaturiteBuildings {
    typealias G = BaturiteGeometry

    static func chapel(on canvas: inout PixelCanvas, state: SceneState, night: Bool) {
        let white = lit(.churchWhite, state)
        let x = 176.0, y = G.ridge(176) - 1
        canvas.rect(x: x - 4, y: y - 7, width: 8, height: 8, white)
        canvas.rect(x: x - 1, y: y - 13, width: 2, height: 7, white)
        canvas.rect(x: x - 3, y: y - 11, width: 6, height: 1.6, white)
        if night { canvas.rect(x: x - 1, y: y - 5, width: 2, height: 3, BaturitePalette.lamp) }
    }

    static func mosteiro(on canvas: inout PixelCanvas, state: SceneState, night: Bool) {
        let m = G.Mosteiro.self
        canvas.rect(x: m.x - 6, y: m.y + 4, width: 14, height: m.height - 4, lit(.churchYellow, state, boost: 0.92))
        canvas.rect(x: m.x, y: m.y, width: m.width, height: m.height, lit(.stone, state))
        canvas.rect(x: m.x, y: m.y - 3, width: m.width, height: 3, lit(.monasteryRoof, state))
        for row in 0..<3 {
            for column in 0..<13 {
                let glows = night && ((row * 13 + column) * 7919) % 10 < 4
                canvas.rect(x: m.x + 3 + Double(column) * 7, y: m.y + 3 + Double(row) * 7, width: 3, height: 4,
                            glows ? BaturitePalette.lamp : lit(.windowBlue, state))
            }
        }
        for palm in G.palms {
            canvas.rect(x: palm.x, y: palm.crown, width: 1.6, height: palm.height + 18, lit(.trunk, state))
            for leaf in 0..<7 {
                let angle = Double.pi + Double(leaf) / 6 * Double.pi
                canvas.ellipse(x: palm.x + cos(angle) * 6, y: palm.crown + sin(angle) * 3 + 1, radiusX: 5, radiusY: 1.8, lit(.palm, state))
            }
        }
    }

    static func matriz(on canvas: inout PixelCanvas, state: SceneState, night: Bool) {
        let m = G.Matriz.self
        let spot = SceneRGB(hex: 0xFFE2A0)
        let yellow = night ? BaturitePalette.Base.churchYellow.color.mixed(with: spot, by: 0.35) : lit(.churchYellow, state)
        let white = night ? BaturitePalette.Base.churchWhite.color.mixed(with: spot, by: 0.3) : lit(.churchWhite, state)
        let shade = night ? yellow.mixed(with: SceneRGB(red: 0.24, green: 0.16, blue: 0.12), by: 0.3) : lit(.churchYellowShade, state)
        let window = night ? BaturitePalette.lamp : lit(.glass, state)

        canvas.rect(x: m.left, y: m.bodyTop, width: m.right - m.left, height: m.base - m.bodyTop, yellow)
        for towerX in [m.left, m.right - m.tower] {
            canvas.rect(x: towerX, y: m.towerTop, width: m.tower, height: m.base - m.towerTop, yellow)
            canvas.rect(x: towerX, y: m.towerTop, width: 2.4, height: m.base - m.towerTop, white)
            canvas.rect(x: towerX + m.tower - 2.4, y: m.towerTop, width: 2.4, height: m.base - m.towerTop, white)
            canvas.rect(x: towerX - 1, y: m.towerTop - 2, width: m.tower + 2, height: 3, white)
            canvas.rect(x: towerX - 1, y: 168, width: m.tower + 2, height: 2.4, white)
            canvas.rect(x: towerX + 7, y: m.towerTop + 7, width: 8, height: 12, window)
            canvas.polygon(dome(left: towerX, width: m.tower, base: m.towerTop - 2, tip: m.domeTip), yellow)
            canvas.rect(x: towerX + m.tower / 2 - 0.8, y: m.domeTip - 7, width: 1.6, height: 7, white)
        }
        canvas.polygon(pediment(), white)
        let center = (m.left + m.right) / 2
        canvas.rect(x: center - 0.9, y: m.bodyTop - 28, width: 1.8, height: 10, white)
        canvas.rect(x: center - 3.5, y: m.bodyTop - 25, width: 7, height: 1.6, white)
        canvas.rect(x: m.left + m.tower, y: 176, width: m.right - m.left - 2 * m.tower, height: 2.4, white)
        for i in 0..<3 {
            canvas.rect(x: m.left + m.tower + 8 + Double(i) * 13, y: 184, width: 6, height: 14, window)
        }
        canvas.circle(x: m.right - m.tower / 2, y: 156, radius: 3.4, white)
        canvas.rect(x: m.left + m.tower + 2, y: 212, width: m.right - m.left - 2 * m.tower - 4, height: 2, shade)
    }

    static func station(on canvas: inout PixelCanvas, state: SceneState, night: Bool) {
        canvas.rect(x: 250, y: 330, width: 96, height: 46, lit(.coral, state))
        canvas.rect(x: 250, y: 326, width: 96, height: 5, lit(.coralShade, state))
        for i in 0..<5 {
            let arch = night ? BaturitePalette.lamp : lit(.churchWhite, state)
            canvas.rect(x: 257 + Double(i) * 18, y: 344, width: 8, height: 22, arch)
        }
        canvas.rect(x: 176, y: 368, width: 62, height: 10, lit(.rock, state))
        canvas.rect(x: 180, y: 350, width: 46, height: 18, lit(.locomotive, state))
        canvas.rect(x: 214, y: 338, width: 7, height: 14, lit(.locomotive, state))
        canvas.rect(x: 180, y: 362, width: 46, height: 3, lit(.locomotiveRed, state))
    }

    /// A pointed bell dome: wide at the tower's top, curving in to a tip.
    private static func dome(left: Double, width: Double, base: Double, tip: Double) -> [(x: Double, y: Double)] {
        let steps = 8
        let leftSide = (0...steps).map { i -> (x: Double, y: Double) in
            let k = Double(i) / Double(steps)
            return (left + 1 + (width / 2 - 1) * k * k, base - (base - tip) * k)
        }
        let rightSide = leftSide.reversed().map { (x: 2 * (left + width / 2) - $0.x, y: $0.y) }
        return leftSide + rightSide
    }

    /// The scrolled white pediment between the towers.
    private static func pediment() -> [(x: Double, y: Double)] {
        let m = G.Matriz.self
        let (from, to, center) = (m.left + m.tower, m.right - m.tower, (m.left + m.right) / 2)
        let steps = 10
        let leftArc = (0...steps).map { i -> (x: Double, y: Double) in
            let k = Double(i) / Double(steps)
            return (from + (center - from) * k, m.bodyTop - 18 * sin(k * .pi / 2))
        }
        let rightArc = leftArc.reversed().map { (x: 2 * center - $0.x, y: $0.y) }
        return leftArc + rightArc
    }

    private static func lit(_ base: BaturitePalette.Base, _ state: SceneState, boost: Double = 1) -> SceneRGB {
        BaturitePalette.lit(base, by: state.light, fire: state.fire, boost: boost)
    }
}
