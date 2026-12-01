import XCTest
@testable import OpenUsage

/// What the scene hands to Core Animation each frame: the premultiplied bytes, the sky clip and the reused buffers
/// must give exactly the pixels the plain way of doing each would.
@MainActor
final class PixelCanvasConversionTests: XCTestCase {
    private let fortaleza = SceneTestCalendar()

    func testPremultipliedBytesAreTheStraightPixelsScaledByTheirAlpha() {
        var canvas = PixelCanvas(width: 24, height: 16, scale: 1)
        canvas.rect(x: 2, y: 2, width: 6, height: 6, SceneRGB(hex: 0xC42828))
        canvas.ellipse(x: 14, y: 8, radiusX: 7, radiusY: 5, SceneRGB(hex: 0x3A7BD5), alpha: 0.4)
        canvas.polygon([(x: 1, y: 14), (x: 10, y: 9), (x: 12, y: 15)], SceneRGB(hex: 0xF4F4F0), alpha: 0.7)

        let bytes = [UInt8](canvas.premultipliedData())

        XCTAssertEqual(bytes.count, 24 * 16 * 4)
        for y in 0..<16 {
            for x in 0..<24 {
                let pixel = canvas.rgba(x: x, y: y)
                let scaled: (UInt8) -> UInt8 = { channel in
                    switch pixel.alpha {
                    case 0: 0
                    case 255: channel
                    default: UInt8((UInt32(channel) * UInt32(pixel.alpha) + 127) / 255)
                    }
                }
                let offset = (y * 24 + x) * 4
                XCTAssertEqual(Array(bytes[offset..<offset + 4]), [scaled(pixel.red), scaled(pixel.green), scaled(pixel.blue), pixel.alpha], "pixel \(x),\(y)")
            }
        }
    }

    func testTheSkyClipAgreesWithTheRidgeAtEveryPixelAndJustOutsideTheGrid() {
        let canvas = PixelCanvas(width: 85, height: 140, scale: 0.5, lift: BaturiteGeometry.skyLift)
        let clip = BaturiteSkyClip(width: canvas.width, scale: canvas.scale, lift: canvas.lift)

        for py in 0..<canvas.height {
            for px in -3..<(canvas.width + 3) {
                let point = canvas.point(px: px, py: py)
                XCTAssertEqual(clip.isAboveRidge(px: px, py: py), point.y < BaturiteGeometry.ridge(point.x), "pixel \(px),\(py)")
            }
        }
    }

    func testAReusedBufferHoldsNothingFromThePreviousFrame() {
        let state = SceneState.make(now: fortaleza.date(2027, 3, 10, 21, 0), calendar: fortaleza.calendar, fire: .blaze(intensity: 1), season: .automatic)
        let grid = BaturiteSceneRenderer.gridSize(width: 340, height: 560)
        let reusing = BaturiteSceneRenderer()
        _ = reusing.frame(for: state, width: grid.width, height: grid.height, time: 5.9)

        let afterAnotherFrame = reusing.frame(for: state, width: grid.width, height: grid.height, time: 0)
        let fresh = BaturiteSceneRenderer().frame(for: state, width: grid.width, height: grid.height, time: 0)

        XCTAssertEqual(afterAnotherFrame.behind, fresh.behind, "the moving layer behind the town kept pixels from the last frame")
        XCTAssertEqual(afterAnotherFrame.front, fresh.front, "the moving layer in front of the town kept pixels from the last frame")
    }
}
