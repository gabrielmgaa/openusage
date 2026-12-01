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
            // Easter 2026 is 5 April, so Carnival runs Saturday 14 to Tuesday 17 February.
            (fortaleza.date(2026, 2, 13, 12), .none, "the Friday before Carnival, at noon"),
            (fortaleza.date(2026, 2, 14, 0), .carnival, "Carnival Saturday"),
            (fortaleza.date(2026, 2, 17, 23, 59), .carnival, "Shrove Tuesday"),
            (fortaleza.date(2026, 2, 18, 12), .none, "Ash Wednesday"),
            // Easter 2027 is 28 March, so Carnival moves to 6 to 9 February.
            (fortaleza.date(2027, 2, 6, 12), .carnival, "Carnival 2027"),
            (fortaleza.date(2027, 2, 14, 12), .none, "the 2026 dates in 2027"),
            (fortaleza.date(2026, 9, 6, 23, 59), .none, "the eve of Independence Day"),
            (fortaleza.date(2026, 9, 7, 0), .independence, "Independence Day"),
            (fortaleza.date(2026, 9, 8, 0), .none, "the day after"),
            (fortaleza.date(2026, 12, 31, 17, 59), .christmas, "New Year's Eve afternoon is still Christmas"),
            (fortaleza.date(2026, 12, 31, 18, 0), .newYear, "New Year's Eve night"),
            (fortaleza.date(2027, 1, 1, 3, 59), .newYear, "the first hours of the year"),
            (fortaleza.date(2027, 1, 1, 4, 0), .christmas, "New Year's morning goes back to Christmas"),
        ]

        for testCase in cases {
            XCTAssertEqual(SceneFestivity.at(testCase.date, calendar: fortaleza.calendar), testCase.festivity, testCase.note)
        }
    }

    func testEasterFallsOnItsKnownSundays() {
        XCTAssertTrue(SceneFestivity.easterSunday(year: 2026) == (4, 5))
        XCTAssertTrue(SceneFestivity.easterSunday(year: 2027) == (3, 28))
        XCTAssertTrue(SceneFestivity.easterSunday(year: 2038) == (4, 25), "the latest possible Easter")
        XCTAssertTrue(SceneFestivity.easterSunday(year: 2285) == (3, 22), "the earliest possible Easter")
    }

    func testChristmasThenSaoJoaoWinOverFridayNight() {
        XCTAssertEqual(SceneFestivity.at(fortaleza.date(2025, 12, 26, 20), calendar: fortaleza.calendar), .christmas, "Friday 26 December")
        XCTAssertEqual(SceneFestivity.at(fortaleza.date(2024, 6, 21, 20), calendar: fortaleza.calendar), .saoJoao, "Friday 21 June")
    }
}
