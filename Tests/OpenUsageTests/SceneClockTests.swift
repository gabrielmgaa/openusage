import XCTest
@testable import OpenUsage

/// The scene's phase, light and sky follow the Mac's clock: five phases with fixed boundaries, light eased
/// between the prototype's keys, the sun by day and the moon by night.
final class SceneClockTests: XCTestCase {
    private let fortaleza = SceneTestCalendar()

    func testEachHourFallsInItsPhaseOfTheDay() {
        let cases: [(hour: Int, minute: Int, phase: ScenePhase)] = [
            (4, 59, .madrugada), (5, 0, .amanhecer), (7, 59, .amanhecer), (8, 0, .dia),
            (16, 59, .dia), (17, 0, .porDoSol), (19, 29, .porDoSol), (19, 30, .noite), (23, 59, .noite), (0, 0, .madrugada),
        ]

        for testCase in cases {
            let date = fortaleza.date(2026, 11, 30, testCase.hour, testCase.minute)
            XCTAssertEqual(ScenePhase(date: date, calendar: fortaleza.calendar), testCase.phase, "\(testCase.hour):\(testCase.minute)")
        }
    }

    func testThePhaseLabelsReadInPortuguese() {
        XCTAssertEqual(ScenePhase.allCases.map(\.label), ["Madrugada", "Amanhecer", "Dia", "Pôr do sol", "Noite"])
    }

    func testTheLightBlendsBetweenKeysAndWrapsAtMidnight() {
        assertClose(SceneLight.at(hour: 0), SceneLight.at(hour: 24), "the light jumps at midnight")
        assertClose(SceneLight.at(hour: 23.999), SceneLight.at(hour: 0), "the last minute of the day is not night's light")

        let (noonKey, goldenKey) = (SceneLight.keys[4], SceneLight.keys[5])
        XCTAssertEqual(SceneLight.at(hour: goldenKey.hour), goldenKey.light, "a key hour is not the key's light")

        let midpoint = SceneLight.at(hour: (noonKey.hour + goldenKey.hour) / 2)
        assertClose(midpoint.tint, noonKey.light.tint.mixed(with: goldenKey.light.tint, by: 0.5), "the midpoint is not the average")
    }

    func testTheSunCrossesTheSkyByDayAndTheMoonByNight() {
        guard case .moon = SceneSkyBody(hour: 5.99) else { return XCTFail("the sun rose before 06:00") }
        XCTAssertEqual(SceneSkyBody(hour: 6), .sun(arc: 0))
        XCTAssertEqual(SceneSkyBody(hour: 12), .sun(arc: 0.5))
        XCTAssertEqual(SceneSkyBody(hour: 18), .sun(arc: 1))
        XCTAssertEqual(SceneSkyBody(hour: 24), .moon(arc: 0.5), "the moon is not overhead at midnight")
        guard case .moon(let arc) = SceneSkyBody(hour: 18.01), arc < 0.01 else { return XCTFail("the moon does not rise as the sun sets") }
    }

    private func assertClose(_ lhs: SceneLight, _ rhs: SceneLight, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        assertClose(lhs.tint, rhs.tint, message, file: file, line: line)
        assertClose(lhs.skyTop, rhs.skyTop, message, file: file, line: line)
        assertClose(lhs.skyHorizon, rhs.skyHorizon, message, file: file, line: line)
    }

    private func assertClose(_ lhs: SceneRGB, _ rhs: SceneRGB, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(lhs.red, rhs.red, accuracy: 0.001, message, file: file, line: line)
        XCTAssertEqual(lhs.green, rhs.green, accuracy: 0.001, message, file: file, line: line)
        XCTAssertEqual(lhs.blue, rhs.blue, accuracy: 0.001, message, file: file, line: line)
    }
}
