import XCTest
@testable import OpenUsage

/// The wildfire's bands from the top limit's share used: calm below 80%, a flame up to 94%, a blaze from 95%,
/// and out once the limit is used up. The intensity climbs inside each band.
final class SceneFireTests: XCTestCase {
    func testTheFireBandsFollowTheUsedPercent() {
        let cases: [(used: Int, fire: SceneFire)] = [
            (0, .calm), (79, .calm), (80, .flame(intensity: 0.30)), (87, .flame(intensity: 0.46)), (94, .flame(intensity: 0.62)),
            (95, .blaze(intensity: 0.86)), (99, .blaze(intensity: 1.0)), (100, .blaze(intensity: 1.0)),
        ]

        for testCase in cases {
            let fire = SceneFire(top: SceneFire.Reading(usedPercent: testCase.used, isUsedUp: false))
            XCTAssertEqual(fire.band, testCase.fire.band, "used: \(testCase.used)")
            XCTAssertEqual(fire.intensity, testCase.fire.intensity, accuracy: 0.001, "used: \(testCase.used)")
        }
    }

    func testNoTopLimitMeansNoFireAndAUsedUpLimitPutsItOut() {
        XCTAssertEqual(SceneFire(top: nil), .calm)
        XCTAssertEqual(SceneFire(top: SceneFire.Reading(usedPercent: 100, isUsedUp: true)), .out)
        XCTAssertEqual(SceneFire.out.intensity, 0, "an out fire still burns")
    }

    func testTheMenuBarFlameShowsFromEightyPercentAndWhileTheFireIsOut() {
        XCTAssertFalse(SceneFire.calm.isAlerting)
        XCTAssertTrue(SceneFire.flame(intensity: 0.3).isAlerting)
        XCTAssertTrue(SceneFire.blaze(intensity: 1).isAlerting)
        XCTAssertTrue(SceneFire.out.isAlerting)
    }

    func testTheHottestPinnedLimitSetsTheFire() {
        let reading = { (used: Int, out: Bool) in SceneFire.Reading(usedPercent: used, isUsedUp: out) }
        let cases: [([SceneFire.Reading], String, String)] = [
            ([], "calm", "nothing pinned"),
            ([reading(43, false), reading(4, false)], "calm", "your 96% / 43% left strip"),
            ([reading(20, false), reading(85, false), reading(60, false)], "flame", "the most used limit wins, wherever it sits"),
            ([reading(97, false), reading(100, true)], "out", "a used-up limit outranks one at 97%"),
        ]
        for (readings, band, message) in cases {
            XCTAssertEqual(SceneFire(hottestOf: readings).band, band, message)
        }
    }

    func testTheMenuBarFlameNeedsTheSceneOnAndUsageVisible() {
        let blaze = SceneFire.blaze(intensity: 1)
        XCTAssertTrue(blaze.showsMenuBarFlame(sceneEnabled: true, concealing: false))
        XCTAssertFalse(blaze.showsMenuBarFlame(sceneEnabled: false, concealing: false), "the flame shows with the scene off")
        XCTAssertFalse(blaze.showsMenuBarFlame(sceneEnabled: true, concealing: true), "the flame shows while usage is hidden for screen sharing")
        XCTAssertFalse(SceneFire.calm.showsMenuBarFlame(sceneEnabled: true, concealing: false))
        XCTAssertTrue(SceneFire(top: SceneFire.Reading(usedPercent: 80, isUsedUp: false)).showsMenuBarFlame(sceneEnabled: true, concealing: false), "no flame at 80%")
        XCTAssertFalse(SceneFire(top: SceneFire.Reading(usedPercent: 79, isUsedUp: false)).showsMenuBarFlame(sceneEnabled: true, concealing: false), "a flame at 79%")
    }
}

private extension SceneFire {
    var band: String {
        switch self {
        case .calm: "calm"
        case .flame: "flame"
        case .blaze: "blaze"
        case .out: "out"
        }
    }
}
