import AppKit
import Combine
import SwiftUI

/// The Baturité scene filling its frame. It moves at twelve frames a second only while `isShown`, Reduce Motion
/// is off and the Mac is out of Low Power Mode; otherwise it holds the current moment still.
struct BaturiteSceneView: View {
    let fire: SceneFire
    let season: SceneSeasonSetting
    let isShown: Bool

    @Environment(\.reduceAnimations) private var reduceMotion
    @State private var images = BaturiteSceneImages()
    @State private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var startedAt = Date()

    var body: some View {
        let animating = SceneAnimationPolicy.isAnimating(
            popoverShown: isShown, sceneEnabled: true, reduceMotion: reduceMotion, lowPowerMode: lowPowerMode
        )
        GeometryReader { proxy in
            TimelineView(.animation(minimumInterval: SceneAnimationPolicy.frameInterval, paused: !animating)) { context in
                let state = SceneState.make(now: context.date, calendar: .current, fire: fire, season: season)
                let time = animating ? context.date.timeIntervalSince(startedAt) : 0
                ZStack {
                    ForEach(Array(images.layers(for: state, size: proxy.size, time: time).enumerated()), id: \.offset) { _, layer in
                        Image(decorative: layer, scale: 1).resizable().interpolation(.none)
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in
            lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .accessibilityHidden(true)
    }
}

/// Turns the renderer's pixel layers into images, keeping the still layers' images until the renderer redraws them.
@MainActor
final class BaturiteSceneImages {
    private let renderer = BaturiteSceneRenderer()
    private var still: (background: CGImage, foreground: CGImage)?
    private var stillRenderCount = -1

    /// Back to front: background, moving parts behind the town, the town, moving parts in front.
    func layers(for state: SceneState, size: CGSize, time: Double) -> [CGImage] {
        let grid = BaturiteSceneRenderer.gridSize(width: size.width, height: size.height)
        let frame = renderer.frame(for: state, width: grid.width, height: grid.height, time: time)
        if renderer.staticRenderCount != stillRenderCount || still == nil {
            if let background = frame.background.cgImage, let foreground = frame.foreground.cgImage {
                still = (background, foreground)
            }
            stillRenderCount = renderer.staticRenderCount
        }
        guard let still, let behind = frame.behind.cgImage, let front = frame.front.cgImage else {
            AppLog.error(.scene, "could not turn the scene's \(grid.width)×\(grid.height) layers into images")
            return []
        }
        return [still.background, behind, still.foreground, front]
    }
}

extension PixelCanvas {
    var cgImage: CGImage? {
        guard let provider = CGDataProvider(data: Data(premultipliedPixels) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
            decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }
}
