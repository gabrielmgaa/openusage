# Block 2: Scene drawing

The pixel-art renderer of Baturité in the Poster style, ported from the approved prototype and redrawn for the 340 pt panel. It draws a cached static layer (sky, serra, Mosteiro, chapel, waterfall rock, slope houses, town, Matriz, plaza, station) and a light animated layer on top (clouds, mist, waterfall shimmer, stars, fire front, smoke, embers, festivity motion). Repo: this fork. Depends on block 1.

## What changes

- New `Sources/OpenUsage/Support/SceneNoise.swift`: none → seeded RNG and value noise, deterministic across runs (no `SystemRandomNumberGenerator` in drawing).
- New `Sources/OpenUsage/Views/Scene/BaturiteGeometry.swift`: none → ridge profiles, tree crowns, slope houses, roof grid, palms, Matriz/Mosteiro/station frames, burn ellipse with irregular edge — all in logical points for a 340 pt width and a variable height.
- New `Sources/OpenUsage/Views/Scene/BaturitePalette.swift`: none → base colors (from the prototype's `BASE`) lit by `SceneLight`; ash grading for `out`.
- New `Sources/OpenUsage/Views/Scene/BaturiteStaticLayer.swift`: none → draws the static scene into a `CGContext` at 0.4× (≈136 px wide) with antialiasing off and returns a `CGImage`; cached by a key of (light bucket of 5 minutes, season, festivity, burnt area bucket, size).
- New `Sources/OpenUsage/Views/Scene/BaturiteAnimatedLayer.swift`: none → draws the moving parts for a time `t` into a second small context.
- New `Sources/OpenUsage/Views/Scene/BaturiteFire.swift`: none → wildfire on the dry slope: burnt crowns inside the irregular ellipse, flame clusters only on the advancing (upper) edge, smoke drifting with the wind, embers; `out` keeps the burnt area and thin smoke.
- New `Sources/OpenUsage/Views/Scene/SceneAnimationPolicy.swift`: none → pure decision `isAnimating(popoverShown:reduceMotion:lowPowerMode:sceneEnabled:)` and the frame interval (1/12 s).
- New `Sources/OpenUsage/Views/Scene/BaturiteSceneView.swift`: none → SwiftUI view: `TimelineView(.animation(minimumInterval: 1/12, paused: !isAnimating))` + `Canvas` drawing both images with `.interpolation(.none)`; observes `ProcessInfo.isLowPowerModeEnabled` through `NSProcessInfoPowerStateDidChange`; reads Reduce Motion from the existing `reduceAnimations` environment.

## Risk areas

None of the listed kinds. The real risk is energy, handled in block 5.

## Files above ~500 lines

None planned. The renderer is split by responsibility from the start (geometry, palette, static layer, animated layer, fire, view, policy); the prototype's single 300-line `baturite.js` maps to these files, each under ~250 lines. If `BaturiteStaticLayer.swift` grows past ~400 lines, split the buildings (Matriz, Mosteiro, station) into `BaturiteBuildings.swift`.

## Stops

None.

## Seams

Image tests follow `MenuBarUpdateIconTests` and `ShareCardRendererTests` (`XCTUnwrap` the `CGImage`, read pixels into a raster, compare regions with a message); pure ones follow `MeterSeverityTests`.

| Seam | Behavior | Input | Expected | Test type | Test |
|---|---|---|---|---|---|
| `SceneNoise` | Deterministic | same seed twice; two seeds | identical sequences; different sequences | Unit | `SceneNoiseTests.testTheSameSeedDrawsTheSameScene` |
| `BaturiteStaticLayer.image(for:size:)` | Renders on the pixel grid | `SceneState` at noon, 340×560 pt | `CGImage` of 136×224 px, fully opaque, more than one color | Image | `BaturiteSceneRendererTests.testTheSceneIsDrawnOnTheSmallPixelGrid` |
| Static cache | Reuses the image within a light bucket, redraws when the key changes | two frames 1 min apart; then a season change; then 6 min later | render count 1; 2; 3 | Unit (render counter injected) | `BaturiteSceneRendererTests.testTheStaticLayerIsRedrawnOnlyWhenTheLightOrSceneChanges` |
| Wildfire | Burnt slope grows with the fire and stays when out | calm, flame(0.3), blaze(1.0), out | charred-pixel count: 0 < flame < blaze ≤ out | Image | `BaturiteSceneRendererTests.testTheBurntSlopeGrowsWithTheFireAndStaysWhenItGoesOut` |
| Season | Dry season browns the lower slope | same hour, rainy vs dry | dry has more dry-palette pixels in the lower serra band | Image | `BaturiteSceneRendererTests.testTheDrySeasonBrownsTheLowerSlope` |
| Night | Windows light up at night | 12:00 vs 21:00 | warm window pixels only at night | Image | `BaturiteSceneRendererTests.testWindowsLightUpOnlyAtNight` |
| `SceneAnimationPolicy` | Animates only when shown, scene on, no Reduce Motion, no Low Power Mode | the 16 combinations | true only for shown ∧ enabled ∧ ¬reduceMotion ∧ ¬lowPower | Unit (table) | `SceneAnimationPolicyTests.testTheSceneMovesOnlyWhileShownAndNothingAsksForStillness` |

## Assumed without asking

- The scene is drawn into a pure-Swift `PixelCanvas` (straight RGBA, a shape covers a pixel when the pixel's center is inside it) instead of a `CGContext` with antialiasing off. Same crisp result, and the whole renderer builds and is tested on Linux; only `BaturiteSceneView.swift` (the `CGImage` conversion and the SwiftUI view) is macOS-only.
- Four layers instead of two: background (static), behind (animated: stars, clouds clipped to the sky, waterfall, mist, wildfire), foreground (static: town, plaza, station, Matriz), front (animated: the car, festivities). The wildfire must pass behind the town, so it cannot sit on top of one static image.
- Buildings live in `BaturiteBuildings.swift` and festivities in `BaturiteFestivities` (inside `BaturiteAnimatedLayer.swift`) from the start, keeping every file under 150 lines.
- The AI-in-use flag on the plaza mast from the prototype is dropped (decision 6). The Matriz's night light is a fixed warm white.
- New `LogTag.scene` for the one image-conversion failure path.
- When the fire is out, the burnt area keeps the largest blaze's size (radius 160): found by the test, see Result.

## Result

Linux (Swift 6.2): with block 1, 22 tests green — `SceneNoiseTests`, `BaturiteSceneRendererTests`, `SceneAnimationPolicyTests` added here. On Linux `BaturiteSceneRendererTests` runs through a harness copy that calls each `@MainActor` test via `MainActor.assumeIsolated` (swift-corelibs-xctest cannot discover `@MainActor` classes); the repository file follows the project pattern unchanged. `BaturiteSceneView.swift` is **not compiled in this session** (SwiftUI/AppKit); it compiles on the owner's Mac with the rest.

Found by the tests:
- When a limit ran out after a blaze, the burnt slope shrank (out radius 150 < blaze 160). `Burn.radius(.out)` is now 160.
- The night-lights test passed with the town's windows off (the Mosteiro and Matriz were enough). It now checks the slope, the town and the Matriz separately.

/prove — one rule broken at a time, then restored:

| Rule broken | Tests that turned red |
|---|---|
| Cache ignores the season | `BaturiteSceneRendererTests.testTheStaticLayerIsRedrawnOnlyWhenTheLightOrSceneChanges` |
| Light redrawn every minute | the cache test, plus the burnt, dry and night tests (their colors come from the stepped light) |
| Dry season leaves the slope green | `BaturiteSceneRendererTests.testTheDrySeasonBrownsTheLowerSlope` |
| Town windows dark at night | `BaturiteSceneRendererTests.testWindowsLightUpOnlyAtNight` (after tightening) |
| Nothing burns | `BaturiteSceneRendererTests.testTheBurntSlopeGrowsWithTheFireAndStaysWhenItGoesOut` |
| Flames drawn when out | `BaturiteSceneRendererTests.testTheFlamesDrawOnlyWhileTheSlopeBurns` |
| Animates in Low Power Mode | `SceneAnimationPolicyTests.testTheSceneMovesOnlyWhileShownAndNothingAsksForStillness` |
| Random without a seed | `SceneNoiseTests.testTheSameSeedDrawsTheSameScene` |

Where to look: `Sources/OpenUsage/Views/Scene/` and `Sources/OpenUsage/Support/SceneNoise.swift`.

## Rework (2026-12-01)

On the owner's Mac the scene looked much worse than the prototype: stepped edges, the sun behind the segments, the clock over the buildings, and an empty beige field below a town that stopped halfway. The owner chose "redo it crisper". Changes:

- Grid 0.5 px per point (170×280 for 340×560 pt), four screen pixels per scene pixel on Retina.
- `PixelCanvas` blends the edge pixels of ellipses and polygons by coverage (4×4 samples), as the prototype's canvas did; rectangles still snap to whole pixels.
- The whole scene sits `BaturiteGeometry.skyLift` (48 pt) lower, so the segments and the clock stand on open sky; the sun and the moon cross only the right half of the sky.
- The town runs to the bottom of the tallest panel and fades into shadow from y 330 (`groundShade`), so no empty ground shows under the cards.
- The out fire leaves radius 170 (blaze max 160): with blended edges an equal radius counted fewer burnt pixels.
