import AppKit
import XCTest
@testable import OpenUsage

/// The header's pixel font ships in the app's resource bundle with its license and registers for the process.
final class SceneFontsTests: XCTestCase {
    func testThePixelFontShipsInTheResourceBundle() throws {
        XCTAssertNotNil(Bundle.openUsageResources.url(forResource: "OFL", withExtension: "txt", subdirectory: "Fonts"), "the font ships without its license")
        XCTAssertTrue(SceneFonts.isRegistered)
        XCTAssertNotNil(NSFont(name: "PixelifySans-Regular", size: 12), "Pixelify Sans is not available after registering")
    }
}
