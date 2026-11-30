import XCTest
@testable import OpenUsage

/// The scene's fire reads the same limit the menu bar leads with: the Priority board's first one running out,
/// or its first used up when nothing is running out.
@MainActor
final class SceneFireBoardTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let personal = Provider(id: "claude@1", kind: .claude, accountLabel: "Personal")
    private let chatGPT = Provider(id: "codex@1", kind: .codex, accountLabel: "ChatGPT")

    private func used(_ title: String, _ used: Double) -> WidgetData {
        WidgetData(title: title, kind: .percent, used: used, limit: 100)
    }

    private func account(_ provider: Provider, _ lines: WidgetData...) -> DashboardAccount {
        DashboardAccount(provider: provider, lines: lines.map { data in
            DashboardLine(
                descriptor: WidgetDescriptor(provider: provider, key: data.title, metricLabel: data.title, sample: data),
                data: data
            )
        })
    }

    private func fire(_ accounts: DashboardAccount...) -> SceneFire {
        SceneFire.make(board: PriorityBoard.make(accounts: accounts, now: now))
    }

    func testTheTopLimitSetsTheFireBand() {
        XCTAssertEqual(fire(), .calm, "an empty board")
        XCTAssertEqual(fire(account(personal, used("Session", 40))), .calm, "nothing on the board")

        let cases: [(used: Double, intensity: Double)] = [(79, 0), (80, 0.30), (94, 0.62), (95, 0.86), (99, 1.0)]
        for testCase in cases {
            let result = fire(account(personal, used("Session", testCase.used), used("Weekly", 10)))
            XCTAssertEqual(result.intensity, testCase.intensity, accuracy: 0.001, "used: \(testCase.used)")
        }
        guard case .flame = fire(account(personal, used("Session", 80))) else { return XCTFail("80% is not a flame") }
        guard case .blaze = fire(account(personal, used("Session", 95))) else { return XCTFail("95% is not a blaze") }
    }

    func testTheFireGoesOutOnlyWhenTheTopLimitIsUsedUp() {
        XCTAssertEqual(fire(account(personal, used("Session", 100))), .out, "a used-up limit alone")

        let result = fire(account(personal, used("Session", 100)), account(chatGPT, used("5h Limit", 96)))
        guard case .blaze = result else { return XCTFail("a limit still running out ranks above a used-up one: \(result)") }
    }
}
