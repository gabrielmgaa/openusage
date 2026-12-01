import XCTest
@testable import OpenUsage

/// The header's caption names the part of the day, the town's date when there is one, and Baturité, in Portuguese.
final class SceneHeaderTextTests: XCTestCase {
    private let fortaleza = SceneTestCalendar()

    func testTheHeaderNamesThePhaseAndTheDateInPortuguese() {
        let cases: [(date: Date, caption: String)] = [
            (fortaleza.date(2026, 11, 26, 17, 40), "Pôr do sol · Baturité"),
            (fortaleza.date(2026, 6, 24, 21, 0), "Noite · São João · Baturité"),
            (fortaleza.date(2026, 11, 27, 20, 0), "Noite · Sexta · Baturité"),
            (fortaleza.date(2026, 12, 24, 6, 30), "Amanhecer · Natal · Baturité"),
            (fortaleza.date(2026, 11, 26, 3, 0), "Madrugada · Baturité"),
            (fortaleza.date(2026, 2, 16, 15, 0), "Dia · Carnaval · Baturité"),
            (fortaleza.date(2026, 9, 7, 10, 0), "Dia · 7 de Setembro · Baturité"),
            (fortaleza.date(2026, 12, 31, 23, 0), "Noite · Ano Novo · Baturité"),
        ]

        for testCase in cases {
            XCTAssertEqual(SceneHeaderText(date: testCase.date, calendar: fortaleza.calendar).caption, testCase.caption)
        }
    }
}
