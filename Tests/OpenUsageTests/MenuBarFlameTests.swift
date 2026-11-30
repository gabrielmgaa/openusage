import AppKit
import XCTest
@testable import OpenUsage

/// From 80% used on the top limit the status item carries a small pixel flame after the strip, still a template
/// so the menu bar tints it, and announced to VoiceOver. The update icon stays last.
@MainActor
final class MenuBarFlameTests: XCTestCase {
    func testTheFlameAddsAMarkAfterTheStripAndStaysATemplate() throws {
        let strip = MenuBarContent(items: [item("claude.session", "Session", "96%")])
        var burning = strip
        burning.flame = true

        let without = try XCTUnwrap(MenuBarStripRenderer.image(for: strip))
        let with = try XCTUnwrap(MenuBarStripRenderer.image(for: burning))

        XCTAssertTrue(with.isTemplate, "the flame turned the strip into a colored image")
        XCTAssertGreaterThan(with.size.width, without.size.width + 8, "the flame drew nothing")
        let (before, after) = (try raster(without), try raster(with))
        for y in 0..<min(before.height, after.height) {
            for x in 0..<before.width / 2 {
                XCTAssertEqual(after.alpha(x: x, y: y), before.alpha(x: x, y: y), "the flame changed the strip's start at \(x),\(y)")
            }
        }
    }

    func testTheFlameIsAnnouncedToVoiceOver() {
        var content = MenuBarContent(items: [item("claude.session", "Session", "96%")])
        content.flame = true
        content.updateAvailable = true

        XCTAssertTrue(content.accessibilityText.hasSuffix("; Close to the limit; Update available"), content.accessibilityText)
    }

    func testTheFlameShowsBesideTheIconWhenTheStripIsIconOnly() throws {
        var iconOnly = MenuBarContent(items: [])
        XCTAssertNil(MenuBarStripRenderer.image(for: iconOnly), "an empty strip without a flame is not the plain app icon")
        iconOnly.flame = true

        let image = try XCTUnwrap(MenuBarStripRenderer.image(for: iconOnly))
        XCTAssertGreaterThan(image.size.width, MenuBarStripRenderer.appIcon.size.width + 4, "the flame is missing beside the icon")
        XCTAssertTrue(image.isTemplate)
    }

    func testTheUpdateIconStaysLastAfterTheFlame() throws {
        var content = MenuBarContent(items: [item("claude.session", "Session", "96%")])
        content.flame = true
        content.updateAvailable = true

        let image = try XCTUnwrap(MenuBarStripRenderer.image(for: content))
        let pixels = try raster(image)
        let lastColumn = (0..<pixels.height).filter { pixels.alpha(x: pixels.width - 1, y: $0) > 0 }
        let last = try XCTUnwrap(lastColumn.max(), "nothing at the far right")
        XCTAssertLessThan(last, pixels.height / 2, "the far right is not the update icon's top-right dot")
    }

    private func item(_ id: String, _ label: String, _ value: String) -> MenuBarContent.Item {
        MenuBarContent.Item(id: id, provider: Provider(id: String(id.prefix { $0 != "." }), kind: .claude), label: label, shortLabel: label, value: value)
    }

    private struct Raster {
        let width: Int
        let height: Int
        let bytes: [UInt8]

        func alpha(x: Int, y: Int) -> UInt8 { bytes[(y * width + x) * 4 + 3] }
    }

    /// The image drawn at 2x, read top row first.
    private func raster(_ image: NSImage) throws -> Raster {
        let width = Int((image.size.width * 2).rounded(.up))
        let height = Int((image.size.height * 2).rounded(.up))
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        image.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()
        return Raster(width: width, height: height, bytes: bytes)
    }
}
