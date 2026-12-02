import XCTest
@testable import OpenUsage

@MainActor
final class BaturiteAvenueTests: XCTestCase {
    private typealias Avenue = BaturiteGeometry.Avenue

    private let fortaleza = SceneTestCalendar()
    private let grid = BaturiteSceneRenderer.gridSize(width: 320, height: 560)

    private func state(month: Int, day: Int, hour: Int) -> SceneState {
        SceneState.make(now: fortaleza.date(2026, month, day, hour, 0), calendar: fortaleza.calendar, fire: .calm, season: .automatic)
    }

    private func roof(x: Double, y: Double, row: Int) -> BaturiteGeometry.Roof {
        BaturiteGeometry.Roof(x: x, y: y, width: 10, height: 5 + Double(row) * 0.9, tone: 0, lit: 0.5, isStreet: false, row: row)
    }

    func testTheMatrizStandsAtTheHeadOfTheAvenue() {
        XCTAssertEqual((BaturiteGeometry.Matriz.left + BaturiteGeometry.Matriz.right) / 2, Avenue.axisX, "the Matriz is off the avenue's axis")
        XCTAssertEqual(Avenue.apexY, BaturiteGeometry.Matriz.base, "the avenue does not start at the Matriz's door")
    }

    func testTheAvenueWidensTowardTheViewer() {
        let depths = [250.0, 300, 400, 500, 600]
        let widths = depths.map { Avenue.halfWidth(at: $0) }

        XCTAssertEqual(Avenue.halfWidth(at: Avenue.apexY - 1), 0, "the avenue starts above the Matriz's door")
        XCTAssertEqual(widths, widths.sorted(), "the avenue narrows toward the viewer")
        XCTAssertEqual(Set(widths).count, widths.count, "the avenue stops widening")
    }

    func testAHouseOnTheAxisIsOnTheAvenueAndOneFarFromItIsNot() {
        XCTAssertTrue(Avenue.covers(roof(x: Avenue.axisX - 5, y: 300, row: 8)), "a house on the axis was left standing")
        XCTAssertFalse(Avenue.covers(roof(x: 20, y: 300, row: 8)), "a house far from the avenue was removed")
        XCTAssertFalse(Avenue.covers(roof(x: Avenue.axisX - 5, y: 180, row: 1)), "a house behind the Matriz's door was removed")
    }

    func testNoHouseOfTheTownStandsOnTheAvenue() {
        let onTheAvenue = BaturiteGeometry.roofs.filter { Avenue.covers($0) }

        XCTAssertTrue(onTheAvenue.isEmpty, "\(onTheAvenue.count) houses stand on the avenue")
    }

    func testEveryRowOfTheTownKeepsHousesOnBothSidesOfTheAvenue() {
        let nearTheAvenue = BaturiteGeometry.roofs.filter { (Avenue.apexY...420).contains($0.footY) }
        let rows = Dictionary(grouping: nearTheAvenue, by: \.row)

        XCTAssertFalse(rows.isEmpty, "no house stands beside the avenue")
        for (row, roofs) in rows.sorted(by: { $0.key < $1.key }) {
            XCTAssertTrue(roofs.contains { $0.x + $0.width < Avenue.axisX }, "row \(row) lost its houses on the left")
            XCTAssertTrue(roofs.contains { $0.x > Avenue.axisX }, "row \(row) lost its houses on the right")
        }
    }

    func testTheCarKeepsToTheAvenueAlongItsWholeRun() {
        for depth in stride(from: 252.0, through: 650, by: 25) {
            XCTAssertLessThan(abs(Avenue.carLane(at: depth) - Avenue.axisX), Avenue.halfWidth(at: depth), "the car left the road at y \(depth)")
        }
    }

    func testTheAvenueIsPavedFromThePlazaDownTheMiddleOfTheTown() {
        let foreground = BaturiteSceneRenderer().staticLayers(for: state(month: 11, day: 20, hour: 15), width: grid.width, height: grid.height).foreground
        let roadway = BaturitePalette.lit(.street, by: SceneLight.at(hour: 15), fire: .calm, boost: 0.78)
        let expected = [roadway.red, roadway.green, roadway.blue].map { UInt8(($0 * 255).rounded()) }

        var checked = 0
        for py in 0..<foreground.height {
            for px in 0..<foreground.width {
                let point = foreground.point(px: px, py: py)
                guard (290.0...326).contains(point.y), abs(point.x - (Avenue.axisX + 3)) < 1.2 else { continue }
                let pixel = foreground.rgba(x: px, y: py)
                XCTAssertEqual([pixel.red, pixel.green, pixel.blue], expected, "the avenue is not paved at \(point)")
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, 5, "the test looked at too few pixels")
    }

    func testTheSaoJoaoBonfireBurnsInThePlaza() {
        let june = state(month: 6, day: 24, hour: 20)
        let front = BaturiteSceneRenderer().frame(for: june, width: grid.width, height: grid.height, time: 2).front
        let flames = Set(BaturitePalette.flameColors.map { [$0.red, $0.green, $0.blue].map { UInt8(($0 * 255).rounded()) } })

        var inThePlaza = 0
        for py in 0..<front.height {
            for px in 0..<front.width {
                let point = front.point(px: px, py: py)
                let pixel = front.rgba(x: px, y: py)
                let isFlame = pixel.alpha == 255 && flames.contains([pixel.red, pixel.green, pixel.blue])
                if isFlame, (BaturiteGeometry.Plaza.left...BaturiteGeometry.Plaza.right).contains(point.x), (250.0...272).contains(point.y) {
                    inThePlaza += 1
                }
            }
        }
        XCTAssertGreaterThan(inThePlaza, 0, "the bonfire is not in the plaza")
    }
}
