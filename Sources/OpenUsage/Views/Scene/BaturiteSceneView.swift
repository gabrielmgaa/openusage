import AppKit
import SwiftUI

/// The Baturité scene filling its frame. It moves at twelve frames a second only while `isShown`, Reduce Motion
/// is off and the Mac is out of Low Power Mode; otherwise it holds the current moment still.
///
/// The frames go straight into a Core Animation layer, outside SwiftUI. A SwiftUI `TimelineView` re-evaluated
/// the whole dashboard on every display refresh (up to 120 a second on ProMotion), redrawing every card and its
/// glass, which cost about 70 CPU points; swapping one layer's image twelve times a second costs a fraction of
/// one.
struct BaturiteSceneView: View {
    let fire: SceneFire
    let season: SceneSeasonSetting
    let isShown: Bool

    @Environment(\.reduceAnimations) private var reduceMotion

    var body: some View {
        BaturiteSceneLayerView(fire: fire, season: season, isShown: isShown, reduceMotion: reduceMotion)
            .accessibilityHidden(true)
    }
}

private struct BaturiteSceneLayerView: NSViewRepresentable {
    let fire: SceneFire
    let season: SceneSeasonSetting
    let isShown: Bool
    let reduceMotion: Bool

    func makeNSView(context: Context) -> BaturiteSceneNSView { BaturiteSceneNSView() }

    func updateNSView(_ view: BaturiteSceneNSView, context: Context) {
        view.configure(fire: fire, season: season, isShown: isShown, reduceMotion: reduceMotion)
    }
}

/// Draws the scene into its layer on a timer: twelve frames a second while it moves, once a minute while it
/// holds still on screen (so the light still follows the clock), and not at all while hidden.
@MainActor
final class BaturiteSceneNSView: NSView {
    private let scene = BaturiteSceneLayers()
    private var fire: SceneFire = .calm
    private var season: SceneSeasonSetting = .automatic
    private var isShown = false
    private var reduceMotion = false
    private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    private var timer: Timer?
    private var timerInterval: TimeInterval?
    private var powerObserver: NSObjectProtocol?
    private let startedAt = Date()
    /// The scene's clock, frozen where it stopped while the scene holds still.
    private var frozenTime: Double = 0

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        if let layer { scene.attach(to: layer) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private var isAnimating: Bool {
        SceneAnimationPolicy.isAnimating(popoverShown: isShown, sceneEnabled: true, reduceMotion: reduceMotion, lowPowerMode: lowPowerMode)
    }

    func configure(fire: SceneFire, season: SceneSeasonSetting, isShown: Bool, reduceMotion: Bool) {
        let changed = fire != self.fire || season != self.season || isShown != self.isShown || reduceMotion != self.reduceMotion
        (self.fire, self.season, self.isShown, self.reduceMotion) = (fire, season, isShown, reduceMotion)
        if changed { reschedule(); draw() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            timer?.invalidate()
            (timer, timerInterval) = (nil, nil)
            if let powerObserver { NotificationCenter.default.removeObserver(powerObserver) }
            powerObserver = nil
        } else {
            powerObserver = NotificationCenter.default.addObserver(
                forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
                    self.reschedule()
                    self.draw()
                }
            }
            reschedule()
            draw()
        }
    }

    override func layout() {
        super.layout()
        scene.fit(to: bounds)
        draw()
    }

    private func reschedule() {
        let wanted: TimeInterval? = window == nil || !isShown ? nil : isAnimating ? SceneAnimationPolicy.frameInterval : 60
        guard wanted != timerInterval else { return }
        timer?.invalidate()
        timerInterval = wanted
        guard let wanted else { timer = nil; return }
        let timer = Timer(timeInterval: wanted, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.draw() }
        }
        timer.tolerance = wanted * 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func draw() {
        guard window != nil, bounds.width > 0, bounds.height > 0 else { return }
        if isAnimating { frozenTime = Date().timeIntervalSince(startedAt) }
        let state = SceneState.make(now: EnergyProbe.sceneNow(), calendar: .current, fire: EnergyProbe.sceneFire(fire), season: season)
        scene.update(for: state, size: bounds.size, time: frozenTime)
    }
}
