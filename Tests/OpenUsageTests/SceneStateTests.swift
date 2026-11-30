import XCTest
@testable import OpenUsage

/// One moment of the scene reads the calendar it is given, never the process's time zone, so the header's clock
/// always matches the menu bar's.
final class SceneStateTests: XCTestCase {
    func testTheSceneReadsTheInjectedCalendar() {
        let fortaleza = SceneTestCalendar()
        let utc = SceneTestCalendar(timeZone: "UTC")
        let moment = fortaleza.date(2026, 6, 24, 18, 30)

        let local = SceneState.make(now: moment, calendar: fortaleza.calendar, fire: .calm, season: .automatic)
        let elsewhere = SceneState.make(now: moment, calendar: utc.calendar, fire: .calm, season: .automatic)

        XCTAssertEqual(local.hour, 18.5, accuracy: 0.001)
        XCTAssertEqual(local.phase, .porDoSol)
        XCTAssertEqual(local.festivity, .saoJoao)
        XCTAssertEqual(local.season, .rainy)
        XCTAssertEqual(elsewhere.hour, 21.5, accuracy: 0.001, "UTC is three hours ahead of Fortaleza")
        XCTAssertEqual(elsewhere.phase, .noite)
    }

    func testTheStateCarriesTheFireAndTheSeasonSetting() {
        let fortaleza = SceneTestCalendar()
        let state = SceneState.make(now: fortaleza.date(2026, 6, 24), calendar: fortaleza.calendar, fire: .blaze(intensity: 0.9), season: .dry)

        XCTAssertEqual(state.fire, .blaze(intensity: 0.9))
        XCTAssertEqual(state.season, .dry, "a fixed season wins over the month")
        XCTAssertEqual(state.light, SceneLight.at(hour: 12))
        XCTAssertEqual(state.skyBody, .sun(arc: 0.5))
    }
}
