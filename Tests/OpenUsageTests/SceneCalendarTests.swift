import XCTest
@testable import OpenUsage

/// Ceará's rainy months and the dates Baturité celebrates decide what the scene shows: the season follows the
/// month unless Settings fixes it, and each date shows only inside its window.
final class SceneCalendarTests: XCTestCase {
    private let fortaleza = SceneTestCalendar()

    func testTheSeasonFollowsTheMonthUnlessItIsFixed() {
        let cases: [(date: Date, season: SceneSeason)] = [
            (fortaleza.date(2026, 1, 1, 0), .rainy), (fortaleza.date(2026, 6, 30, 23, 59), .rainy),
            (fortaleza.date(2026, 7, 1, 0), .dry), (fortaleza.date(2026, 12, 31, 23, 59), .dry),
        ]
        for testCase in cases {
            XCTAssertEqual(SceneSeason.resolve(date: testCase.date, calendar: fortaleza.calendar, setting: .automatic), testCase.season, "\(testCase.date)")
            XCTAssertEqual(SceneSeason.resolve(date: testCase.date, calendar: fortaleza.calendar, setting: .rainy), .rainy, "fixed rainy")
            XCTAssertEqual(SceneSeason.resolve(date: testCase.date, calendar: fortaleza.calendar, setting: .dry), .dry, "fixed dry")
        }
    }

    func testEachDateShowsOnlyInsideItsWindow() {
        // 2026: 19 June is a Friday, so the São João cases sit at noon, outside Friday night.
        let cases: [(date: Date, festivity: SceneFestivity, note: String)] = [
            (fortaleza.date(2026, 6, 19, 12), .none, "the day before São João"),
            (fortaleza.date(2026, 6, 20, 0), .saoJoao, "São João starts"),
            (fortaleza.date(2026, 6, 30, 23, 59), .saoJoao, "São João's last minute"),
            (fortaleza.date(2026, 7, 1, 0), .none, "São João is over"),
            (fortaleza.date(2026, 12, 19, 23, 59), .none, "the day before Christmas lights"),
            (fortaleza.date(2026, 12, 20, 0), .christmas, "Christmas starts"),
            (fortaleza.date(2027, 1, 6, 23, 59), .christmas, "Twelfth Night"),
            (fortaleza.date(2027, 1, 7, 0), .none, "Christmas is over"),
            (fortaleza.date(2026, 11, 27, 17, 59), .none, "Friday afternoon"),
            (fortaleza.date(2026, 11, 27, 18, 0), .fridayNight, "Friday 18:00"),
            (fortaleza.date(2026, 11, 28, 1, 59), .fridayNight, "Saturday 01:59"),
            (fortaleza.date(2026, 11, 28, 2, 0), .none, "Saturday 02:00"),
            (fortaleza.date(2026, 11, 26, 20, 0), .none, "Thursday night"),
        ]

        for testCase in cases {
            XCTAssertEqual(SceneFestivity.at(testCase.date, calendar: fortaleza.calendar), testCase.festivity, testCase.note)
        }
    }

    func testChristmasThenSaoJoaoWinOverFridayNight() {
        XCTAssertEqual(SceneFestivity.at(fortaleza.date(2025, 12, 26, 20), calendar: fortaleza.calendar), .christmas, "Friday 26 December")
        XCTAssertEqual(SceneFestivity.at(fortaleza.date(2024, 6, 21, 20), calendar: fortaleza.calendar), .saoJoao, "Friday 21 June")
    }
}
