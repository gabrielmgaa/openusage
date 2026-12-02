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

    func testResetAllSettingsClearsTheSceneAndItsSeason() {
        XCTAssertTrue(AppContainer.appStorageKeysClearedOnReset.contains(SceneSetting.key), "Reset All Settings leaves the scene switch as it was")
        XCTAssertTrue(AppContainer.appStorageKeysClearedOnReset.contains(SceneSetting.seasonKey), "Reset All Settings leaves the season as it was")
    }
}
