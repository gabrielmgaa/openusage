import XCTest
@testable import OpenUsage

/// A normal build, the shipped one included, shows the scene the live clock and the live fire. Only the energy
/// probe build (`ENERGY_PROBE=1 script/build_and_run.sh`) pins them.
final class EnergyProbeTests: XCTestCase {
    #if !ENERGY_PROBE
    func testTheSceneShowsTheLiveClockWithoutTheProbe() {
        let before = Date()
        let shown = EnergyProbe.sceneNow()
        let after = Date()

        XCTAssertGreaterThanOrEqual(shown, before)
        XCTAssertLessThanOrEqual(shown, after)
    }

    func testTheSceneShowsTheLiveFireWithoutTheProbe() {
        let liveFires: [SceneFire] = [.calm, .flame(intensity: 0.4), .blaze(intensity: 1), .out]

        for liveFire in liveFires {
            XCTAssertEqual(EnergyProbe.sceneFire(liveFire), liveFire)
        }
    }
    #endif
}
