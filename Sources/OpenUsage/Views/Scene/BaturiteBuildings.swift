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

    /// The Matriz as in the photos: white walls framed in yellow pilasters and cornices, a scrolled pediment
    /// with a cross, three arched doors under three arched windows, and two towers with arched belfries, a clock
    /// on the right one and ribbed yellow domes. At night it is floodlit warm.
    static func matriz(on canvas: inout PixelCanvas, state: SceneState, night: Bool) {
        let m = G.Matriz.self
        let flood = SceneRGB(hex: 0xFFE2A0)
        let white = night ? BaturitePalette.Base.churchWhite.color.mixed(with: flood, by: 0.35) : lit(.churchWhite, state)
        let wallShade = night ? white.mixed(with: SceneRGB(hex: 0x6A5848), by: 0.22) : lit(.churchWhite, state, boost: 0.86)
        let yellow = night ? BaturitePalette.Base.churchYellow.color.mixed(with: flood, by: 0.25) : lit(.churchYellow, state)
        let deep = night ? yellow.mixed(with: SceneRGB(hex: 0x5A3A20), by: 0.35) : lit(.churchYellowShade, state)
        let opening = night ? BaturitePalette.lamp : lit(.glass, state)
        let door = night ? BaturitePalette.lamp.mixed(with: SceneRGB(hex: 0x8A5A2A), by: 0.35) : lit(.glass, state, boost: 0.8)
        let body = (left: m.left + m.tower, right: m.right - m.tower)

        // The nave between the towers: white, framed in yellow, with a cornice under the pediment.
        canvas.rect(x: body.left, y: m.bodyTop, width: body.right - body.left, height: m.base - m.bodyTop, white)
        canvas.rect(x: body.left, y: m.bodyTop + 32, width: body.right - body.left, height: 3, yellow)
        canvas.rect(x: body.left, y: m.bodyTop, width: body.right - body.left, height: 3, yellow)
        canvas.rect(x: body.left, y: m.base - 4, width: body.right - body.left, height: 4, deep)
        let bay = (body.right - body.left) / 3
        for i in 0..<3 {
            let cx = body.left + bay * (Double(i) + 0.5)
            arch(on: &canvas, x: cx - 4.5, top: m.bodyTop + 9, width: 9, height: 15, fill: opening, frame: yellow)
            arch(on: &canvas, x: cx - 6, top: m.bodyTop + 50, width: 12, height: 42, fill: door, frame: yellow)
        }
        for i in 1..<3 { canvas.rect(x: body.left + bay * Double(i) - 1, y: m.bodyTop + 35, width: 2.2, height: m.base - m.bodyTop - 39, yellow) }

        // The scrolled pediment: yellow outline, white fill, a round window and the cross on top.
        let center = (m.left + m.right) / 2
        canvas.polygon(pediment(rise: 22), yellow)
        canvas.polygon(pediment(rise: 18, inset: 3), white)
        canvas.circle(x: center, y: m.bodyTop - 8, radius: 3.6, yellow)
        canvas.circle(x: center, y: m.bodyTop - 8, radius: 2.2, opening)
        canvas.rect(x: center - 1, y: m.bodyTop - 34, width: 2, height: 12, yellow)
        canvas.rect(x: center - 4, y: m.bodyTop - 30, width: 8, height: 2, yellow)

        for (index, towerX) in [m.left, m.right - m.tower].enumerated() {
            let w = m.tower
            canvas.rect(x: towerX, y: m.towerTop, width: w, height: m.base - m.towerTop, white)
            canvas.rect(x: towerX + w - 4, y: m.towerTop, width: 4, height: m.base - m.towerTop, wallShade)
            // Yellow pilasters on the corners and cornices dividing the storeys.
            canvas.rect(x: towerX, y: m.towerTop, width: 3, height: m.base - m.towerTop, yellow)
            canvas.rect(x: towerX + w - 3, y: m.towerTop, width: 3, height: m.base - m.towerTop, deep)
            for y in [m.towerTop - 2, m.bodyTop - 1, m.bodyTop + 32] {
                canvas.rect(x: towerX - 1.5, y: y, width: w + 3, height: 3, yellow)
            }
            canvas.rect(x: towerX, y: m.base - 4, width: w, height: 4, deep)
            // Belfry: a tall arched opening; below it a window, and the clock on the right tower.
            arch(on: &canvas, x: towerX + w / 2 - 4, top: m.towerTop + 5, width: 8, height: 18, fill: opening, frame: yellow)
            if index == 1 {
                canvas.circle(x: towerX + w / 2, y: m.bodyTop + 14, radius: 4.4, deep)
                canvas.circle(x: towerX + w / 2, y: m.bodyTop + 14, radius: 3.2, white)
                canvas.rect(x: towerX + w / 2 - 0.5, y: m.bodyTop + 11, width: 1.2, height: 3.4, door)
            } else {
                arch(on: &canvas, x: towerX + w / 2 - 3.5, top: m.bodyTop + 8, width: 7, height: 13, fill: opening, frame: yellow)
            }
            arch(on: &canvas, x: towerX + w / 2 - 3.5, top: m.bodyTop + 50, width: 7, height: 22, fill: opening, frame: yellow)
            // Octagonal drum, ribbed dome, lantern and cross.
            let drumTop = m.towerTop - 9
            canvas.rect(x: towerX + 3, y: drumTop, width: w - 6, height: 7, white)
            canvas.rect(x: towerX + 3, y: drumTop, width: w - 6, height: 1.6, yellow)
            for rib in 0..<3 { canvas.rect(x: towerX + 6 + Double(rib) * 5, y: drumTop + 2.5, width: 2, height: 3.5, opening) }
            canvas.polygon(dome(left: towerX, width: w, base: drumTop + 1, tip: m.domeTip - 3), yellow)
            canvas.polygon(dome(left: towerX + w / 2, width: (w - 2) / 2 - 1, base: drumTop + 1, tip: m.domeTip - 1), deep, alpha: 0.55)
            canvas.rect(x: towerX + w / 2 - 0.6, y: m.domeTip + 4, width: 1.2, height: drumTop - m.domeTip - 4, deep, alpha: 0.7)
            canvas.rect(x: towerX + w / 2 - 2, y: m.domeTip - 6, width: 4, height: 4, white)
            canvas.rect(x: towerX + w / 2 - 0.8, y: m.domeTip - 13, width: 1.6, height: 8, deep)
            canvas.rect(x: towerX + w / 2 - 2.6, y: m.domeTip - 11, width: 5.2, height: 1.4, deep)
        }
    }

    /// A round-headed opening with a yellow frame, as on the Matriz's doors and windows.
    private static func arch(on canvas: inout PixelCanvas, x: Double, top: Double, width w: Double, height h: Double,
                             fill: SceneRGB, frame: SceneRGB) {
        canvas.rect(x: x - 1.2, y: top + w / 2, width: w + 2.4, height: h - w / 2 + 1, frame)
        canvas.ellipse(x: x + w / 2, y: top + w / 2, radiusX: w / 2 + 1.2, radiusY: w / 2 + 1.2, frame)
        canvas.rect(x: x, y: top + w / 2, width: w, height: h - w / 2, fill)
        canvas.ellipse(x: x + w / 2, y: top + w / 2, radiusX: w / 2, radiusY: w / 2, fill)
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

    /// The scrolled pediment between the towers, `inset` points inside its outline.
    private static func pediment(rise: Double, inset: Double = 0) -> [(x: Double, y: Double)] {
        let m = G.Matriz.self
        let (from, center) = (m.left + m.tower + inset, (m.left + m.right) / 2)
        let base = m.bodyTop + 1
        let steps = 12
        let leftArc = (0...steps).map { i -> (x: Double, y: Double) in
            let k = Double(i) / Double(steps)
            // An S-curve: it rises slowly from the tower, swells, then sweeps up to the top.
            return (from + (center - from) * k, base - rise * (0.5 - 0.5 * cos(k * .pi)) - sin(k * .pi * 2) * 2.5)
        }
        let rightArc = leftArc.reversed().map { (x: 2 * center - $0.x, y: $0.y) }
        return [(from, base + 3)] + leftArc + rightArc + [(2 * center - from, base + 3)]
    }

    private static func lit(_ base: BaturitePalette.Base, _ state: SceneState, boost: Double = 1) -> SceneRGB {
        BaturitePalette.lit(base, by: state.light, fire: state.fire, boost: boost)
    }
}
