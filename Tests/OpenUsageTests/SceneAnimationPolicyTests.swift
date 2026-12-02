import XCTest
@testable import OpenUsage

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
}
