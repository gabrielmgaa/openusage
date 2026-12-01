import AppKit
import XCTest
@testable import OpenUsage

/// While the Baturité scene's slope burns, a small pixel flame follows the pinned numbers in the menu bar: the
/// numbers keep their place, the flame adds a mark after them, and the strip stays a template image.
@MainActor
final class MenuBarFlameTests: XCTestCase {
    private func content(flame: Bool) -> MenuBarContent {
        var content = MenuBarContent(
            groups: [
                MenuBarContent.Group(
                    providerID: "claude",
                    displayName: "Claude",
                    icon: .providerMark("claude"),
                    metrics: [
                        MenuBarContent.Metric(id: "claude.session", label: "Session", value: "96%",
                                              fraction: 0.96, isBounded: true, hasData: true),
                        MenuBarContent.Metric(id: "claude.weekly", label: "Weekly", value: "43%",
                                              fraction: 0.43, isBounded: true, hasData: true),
                    ]
                )
            ],
            bars: []
        )
        content.flame = flame
        return content
    }

    func testTheFlameFollowsTheNumbersAndStaysATemplate() throws {
        let plain = try XCTUnwrap(MenuBarStripRenderer.image(for: content(flame: false), style: .text))
        let burning = try XCTUnwrap(MenuBarStripRenderer.image(for: content(flame: true), style: .text))

        XCTAssertGreaterThan(burning.size.width, plain.size.width, "the flame added nothing after the numbers")
        XCTAssertLessThanOrEqual(burning.size.width - plain.size.width, 16, "the flame is wider than a small mark")
        XCTAssertTrue(burning.isTemplate, "the flame strip no longer follows the menu bar's tint")
    }

    func testTheFlameIsAnnouncedAfterTheNumbers() {
        XCTAssertEqual(content(flame: true).accessibilityText, "Claude Session 96%, Weekly 43%; Close to the limit")
        XCTAssertEqual(content(flame: false).accessibilityText, "Claude Session 96%, Weekly 43%")
    }
}
