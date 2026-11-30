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
