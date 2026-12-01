import XCTest
@testable import OpenUsage

/// While the Baturité scene is on, the menu bar draws each provider's own mark as pixels, one per point in the same
/// 16 pt box: every logo keeps a recognizable shape (never blank, never a solid block), and the strip keeps its
/// width, so turning the scene on or off never shifts the numbers.
@MainActor
final class PixelMarkTests: XCTestCase {
    private let providers = ["antigravity", "claude", "codex", "copilot", "cursor", "devin", "grok", "ollama", "opencode", "openrouter", "zai"]

    func testEveryLogoKeepsAShapeOnTheGrid() throws {
        for id in providers {
            let mark = try XCTUnwrap(ProviderMarks.mark(for: id), "\(id) has no bundled mark")
            let cells = try XCTUnwrap(PixelMark.cells(for: id, mark: mark, side: 16, inset: 0.04), "\(id) could not be drawn")
            let lit = Double(cells.filter { $0 }.count) / Double(cells.count)
            XCTAssertGreaterThan(lit, 0.08, "\(id) nearly vanished on the grid")
            XCTAssertLessThan(lit, 0.85, "\(id) became a solid block")
        }
    }

    func testThePixelLogoFollowsTheOriginalShape() throws {
        // Claude's star reaches every edge through its rays and leaves the corners empty.
        let mark = try XCTUnwrap(ProviderMarks.mark(for: "claude"))
        let cells = try XCTUnwrap(PixelMark.cells(for: "claude", mark: mark, side: 16, inset: 0.04))
        let at = { (x: Int, y: Int) in cells[y * 16 + x] }
        XCTAssertTrue(at(7, 7) || at(8, 8), "the star's center is empty")
        XCTAssertTrue((0..<16).contains { at(7, $0) || at(8, $0) }, "the vertical ray is gone")
        XCTAssertFalse(at(0, 0) || at(15, 0) || at(0, 15) || at(15, 15), "a corner lit up outside the star")
    }

    func testTheStripKeepsItsWidthWithPixelLogos() throws {
        func strip(pixel: Bool) throws -> NSImage {
            var content = MenuBarContent(
                groups: [MenuBarContent.Group(providerID: "claude", displayName: "Claude", icon: .providerMark("claude"), metrics: [
                    MenuBarContent.Metric(id: "claude.session", label: "Session", value: "82%", fraction: 0.82, isBounded: true, hasData: true),
                    MenuBarContent.Metric(id: "claude.weekly", label: "Weekly", value: "41%", fraction: 0.41, isBounded: true, hasData: true),
                ])],
                bars: []
            )
            content.pixelMarks = pixel
            return try XCTUnwrap(MenuBarStripRenderer.image(for: content, style: .text))
        }
        let (vector, pixel) = (try strip(pixel: false), try strip(pixel: true))
        XCTAssertEqual(pixel.size.width, vector.size.width, accuracy: 1, "the pixel logo shifted the numbers")
        XCTAssertTrue(pixel.isTemplate)
    }
}
