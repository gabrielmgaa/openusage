import XCTest
@testable import OpenUsage

final class SceneSettingTests: XCTestCase {
    func testTheSeasonLabelsReadInTitleCase() {
        XCTAssertEqual(SceneSeasonSetting.allCases.map(\.label), ["Automatic", "Rainy", "Dry"])
    }

    func testAnUnknownSavedSeasonIsNotASeason() {
        XCTAssertNil(SceneSeasonSetting(rawValue: "monsoon"), "an unknown saved season would not fall back to Automatic")
        XCTAssertEqual(SceneSeasonSetting(rawValue: "dry"), .dry)
    }
}
