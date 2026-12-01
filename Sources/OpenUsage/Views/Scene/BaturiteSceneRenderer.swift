import Foundation

/// Draws Baturité on a pixel grid half the panel's points: 170 pixels across the 340 pt panel, each pixel four
/// screen pixels on a Retina display. The static
/// layers are drawn once per change of light (five-minute steps), season, date or burnt area and reused; only
/// the moving layers are drawn each frame.
@MainActor
final class BaturiteSceneRenderer {
    nonisolated static let pixelsPerPoint: Double = 0.5

    struct Frame {
        let background: PixelCanvas
        let behind: PixelCanvas
        let foreground: PixelCanvas
        let front: PixelCanvas
    }

    private struct StaticKey: Hashable {
        let lightStep: Int
        let season: SceneSeason
        let festivity: SceneFestivity
        let fireStep: Int
        let isOut: Bool
        let width: Int
        let height: Int
    }

    private(set) var staticRenderCount = 0
    private var cachedKey: StaticKey?
    private var cached: (background: PixelCanvas, foreground: PixelCanvas)?

    /// The pixel grid for a panel of `width` × `height` points.
    nonisolated static func gridSize(width: Double, height: Double) -> (width: Int, height: Int) {
        (max(1, Int((width * pixelsPerPoint).rounded())), max(1, Int((height * pixelsPerPoint).rounded())))
    }

    func frame(for state: SceneState, width: Int, height: Int, time: Double) -> Frame {
        let layers = staticLayers(for: state, width: width, height: height)
        let scale = Double(width) / BaturiteGeometry.width
        var behind = PixelCanvas(width: width, height: height, scale: scale, lift: BaturiteGeometry.skyLift)
        var front = PixelCanvas(width: width, height: height, scale: scale, lift: BaturiteGeometry.skyLift)
        let stepped = steppedState(state)
        BaturiteAnimatedLayer.behind(for: stepped, time: time, canvas: &behind)
        BaturiteAnimatedLayer.front(for: stepped, time: time, canvas: &front)
        return Frame(background: layers.background, behind: behind, foreground: layers.foreground, front: front)
    }

    func staticLayers(for state: SceneState, width: Int, height: Int) -> (background: PixelCanvas, foreground: PixelCanvas) {
        let key = StaticKey(lightStep: Self.lightStep(state.hour), season: state.season, festivity: state.festivity,
                            fireStep: Int((state.fire.intensity * 20).rounded()), isOut: state.fire == .out, width: width, height: height)
        if key == cachedKey, let cached { return cached }
        let stepped = steppedState(state)
        let scale = Double(width) / BaturiteGeometry.width
        var background = PixelCanvas(width: width, height: height, scale: scale, lift: BaturiteGeometry.skyLift)
        var foreground = PixelCanvas(width: width, height: height, scale: scale, lift: BaturiteGeometry.skyLift)
        BaturiteStaticLayer.background(for: stepped, canvas: &background)
        BaturiteStaticLayer.foreground(for: stepped, canvas: &foreground)
        staticRenderCount += 1
        cachedKey = key
        cached = (background, foreground)
        return (background, foreground)
    }

    /// The light moves in five-minute steps, so the static layers are redrawn at most twelve times an hour.
    nonisolated static func lightStep(_ hour: Double) -> Int { Int((hour * 12).rounded(.down)) }

    private func steppedState(_ state: SceneState) -> SceneState {
        let hour = Double(Self.lightStep(state.hour)) / 12
        return SceneState(hour: hour, phase: state.phase, light: SceneLight.at(hour: hour), skyBody: SceneSkyBody(hour: hour),
                          season: state.season, festivity: state.festivity, fire: state.fire)
    }
}

/// Whether the scene moves. It never moves with the popover closed, the scene off, Reduce Motion on or the Mac in
/// Low Power Mode; it is still drawn, just held still.
enum SceneAnimationPolicy {
    static let frameInterval: TimeInterval = 1.0 / 12

    static func isAnimating(popoverShown: Bool, sceneEnabled: Bool, reduceMotion: Bool, lowPowerMode: Bool) -> Bool {
        popoverShown && sceneEnabled && !reduceMotion && !lowPowerMode
    }
}
