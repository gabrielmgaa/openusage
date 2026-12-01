import AppKit
import QuartzCore

/// The scene as four stacked layers, back to front: the sky and serra, the moving parts behind the town, the town,
/// the moving parts in front. The two still layers get a new image only when the renderer redraws them; a frame
/// replaces just the two moving ones, so the app no longer paints all four into one image twelve times a second and
/// the compositor stacks them instead.
@MainActor
final class BaturiteSceneLayers {
    private let renderer = BaturiteSceneRenderer()
    private let background = BaturiteSceneLayers.makePixelLayer()
    private let behind = BaturiteSceneLayers.makePixelLayer()
    private let foreground = BaturiteSceneLayers.makePixelLayer()
    private let front = BaturiteSceneLayers.makePixelLayer()
    private var stillRenderCount = -1

    var layersBackToFront: [CALayer] { [background, behind, foreground, front] }

    func attach(to host: CALayer) {
        for layer in layersBackToFront { host.addSublayer(layer) }
    }

    func fit(to bounds: CGRect) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for layer in layersBackToFront { layer.frame = bounds }
        CATransaction.commit()
    }

    func update(for state: SceneState, size: CGSize, time: Double) {
        let grid = BaturiteSceneRenderer.gridSize(width: size.width, height: size.height)
        let frame = renderer.frame(for: state, width: grid.width, height: grid.height, time: time)
        guard let behindImage = frame.behind.cgImage, let frontImage = frame.front.cgImage else {
            AppLog.error(.scene, "could not turn the scene's moving \(grid.width)×\(grid.height) layers into images")
            return
        }
        let stillImages = renderer.staticRenderCount == stillRenderCount ? nil : stillImages(of: frame)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let stillImages {
            (background.contents, foreground.contents) = (stillImages.background, stillImages.foreground)
            stillRenderCount = renderer.staticRenderCount
        }
        (behind.contents, front.contents) = (behindImage, frontImage)
        CATransaction.commit()
    }

    private func stillImages(of frame: BaturiteSceneRenderer.Frame) -> (background: CGImage, foreground: CGImage)? {
        guard let backgroundImage = frame.background.cgImage, let foregroundImage = frame.foreground.cgImage else {
            AppLog.error(.scene, "could not turn the scene's still \(frame.background.width)×\(frame.background.height) layers into images")
            return nil
        }
        return (backgroundImage, foregroundImage)
    }

    private static func makePixelLayer() -> CALayer {
        let layer = CALayer()
        layer.contentsGravity = .resize
        layer.magnificationFilter = .nearest
        layer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
        return layer
    }
}

extension PixelCanvas {
    var cgImage: CGImage? {
        guard let provider = CGDataProvider(data: premultipliedData() as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
            decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }
}
