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
    /// The two moving layers' buffers, wiped and drawn into again each frame instead of allocated anew.
    private var reusableBehind: PixelCanvas?
    private var reusableFront: PixelCanvas?

    /// The pixel grid for a panel of `width` × `height` points.
    nonisolated static func gridSize(width: Double, height: Double) -> (width: Int, height: Int) {
        (max(1, Int((width * pixelsPerPoint).rounded())), max(1, Int((height * pixelsPerPoint).rounded())))
    }

    func frame(for state: SceneState, width: Int, height: Int, time: Double) -> Frame {
        let layers = staticLayers(for: state, width: width, height: height)
        let scale = Double(width) / BaturiteGeometry.width
        var behind = clearedCanvas(reusing: &reusableBehind, width: width, height: height, scale: scale)
        var front = clearedCanvas(reusing: &reusableFront, width: width, height: height, scale: scale)
        let stepped = steppedState(state)
        BaturiteAnimatedLayer.behind(for: stepped, time: time, canvas: &behind)
        BaturiteAnimatedLayer.front(for: stepped, time: time, canvas: &front)
        (reusableBehind, reusableFront) = (behind, front)
        return Frame(background: layers.background, behind: behind, foreground: layers.foreground, front: front)
    }

    /// The stored canvas wiped clean, or a new one when the grid changed. Taking it out of its slot first leaves the
    /// buffer with one owner, so wiping it copies nothing.
    private func clearedCanvas(reusing slot: inout PixelCanvas?, width: Int, height: Int, scale: Double) -> PixelCanvas {
        guard var canvas = slot, canvas.width == width, canvas.height == height, canvas.scale == scale else {
            slot = nil
            return PixelCanvas(width: width, height: height, scale: scale, lift: BaturiteGeometry.skyLift)
        }
        slot = nil
        canvas.clear()
        return canvas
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

/// Whether the scene moves. It never moves with the popover closed or covered, the scene off, Reduce Motion on, the
/// Mac in Low Power Mode or critically hot; it is still drawn, just held still. Seriously hot, it moves at half speed.
enum SceneAnimationPolicy {
    static let frameInterval: TimeInterval = 1.0 / 12
    static let seriouslyHotFrameInterval: TimeInterval = 1.0 / 6

    static func isAnimating(popoverShown: Bool, sceneEnabled: Bool, reduceMotion: Bool, lowPowerMode: Bool,
                            thermalState: ProcessInfo.ThermalState = .nominal, windowIsVisible: Bool = true) -> Bool {
        popoverShown && sceneEnabled && !reduceMotion && !lowPowerMode && thermalState != .critical && windowIsVisible
    }

    static func frameInterval(thermalState: ProcessInfo.ThermalState) -> TimeInterval {
        thermalState == .serious ? seriouslyHotFrameInterval : frameInterval
    }
}
