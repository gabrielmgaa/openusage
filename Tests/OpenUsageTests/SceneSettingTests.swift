import XCTest
@testable import OpenUsage

/// The Baturité scene is on with its season following the month until Settings says otherwise, and both choices
/// survive a relaunch.
@MainActor
final class SceneSettingTests: XCTestCase {
    func testTheSceneIsOnWithTheSeasonFollowingTheMonthByDefault() {
        let setting = SceneSetting(defaults: isolatedDefaults())

        XCTAssertTrue(setting.isEnabled, "the scene starts off")
        XCTAssertEqual(setting.season, .automatic)
    }

    func testTheSwitchAndTheSeasonSurviveARelaunch() {
        let defaults = isolatedDefaults()
        let setting = SceneSetting(defaults: defaults)
        setting.isEnabled = false
        setting.season = .dry

        XCTAssertEqual(defaults.object(forKey: "baturiteScene") as? Bool, false)
        XCTAssertEqual(defaults.string(forKey: "baturiteSceneSeason"), "dry")
        let relaunched = SceneSetting(defaults: defaults)
        XCTAssertFalse(relaunched.isEnabled, "the scene came back on after a relaunch")
        XCTAssertEqual(relaunched.season, .dry, "the fixed season was forgotten")
    }

    func testAnUnknownSavedSeasonFallsBackToAutomatic() {
        let defaults = isolatedDefaults()
        defaults.set("monsoon", forKey: "baturiteSceneSeason")

        XCTAssertEqual(SceneSetting(defaults: defaults).season, .automatic)
    }

    func testTheSeasonLabelsReadInTitleCase() {
        XCTAssertEqual(SceneSeasonSetting.allCases.map(\.label), ["Automatic", "Rainy", "Dry"])
    }
}
