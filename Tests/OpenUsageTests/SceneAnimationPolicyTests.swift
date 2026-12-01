import XCTest
@testable import OpenUsage

/// The scene moves only while someone can see it and nothing asks for stillness: the popover shown, the scene
/// on, Reduce Motion off and the Mac out of Low Power Mode.
final class SceneAnimationPolicyTests: XCTestCase {
    func testTheSceneMovesOnlyWhileShownAndNothingAsksForStillness() {
        for shown in [true, false] {
            for enabled in [true, false] {
                for reduceMotion in [true, false] {
                    for lowPower in [true, false] {
                        XCTAssertEqual(
                            SceneAnimationPolicy.isAnimating(popoverShown: shown, sceneEnabled: enabled, reduceMotion: reduceMotion, lowPowerMode: lowPower),
                            shown && enabled && !reduceMotion && !lowPower,
                            "shown \(shown), enabled \(enabled), reduce motion \(reduceMotion), low power \(lowPower)"
                        )
                    }
                }
            }
        }
    }

    func testTheSceneRunsAtTwelveFramesASecond() {
        XCTAssertEqual(SceneAnimationPolicy.frameInterval, 1.0 / 12, accuracy: 0.0001)
    }

    func testTheSceneHoldsStillWhenCriticallyHotOrCovered() {
        func isAnimating(_ thermalState: ProcessInfo.ThermalState, visible: Bool) -> Bool {
            SceneAnimationPolicy.isAnimating(
                popoverShown: true, sceneEnabled: true, reduceMotion: false, lowPowerMode: false,
                thermalState: thermalState, windowIsVisible: visible
            )
        }

        XCTAssertTrue(isAnimating(.nominal, visible: true))
        XCTAssertTrue(isAnimating(.fair, visible: true))
        XCTAssertTrue(isAnimating(.serious, visible: true), "a seriously hot Mac slows the scene, it does not stop it")
        XCTAssertFalse(isAnimating(.critical, visible: true))
        XCTAssertFalse(isAnimating(.nominal, visible: false), "a covered panel kept moving")
    }

    func testTheSceneSlowsToHalfSpeedWhenSeriouslyHot() {
        XCTAssertEqual(SceneAnimationPolicy.frameInterval(thermalState: .nominal), 1.0 / 12, accuracy: 0.0001)
        XCTAssertEqual(SceneAnimationPolicy.frameInterval(thermalState: .fair), 1.0 / 12, accuracy: 0.0001)
        XCTAssertEqual(SceneAnimationPolicy.frameInterval(thermalState: .serious), 1.0 / 6, accuracy: 0.0001)
    }
}
