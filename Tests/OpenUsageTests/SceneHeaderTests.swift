import XCTest
@testable import OpenUsage

final class SceneHeaderTests: XCTestCase {
    func testTheClockAndCaptionKeepTheirSizeInDefaultDensity() {
        XCTAssertEqual(DensitySetting.regular.sceneClockPointSize, 52)
        XCTAssertEqual(DensitySetting.regular.sceneCaptionPointSize, 13)
    }

    func testTheClockAndCaptionStepDownInCompactDensity() {
        XCTAssertLessThan(DensitySetting.compact.sceneClockPointSize, DensitySetting.regular.sceneClockPointSize)
        XCTAssertLessThan(DensitySetting.compact.sceneCaptionPointSize, DensitySetting.regular.sceneCaptionPointSize)
    }
}
