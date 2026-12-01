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

    func testTheSceneRunsAtTwelveFramesASecondAndRedrawsOnceAMinuteWhileStill() {
        XCTAssertEqual(SceneAnimationPolicy.framesPerSecond, 12)
        XCTAssertEqual(SceneAnimationPolicy.stillRedrawInterval, 60)
    }
}
