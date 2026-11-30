import XCTest
@testable import OpenUsage

/// The Baturité scene is drawn on a small pixel grid and reacts inside the landscape: the dry season browns the
/// lower slope, the wildfire leaves burnt ground that grows with it and stays once it is out, and the town's
/// windows light up at night. Its still parts are drawn once per change and reused.
@MainActor
final class BaturiteSceneRendererTests: XCTestCase {
    private let fortaleza = SceneTestCalendar()
    private let grid = BaturiteSceneRenderer.gridSize(width: PanelWidth.points, height: 560)

    private func state(month: Int = 11, hour: Int = 15, minute: Int = 0, fire: SceneFire = .calm,
                       season: SceneSeasonSetting = .automatic) -> SceneState {
        SceneState.make(now: fortaleza.date(2026, month, 20, hour, minute), calendar: fortaleza.calendar, fire: fire, season: season)
    }

    /// Pixels of `colors`, optionally inside a region given in the scene's logical points.
    private func count(_ canvas: PixelCanvas, matching colors: [SceneRGB], belowY maxY: Double? = nil,
                       inside region: (x: ClosedRange<Double>, y: ClosedRange<Double>)? = nil) -> Int {
        let targets = Set(colors.map { [UInt8(($0.red * 255).rounded()), UInt8(($0.green * 255).rounded()), UInt8(($0.blue * 255).rounded())] })
        let rows = Int(((maxY ?? canvas.logicalHeight) * canvas.scale).rounded(.down))
        var found = 0
        for y in 0..<min(rows, canvas.height) {
            for x in 0..<canvas.width {
                if let region, !(region.x.contains(Double(x) / canvas.scale) && region.y.contains(Double(y) / canvas.scale)) { continue }
                let p = canvas.rgba(x: x, y: y)
                if p.alpha == 255, targets.contains([p.red, p.green, p.blue]) { found += 1 }
            }
        }
        return found
    }

    func testTheSceneIsDrawnOnTheSmallPixelGrid() {
        XCTAssertEqual(grid.width, 136, "340 pt at 0.4 pixels a point")
        XCTAssertEqual(grid.height, 224)
        let background = BaturiteSceneRenderer().staticLayers(for: state(), width: grid.width, height: grid.height).background

        var colors = Set<[UInt8]>()
        for y in 0..<background.height {
            for x in 0..<background.width {
                let p = background.rgba(x: x, y: y)
                XCTAssertEqual(p.alpha, 255, "the background has a hole at \(x),\(y)")
                colors.insert([p.red, p.green, p.blue])
            }
        }
        XCTAssertGreaterThan(colors.count, 20, "the scene is nearly blank")
    }

    func testTheStaticLayerIsRedrawnOnlyWhenTheLightOrSceneChanges() {
        let renderer = BaturiteSceneRenderer()
        _ = renderer.frame(for: state(hour: 15, minute: 0), width: grid.width, height: grid.height, time: 0)
        _ = renderer.frame(for: state(hour: 15, minute: 1), width: grid.width, height: grid.height, time: 1)
        XCTAssertEqual(renderer.staticRenderCount, 1, "a minute inside the same light step redrew the scene")

        _ = renderer.frame(for: state(hour: 15, minute: 1, season: .rainy), width: grid.width, height: grid.height, time: 2)
        XCTAssertEqual(renderer.staticRenderCount, 2, "a season change kept the old scene")

        _ = renderer.frame(for: state(hour: 15, minute: 6, season: .rainy), width: grid.width, height: grid.height, time: 3)
        XCTAssertEqual(renderer.staticRenderCount, 3, "a new light step kept the old light")
    }

    func testTheBurntSlopeGrowsWithTheFireAndStaysWhenItGoesOut() {
        func burnt(_ fire: SceneFire) -> Int {
            let scene = state(fire: fire)
            let layers = BaturiteSceneRenderer().staticLayers(for: scene, width: grid.width, height: grid.height)
            let ground = [BaturitePalette.Base.charred, .burnt].map { BaturitePalette.lit($0, by: scene.light, fire: fire) }
            return count(layers.background, matching: ground, belowY: BaturiteGeometry.serraBase)
        }
        let (calm, flame, blaze, out) = (burnt(.calm), burnt(.flame(intensity: 0.3)), burnt(.blaze(intensity: 1)), burnt(.out))

        XCTAssertEqual(calm, 0, "the slope is burnt with no fire")
        XCTAssertGreaterThan(flame, 0, "a flame burnt nothing")
        XCTAssertGreaterThan(blaze, flame, "a blaze burnt no more than a flame")
        XCTAssertGreaterThanOrEqual(out, blaze, "the burnt ground shrank once the fire was out")
    }

    func testTheDrySeasonBrownsTheLowerSlope() {
        func dryGround(_ season: SceneSeasonSetting) -> Int {
            let scene = state(season: season)
            let background = BaturiteSceneRenderer().staticLayers(for: scene, width: grid.width, height: grid.height).background
            let dry = [BaturitePalette.Base.dryDeep, .dry, .dryLight, .dryPale].map { BaturitePalette.lit($0, by: scene.light, fire: .calm) }
            return count(background, matching: dry, belowY: BaturiteGeometry.serraBase)
        }

        XCTAssertEqual(dryGround(.rainy), 0, "the rains left brown ground")
        XCTAssertGreaterThan(dryGround(.dry), 100, "the dry season kept the slope green")
    }

    func testWindowsLightUpOnlyAtNight() {
        let lamp = [BaturitePalette.lamp]
        let town = (x: 0.0...(BaturiteGeometry.Matriz.left - 1), y: BaturiteGeometry.townTop...300.0)
        let matriz = (x: BaturiteGeometry.Matriz.left...BaturiteGeometry.Matriz.right, y: BaturiteGeometry.Matriz.towerTop...BaturiteGeometry.Matriz.base)
        func lamps(hour: Int) -> (slope: Int, town: Int, matriz: Int) {
            let layers = BaturiteSceneRenderer().staticLayers(for: state(hour: hour), width: grid.width, height: grid.height)
            return (count(layers.background, matching: lamp), count(layers.foreground, matching: lamp, inside: town),
                    count(layers.foreground, matching: lamp, inside: matriz))
        }

        let noon = lamps(hour: 12), night = lamps(hour: 21)
        XCTAssertEqual(noon.slope + noon.town + noon.matriz, 0, "lamps are on at noon")
        XCTAssertGreaterThan(night.slope, 0, "the houses on the slope and the Mosteiro stayed dark")
        XCTAssertGreaterThan(night.town, 0, "the town's windows stayed dark")
        XCTAssertGreaterThan(night.matriz, 0, "the Matriz stayed dark")
    }

    func testTheFlamesDrawOnlyWhileTheSlopeBurns() {
        func flamePixels(_ fire: SceneFire) -> Int {
            let frame = BaturiteSceneRenderer().frame(for: state(fire: fire), width: grid.width, height: grid.height, time: 2)
            return count(frame.behind, matching: BaturitePalette.flameColors)
        }

        XCTAssertEqual(flamePixels(.calm), 0)
        XCTAssertEqual(flamePixels(.out), 0, "an out fire still has flames")
        XCTAssertGreaterThan(flamePixels(.blaze(intensity: 1)), flamePixels(.flame(intensity: 0.3)), "a blaze is no bigger than a flame")
    }
}

/// The popover's width in points, the width the scene is drawn for.
private enum PanelWidth {
    static let points: Double = 340
}
