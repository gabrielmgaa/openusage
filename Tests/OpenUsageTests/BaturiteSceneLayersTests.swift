import QuartzCore
import XCTest
@testable import OpenUsage

/// The scene is four stacked layers: the two still ones change image only when the renderer redraws them, the two
/// moving ones every frame.
@MainActor
final class BaturiteSceneLayersTests: XCTestCase {
    private let fortaleza = SceneTestCalendar()
    private let size = CGSize(width: 340, height: 560)

    private func nightState(hour: Int = 21, minute: Int = 0) -> SceneState {
        SceneState.make(now: fortaleza.date(2027, 3, 10, hour, minute), calendar: fortaleza.calendar, fire: .blaze(intensity: 1), season: .automatic)
    }

    private func image(of layer: CALayer) -> CGImage? {
        guard let contents = layer.contents, CFGetTypeID(contents as CFTypeRef) == CGImage.typeID else { return nil }
        return unsafeBitCast(contents as AnyObject, to: CGImage.self)
    }

    private func bytes(of layer: CALayer) -> Data? {
        image(of: layer)?.dataProvider?.data as Data?
    }

    func testTheFourLayersStackBackToFrontOnTheHost() {
        let layers = BaturiteSceneLayers()
        let host = CALayer()

        layers.attach(to: host)

        XCTAssertEqual(host.sublayers?.count, 4)
        XCTAssertEqual(host.sublayers?.map { ObjectIdentifier($0) }, layers.layersBackToFront.map { ObjectIdentifier($0) })
    }

    func testEachLayerShowsItsOwnPixels() throws {
        let layers = BaturiteSceneLayers()
        let state = nightState()
        let grid = BaturiteSceneRenderer.gridSize(width: size.width, height: size.height)

        layers.update(for: state, size: size, time: 5.9)

        let expected = BaturiteSceneRenderer().frame(for: state, width: grid.width, height: grid.height, time: 5.9)
        let canvasesBackToFront = [expected.background, expected.behind, expected.foreground, expected.front]
        for (layer, canvas) in zip(layers.layersBackToFront, canvasesBackToFront) {
            XCTAssertEqual(bytes(of: layer), canvas.premultipliedData())
        }
    }

    func testTheStillLayersKeepTheirImagesWhileTheMovingOnesChange() throws {
        let layers = BaturiteSceneLayers()
        let state = nightState()
        layers.update(for: state, size: size, time: 1.0)
        let (background, foreground) = (image(of: layers.layersBackToFront[0]), image(of: layers.layersBackToFront[2]))
        let behind = bytes(of: layers.layersBackToFront[1])

        layers.update(for: state, size: size, time: 7.3)

        XCTAssertTrue(image(of: layers.layersBackToFront[0]) === background, "the background was redrawn within the same light step")
        XCTAssertTrue(image(of: layers.layersBackToFront[2]) === foreground, "the town was redrawn within the same light step")
        XCTAssertNotEqual(bytes(of: layers.layersBackToFront[1]), behind, "the moving layer did not change between frames")
    }

    func testTheStillLayersGetNewImagesWhenTheLightMoves() {
        let layers = BaturiteSceneLayers()
        layers.update(for: nightState(hour: 21, minute: 0), size: size, time: 1.0)
        let background = image(of: layers.layersBackToFront[0])

        layers.update(for: nightState(hour: 21, minute: 20), size: size, time: 2.0)

        XCTAssertFalse(image(of: layers.layersBackToFront[0]) === background, "the background kept the old light")
    }
}
