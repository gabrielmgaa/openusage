# Research: cutting the Baturité scene's energy per frame

Question: the scene costs about +1.9 CPU points with the panel open (12 fps Foundation `Timer`, CPU-drawn RGBA buffers, a CPU composite into one `CGImage` per frame, under `.ultraThinMaterial` cards). The owner wants more detail and motion. What do Apple's primary sources say we can do to spend less energy per animated frame?

Read on 2026-12-01 from Apple developer documentation (the JSON behind `developer.apple.com/documentation`), the Apple Developer Library archive guides (still served live on `developer.apple.com/library/archive`, so they are linked there directly), and WWDC session transcripts on `developer.apple.com/videos`. Code read: `Sources/OpenUsage/Views/Scene/BaturiteSceneView.swift`, `BaturiteSceneRenderer.swift`, `BaturiteAnimatedLayer.swift`, `PixelCanvas.swift`, `BaturiteFire.swift`, `BaturiteAmbient.swift`, `Support/Theme.swift`, `Views/DashboardView.swift`.

Not reachable from this session: `web.archive.org`, `support.apple.com` (Activity Monitor user guide) and `help.apple.com` (Instruments help) were refused by the network proxy, so the Activity Monitor "Energy Impact" definition and the `top`/`powermetrics` man pages are **not** cited below; where they matter it says so.

---

## TL;DR — ranked for this code, biggest expected win first

1. **Hand the loops to Core Animation (render server), not the app.** Pre-render each periodic element (flames, waterfall, twinkling stars, car, clouds, mist) once as a small sprite sheet or sprite, put it in its own `CALayer`, and loop it with a `CAKeyframeAnimation` (`calculationMode = .discrete`) on `contentsRect` or `position`, with `repeatCount = .infinity`. Apple: during a CA animation "Core Animation does all of the frame-by-frame drawing for you in hardware" ([Core Animation Basics](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/CoreAnimationBasics/CoreAnimationBasics.html), read 2026-12-01). The app's main thread then wakes zero times a second for those parts. **Must** set `preferredFrameRateRange` on every animation (e.g. min 8, max 15, preferred 12), or the compositor may run the panel at the display maximum (120 Hz on ProMotion) — see finding 3. Biggest app-CPU win; the WindowServer side must be measured.
2. **Stop live-blurring changing pixels.** The cards are `.ultraThinMaterial` over an animated background. Apple's Energy Efficiency Guide says to "avoid using [translucent blur] over content that changes frequently. Otherwise, energy cost is magnified, as both the background view and the translucent view must be updated whenever content changes" ([Avoid Extraneous Content Updates](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/UsingEfficientGraphics.html), read 2026-12-01). Options: a solid dark card fill in scene mode, or keep motion out of the regions under cards. Visual change → owner decision. Likely the biggest WindowServer/GPU win.
3. **Replace the `Timer` with `NSView.displayLink(target:selector:)` + `preferredFrameRateRange` (12 fps)** for whatever still draws on the CPU. Vsync-aligned, auto-silent when the view is hidden or off-display, and the system lowers it for Low Power Mode / thermal state. macOS 14+; this package targets macOS 15, so no availability check.
4. **Split the image into sublayers.** Static background/foreground become layer contents set every 5 minutes; only small dynamic layers change. Removes the per-frame CPU composite (`CGContext.draw` ×4 + `makeImage` copy) and shrinks what gets re-uploaded.
5. **Zero allocations per frame** in whatever stays CPU-drawn: reuse buffers, store pixels premultiplied, clear only dirty rects, avoid the copy-on-write copy in `BaturiteAnimatedLayer.behind` (`let probe = canvas`). Profile first: the per-pixel supersampled `ellipse`/`polygon` is the likely hot spot, not the upload.
6. **Throttle by system state:** keep Low Power Mode → still; add `thermalState` (`.serious` → slower/fewer particles, `.critical` → still) and window occlusion → stop.
7. **Measure WindowServer, not just OpenUsage.** Any change that moves work out of the app (1, 3, 4) can move cost into the render server. Compare scene off / still / animated for both processes on the same Mac.

Not recommended: `ProcessInfo.beginActivity` (it blocks App Nap; meant for lengthy user-initiated work), `drawsAsynchronously` / `shouldRasterize` (don't apply to image contents), IOSurface contents (undocumented as a `contents` type; small gain at 170×280).

---

## Findings per topic

### 1. `NSView.displayLink` / `CADisplayLink` vs Foundation `Timer`

**What.** `NSView.displayLink(target:selector:)` "Returns a new display link whose callback will be invoked in-sync with the display the view is on"; "If the view is hidden, or not on any display, the callback will not be invoked." macOS 14.0+ ([NSView.displayLink](https://developer.apple.com/documentation/appkit/nsview/displaylink(target:selector:)), read 2026-12-01). `NSWindow` has the same API ([NSWindow.displayLink](https://developer.apple.com/documentation/appkit/nswindow/displaylink(target:selector:)), read 2026-12-01).

**Evidence.**
- WWDC23: a display link made from a view or window "will automatically track whatever the display or view the window is on as it moves around the desktop, including suspending itself when not on a display"; the sample adds it "to the main runloop for the common modes" ([What's new in AppKit, WWDC23](https://developer.apple.com/videos/play/wwdc2023/10054/), read 2026-12-01).
- Frame rates: "actual frame rates are always a factor of the maximum refresh rate"; non-divisor requests round to the nearest factor ([CADisplayLink](https://developer.apple.com/documentation/quartzcore/cadisplaylink), read 2026-12-01). 12 is a factor of both 60 and 120, so 12 fps is exact on a 60 Hz display and on 120 Hz ProMotion.
- `preferredFrameRateRange` (macOS 14.0+): the system "can change the available range of frame rates because it factors in system policies and a person's preferences. For example, Low Power Mode, critical thermal state, and accessibility settings" ([preferredFrameRateRange](https://developer.apple.com/documentation/quartzcore/cadisplaylink/preferredframeraterange), read 2026-12-01). Default is the display maximum.
- Timer vs vsync: "A regular timer, such as an NSTimer, is very unlikely to be in perfect sync with the display. It can be out of phase or drifting"; a plain timer's wake-up "could be right in the middle of the vsync interval … you'll likely observe hitches" ([Optimize for variable refresh rate displays, WWDC21](https://developer.apple.com/videos/play/wwdc2021/10147/), read 2026-12-01). Apple: "Don't use timers or other strategies that don't properly align with the Core Animation display refresh cycle" and "limit the number of display links … Group animations with similar timings together in one `CADisplayLink`" ([Optimizing … ProMotion displays](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays), read 2026-12-01; the article is iPhone/iPad-centric).
- Use `targetTimestamp` (when the next frame shows) to compute the frame, not wall-clock `Date()` ([targetTimestamp](https://developer.apple.com/documentation/quartzcore/cadisplaylink/targettimestamp); WWDC21 10147). `isPaused` stops callbacks and is thread-safe ([isPaused](https://developer.apple.com/documentation/quartzcore/cadisplaylink/ispaused)), both read 2026-12-01.
- Higher rates cost more: "The display's refresh rate is determined by the animation with the highest frame rate in your app"; dropping a 60 fps text animation to 30 fps "could save up to 20% of the battery drain" (iPhone example) ([Power down, WWDC22](https://developer.apple.com/videos/play/wwdc2022/10083/), read 2026-12-01).

**How it applies.** Swap `Timer(timeInterval: 1/12)` in `BaturiteSceneNSView.reschedule()` for `displayLink(target:selector:)`, `preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 12, preferred: 12)`, added to `.main` in `.common`. Pause (`isPaused = true`) when not animating; keep the once-a-minute still redraw on a plain timer (a display link can't go that slow) or on a clock-step notification.

**Expected gain.** Small-to-moderate for app CPU (same number of frames), but: frames land on vsync (no half-interval jitter that today's 20% tolerance adds), the system can lower the rate under LPM/thermal pressure for us, and callbacks stop automatically when the panel is hidden. Not quantified by Apple for this case.

**Risks.** Undocumented on macOS: whether a 12 fps link lets a ProMotion panel drop the whole display to a low rate, and how it interacts with other on-screen content. The callback is an `@objc` selector on the main run loop: keep it `@MainActor`, and `invalidate()` it in `viewDidMoveToWindow` when `window == nil` (the link retains its target).

### 2. Timer tolerance, coalescing, App Nap, `beginActivity`

**Evidence.**
- Tolerance: "set the tolerance to at least 10% of the interval, for a repeating timer. Even a small amount of tolerance has significant positive impact on the power usage"; the timer fires between the fire date and fire date + tolerance; repeating timers don't drift ([Timer](https://developer.apple.com/documentation/foundation/timer); [tolerance](https://developer.apple.com/documentation/foundation/timer/tolerance), read 2026-12-01). The Mac guide: tolerance lets the system shift timers "so that multiple apps' timers can be executed at the same time", which "dramatically increases the amount of time that the processor spends idling" ([Minimize Timer Usage](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/Timers.html), read 2026-12-01). The same page lists `CVDisplayLink` among "timer APIs": a display link is still a wake-up, just a vsync-aligned one.
- Wake cost: each wake carries a fixed cost of bringing hardware out of idle; "sporadic tasks" can keep the system in an intermediate state; batch work to cut fixed cost. Rough table: 1% CPU ≈ 10% more power than idle; 10% CPU ≈ 2× idle ([Fundamental Concepts](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/FundamentalConcepts.html), read 2026-12-01).
- App Nap: applies when the app is not foreground, hasn't recently updated visible content, isn't audible, holds no `NSProcessInfo` assertions; it throttles timers but "do[es] not necessarily save energy … Don't rely on App Nap to get your app to fully idle" ([Extend App Nap](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/AppNap.html), read 2026-12-01).
- `beginActivity(options:reason:)` with `.userInitiated` "prevents the system from deferring the operations or putting your app in App Nap"; it's for lengthy (seconds to minutes) user-initiated work ([Prioritize Work at the App Level](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/PrioritizeWorkAtTheAppLevel.html); [beginActivity](https://developer.apple.com/documentation/foundation/processinfo/beginactivity(options:reason:)); [ActivityOptions](https://developer.apple.com/documentation/foundation/processinfo/activityoptions), read 2026-12-01).

**How it applies.** Today's 20% tolerance on 83 ms = up to 16.7 ms late, one full 60 Hz frame: it saves wakes by coalescing but costs pacing. With a display link (topic 1) tolerance no longer applies. Keep tolerance on the 60 s "still" timer (it could go well above 20%). Never take a `beginActivity` assertion for the scene: the panel's visibility already keeps the app awake while it matters, and an assertion would keep it from napping otherwise.

**Expected gain.** None new from tolerance (already set). The big lever is fewer wakes, i.e. topic 3.

### 3. Let the render server animate (no app wake-ups)

**What.** Pre-render frames once; let Core Animation loop them.

**Evidence.**
- "During the course of an animation, Core Animation does all of the frame-by-frame drawing for you in hardware. All you have to do is specify the start and end points"; layers cache a bitmap that the hardware manipulates, avoiding `drawRect:`-style CPU drawing on the main thread ([Core Animation Basics](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/CoreAnimationBasics/CoreAnimationBasics.html), read 2026-12-01).
- Caveat in the same page: "You would typically not use Core Animation to replace the content of a view 60 times a second, such as in a cartoon." That is a guideline for full-view flipbooks; small looped sprites at 8–12 fps are a lighter case, but it is a reason to prefer `contentsRect` over one sprite sheet (one texture, the rect moves) instead of swapping whole `contents` images.
- `contents` and `contentsRect` are animatable ([Animatable Properties](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/AnimatableProperties/AnimatableProperties.html); [contentsRect](https://developer.apple.com/documentation/quartzcore/calayer/contentsrect), read 2026-12-01). `contentsRect` is in unit coordinates.
- `CAKeyframeAnimation` with `values`/`keyTimes` ([CAKeyframeAnimation](https://developer.apple.com/documentation/quartzcore/cakeyframeanimation); [values](https://developer.apple.com/documentation/quartzcore/cakeyframeanimation/values)); `calculationMode` default is linear ([calculationMode](https://developer.apple.com/documentation/quartzcore/cakeyframeanimation/calculationmode)); `.discrete`: "Each keyframe value is used in turn, no interpolated values are calculated", needs one fewer value than `keyTimes` ([discrete](https://developer.apple.com/documentation/quartzcore/caanimationcalculationmode/discrete)), all read 2026-12-01. Discrete mode is what keeps the pixel-art "on twos" stepping (no sub-pixel shimmer), matching `PixelCanvas.snapped` today.
- Frame-rate hint per animation: `CAAnimation.preferredFrameRateRange`, macOS 12.0+ ([CAAnimation.preferredFrameRateRange](https://developer.apple.com/documentation/quartzcore/caanimation/preferredframeraterange), read 2026-12-01; the page has no discussion text). Apple: "You can provide timing hints for any `CAAnimation` … to improve visual appearance or save power" and "Take advantage of power-saving opportunities by using lower refresh rates whenever possible. Higher refresh rates can result in significant power consumption" ([ProMotion article](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays), read 2026-12-01).
- Pause/resume all of a layer's animations with `speed = 0` + `timeOffset` ([Advanced Animation Tricks](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/AdvancedAnimationTricks/AdvancedAnimationTricks.html), read 2026-12-01) — maps to Reduce Motion / Low Power Mode "hold still". `isRemovedOnCompletion` defaults to true ([isRemovedOnCompletion](https://developer.apple.com/documentation/quartzcore/caanimation/isremovedoncompletion)); with `repeatCount = .infinity` it never completes.
- `CAEmitterLayer` "emits, animates, and renders a particle system" from `CAEmitterCell`s (birth rate, lifetime, velocity, acceleration, color/alpha speed, `contentsRect`, `magnificationFilter`) ([CAEmitterLayer](https://developer.apple.com/documentation/quartzcore/caemitterlayer); [CAEmitterCell](https://developer.apple.com/documentation/quartzcore/caemittercell), read 2026-12-01). Particle positions are continuous (no pixel snapping); set the cell's `magnificationFilter` to nearest so each particle stays a hard pixel.

**Render server vs app cost.** Apple documents that the render server is a separate process with its own CPU (prepare) and GPU (render) stages and that "even though the render server is a separate process, it performs work on behalf of the app" ([Understanding hitches in your app](https://developer.apple.com/documentation/xcode/understanding-hitches-in-your-app), read 2026-12-01). Apple does **not** publish the per-frame cost of a running keyframe or emitter animation in the render server, nor whether a `.discrete` animation forces a composite every vsync or only at keyframe changes. Treat both as unknowns to measure (WindowServer CPU, Quartz Debug flashing).

**How it applies (element by element).**
- *Flames* (8 fps beat, `BaturiteFire`): pre-render N frames per fire step (`fireStep` already keys the static cache) into one sprite sheet; one layer per cluster or one layer for the whole edge; discrete `contentsRect` loop. Today the flames use noise on `beat`, so they never repeat; a loop (e.g. 2–3 s) is a visible art change → owner call.
- *Waterfall streaks* (8 fps): a tall strip texture scrolled with discrete `contentsRect.origin.y` keyframes.
- *Stars* (4 fps twinkle): one small layer per star (or a few groups), discrete `opacity` keyframes with three levels; shooting star = a short sprite with `position` keyframes and a long `beginTime` cadence (or keep it CPU-drawn on its 23 s period).
- *Car, clouds, mist*: a sprite each, discrete `position` keyframes at whole-pixel steps (precomputed from `snapped`), `repeatCount = .infinity`. A linear `CABasicAnimation` would interpolate sub-pixel positions and shimmer.
- *Embers, smoke puffs, fireflies, confetti*: candidates for `CAEmitterLayer` (or keep them CPU-drawn in one small layer).
- *Light changes* (5-minute steps) and season/festivity/fire changes: rebuild sprites then, not per frame.

**Expected gain.** For the parts moved, app main-thread wake-ups drop from 12/s to ~0/s while the panel is open. Since the measured +1.9 points is app CPU, this is the largest app-side lever. Net energy depends on render-server cost (unknown).

**Risks.**
- Compositor frame rate: without a `preferredFrameRateRange`, a CA animation may make the system composite at the display max (on ProMotion, up to 120 Hz) — 10× today's 12 updates/s, and each composite redoes the card blur (topic 6). Set the range on **every** animation, and verify it holds on macOS (the docs on this are iOS-centric).
- Memory: sprite sheets are small (one 170×280 RGBA frame ≈ 190 KB; a 24-frame sheet of a 40×30 flame cluster ≈ 115 KB).
- Repetition is visible if loops are short; choose co-prime loop lengths per element.
- Keeping "everything moves on a whole pixel" requires discrete keyframes and `magnificationFilter = .nearest` on every layer/cell.
- Elements that depend on others (sky clip `aboveRidge`, fire glow lighting smoke) need masks or baked-in variants.

### 4. Several `CALayer`s instead of one full image per frame

**Evidence.**
- Assigning a `CGImage` to `contents` makes the layer "use your image rather than create a separate backing store"; best "for layer content that never, or rarely, changes" ([contents](https://developer.apple.com/documentation/quartzcore/calayer/contents); [Setting Up Layer Objects](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/SettingUpLayerObjects/SettingUpLayerObjects.html), read 2026-12-01). The `contents` page also warns that for a layer tied to a view, the view may replace `contents` — use standalone sublayers for the pieces, keep `layerContentsRedrawPolicy = .never` on the host view (it is today).
- Layering simple pieces in the compositor "can be much faster than drawing one large complex path. That is because the drawing operations happen on the CPU whereas compositing takes place on the GPU"; set layer sizes to integral values; "Use Opaque Layers Whenever Possible" — but an assigned image keeps its alpha regardless of `isOpaque` ([Improving Animation Performance](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/ImprovingAnimationPerformance/ImprovingAnimationPerformance.html); [isOpaque](https://developer.apple.com/documentation/quartzcore/calayer/isopaque), read 2026-12-01).
- "Draw to smaller portions of the screen—only the portions that are changing" ([Avoid Extraneous Content Updates](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/UsingEfficientGraphics.html)); "calculate the smallest region that needs updating … Avoid view layouts where updating one layer requires the system to redraw other overlapping layers" ([Improving your app's rendering efficiency](https://developer.apple.com/documentation/xcode/improving-your-app-s-rendering-efficiency), read 2026-12-01).

**How it applies.** Replace `BaturiteSceneImages.composite` with a host layer holding: `background` (static contents; possibly an alpha-less `CGImage`, e.g. `.noneSkipLast` — Apple says no alpha channel means "the compositor does not need to blend", but says it of the `opaque` property, so that this carries over to an alpha-less image is our inference), animated sublayers (topic 3), `foreground` (static), and front sprites. Whatever stays CPU-drawn gets its own small layer sized to its bounding box (e.g. smoke column), not 170×280.

**Expected gain.** Removes per frame: 4 `CGContext.draw` calls, `makeImage`'s copy, and uploading the static 2/4 of the pixels. Moderate CPU win; also less texture upload per frame. Not quantified by Apple.

**Risks.** More layers = more blending in the render server (GPU), cheap per Apple's guidance but measurable; z-order must match today's back-to-front order.

### 5. Per-frame allocations and copies

**What the code does per frame today** (from reading it): two new `PixelCanvas` buffers (170×280×4 = 190 KB each, zero-filled); in `behind`, `let probe = canvas` followed by mutation forces a copy-on-write copy of the whole buffer; `premultipliedPixels` copies each buffer; `Data(...)` copies again; `CGImage` over a `CGDataProvider`; four `CGContext.draw`s; `makeImage`. `polygon` allocates a `coverage` array per call and a `crossings` array per sub-row. `ellipse` tests 16 sub-samples for every pixel of its bounding box (smoke puffs reach radius 20 logical points).

**Evidence.**
- `makeImage()`: "created by a copy operation … In some cases the copy operation actually follows copy-on-write semantics … you may want to use the resulting image and release it before you perform additional drawing into the bitmap graphics context. In this way, you can avoid the actual physical copy" ([makeImage()](https://developer.apple.com/documentation/coregraphics/cgcontext/makeimage()), read 2026-12-01). Here the previous image is still held by `layer.contents` when the next frame clears the context, so the physical copy likely happens every frame.
- `CGDataProvider(data:)` reads from a `CFData` ([init(data:)](https://developer.apple.com/documentation/coregraphics/cgdataprovider/init(data:))); `CGImage(width:…provider:…)` takes raw data matching the format ([CGImage init](https://developer.apple.com/documentation/coregraphics/cgimage/init(width:height:bitspercomponent:bitsperpixel:bytesperrow:space:bitmapinfo:provider:decode:shouldinterpolate:intent:))), read 2026-12-01.
- "Reuse structures and objects to avoid the overhead of releasing and reallocating instances"; "Cache frequently used results" ([Scheduling CPU work efficiently](https://developer.apple.com/documentation/xcode/scheduling-cpu-work-efficiently), read 2026-12-01).
- IOSurface: "Share hardware-accelerated buffer data (framebuffers and textures) across multiple processes" ([IOSurface](https://developer.apple.com/documentation/iosurface), read 2026-12-01). The `CALayer.contents` reference documents only `CGImage` and `NSImage` as values ([contents](https://developer.apple.com/documentation/quartzcore/calayer/contents)); IOSurface as layer contents is **not documented** there. Not recommended.
- `contentsFormat` is a storage-format hint (default RGBA8) ([contentsFormat](https://developer.apple.com/documentation/quartzcore/calayer/contentsformat)); `drawsAsynchronously` only defers drawing commands of a layer's own graphics context ([drawsAsynchronously](https://developer.apple.com/documentation/quartzcore/calayer/drawsasynchronously)); `shouldRasterize` renders the layer to a bitmap before compositing ([shouldRasterize](https://developer.apple.com/documentation/quartzcore/calayer/shouldrasterize)) — none helps when we assign finished images. All read 2026-12-01.

**How it applies.** Keep two long-lived buffers per CPU-drawn layer, store pixels premultiplied (`blend` writes premultiplied values; drop the per-frame conversion pass), clear only the previous frame's dirty rect, and wrap the buffer once per frame without `Data` copies (e.g. a `CGContext` over an owned buffer, then `makeImage`, double-buffered so the image handed to the layer is never the one being drawn). Pass the sky clip as a precomputed per-column ridge height instead of a closure that reads a copied canvas. Hoist `coverage`/`crossings` into reusable scratch arrays.

**Expected gain.** Moderate on app CPU; the exact split between drawing and copying is unknown until Time Profiler runs (topic 8). At 190 KB per buffer the copies are ~1.3 MB/frame (~16 MB/s), so the supersampled shape fill is probably the bigger cost.

**Risks.** Double-buffering logic; premultiplied blending math changes (cover with the existing pixel tests).

### 6. Backdrop blur / materials over changing content

**Evidence.**
- "Reduce the use of opacity, such as in views that exhibit a translucent blur. If you need to use opacity, avoid using it over content that changes frequently. Otherwise, energy cost is magnified, as both the background view and the translucent view must be updated whenever content changes" ([Avoid Extraneous Content Updates](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/UsingEfficientGraphics.html), read 2026-12-01).
- "Prefer simple backgrounds — for example, solid colors — to complex effects like `UIVisualEffectView`"; for Liquid Glass, "the system performs additional calculations to update the Liquid Glass appearance when your app updates screen regions around the Liquid Glass effect" ([Improving your app's rendering efficiency](https://developer.apple.com/documentation/xcode/improving-your-app-s-rendering-efficiency), read 2026-12-01).
- Visual-effect views need an offscreen pass: "the renderer must copy what's beneath the visual effect view to another texture with an offscreen pass", "common across iOS, tvOS and macOS" ([Demystify and eliminate hitches in the render phase](https://developer.apple.com/videos/play/tech-talks/10857/), read 2026-12-01).
- Behind- vs within-window: behind-window blending uses the content behind the window; in-window blending uses the window's own content ([NSVisualEffectView](https://developer.apple.com/documentation/appkit/nsvisualeffectview); [BlendingMode](https://developer.apple.com/documentation/appkit/nsvisualeffectview/blendingmode-swift.enum), read 2026-12-01). SwiftUI `Material` "blurs a background that's part of your app, but not what appears behind your app" ([Material](https://developer.apple.com/documentation/swiftui/material), read 2026-12-01) — so the cards' `.ultraThinMaterial` samples the scene (in-app content), i.e. it is exactly the "blur over changing content" case. Apple gives **no** relative energy cost of behind- vs within-window blending; what matters per the guidance is whether the pixels under the blur change.
- `NSVisualEffectView.state` can be inactive/active/follows-window ([state](https://developer.apple.com/documentation/appkit/nsvisualeffectview/state-swift.property), read 2026-12-01) — irrelevant for SwiftUI `Material`.

**How it applies.** `Theme.swift`, `.scene` case: `.fill(.ultraThinMaterial)` + 34% black. Every scene frame that changes pixels under a card re-runs that card's blur in the render server. Options, cheapest first: (a) solid/semi-opaque dark fill, no material, in scene mode; (b) keep the material but keep animated regions out from under the cards (cards scroll, so this is fragile); (c) a static pre-blurred copy of the static layers under the cards (complex). The owner decides; it changes the look.

**Expected gain.** Likely large on the WindowServer/GPU side and it scales with each new animated detail. Not quantified by Apple. Today's measurement can't see it (WindowServer was too noisy), which is why topic 8 matters.

### 7. Occlusion, Low Power Mode, thermal state

**Evidence.**
- Occlusion: "As soon as your app or any of its windows becomes hidden, your app should immediately halt any work that is no longer useful"; per-window `windowDidChangeOcclusionState`; a status item counts as visible while the menu bar is ([Notify Your App When Visibility Changes](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/WorkWhenVisible.html), read 2026-12-01). `occlusionState` contains `.visible` when any part is visible ([occlusionState](https://developer.apple.com/documentation/appkit/nswindow/occlusionstate-swift.property)); the notification lets you "save power by halting expensive operations that the user can't see" ([didChangeOcclusionStateNotification](https://developer.apple.com/documentation/appkit/nswindow/didchangeocclusionstatenotification)), read 2026-12-01.
- Low Power Mode on macOS 12+: query `isLowPowerModeEnabled` after `NSProcessInfoPowerStateDidChange`; "take appropriate steps to reduce activity" ([isLowPowerModeEnabled](https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled); [NSProcessInfoPowerStateDidChange](https://developer.apple.com/documentation/foundation/nsnotification/name-swift.struct/nsprocessinfopowerstatedidchange)); suggested: "Reducing display updates", "Minimizing animations" ([Responding to power notifications](https://developer.apple.com/documentation/xcode/responding-to-power-notifications)), read 2026-12-01. Already implemented (scene holds still).
- Thermal state: `.fair` — defer non-immediate work; `.serious` — "Reduce networking and location activity, screen updates, and animations", and on the enum page "Reduce the target framerate from 60 FPS to 30 FPS", "Reduce the level of detail in rendered content by using fewer particles or lower-resolution textures"; `.critical` — "reduce or stop all work" ([Responding to power notifications](https://developer.apple.com/documentation/xcode/responding-to-power-notifications); [serious](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum/serious); [critical](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum/critical); [fair](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum/fair)). To get `thermalStateDidChangeNotification` "you must access the `thermalState` property prior to registering" ([thermalStateDidChangeNotification](https://developer.apple.com/documentation/foundation/processinfo/thermalstatedidchangenotification)). All read 2026-12-01.

**How it applies.** Extend `SceneAnimationPolicy` with `thermalState` and `windowVisible` inputs: `.serious` → 6 fps and no particles/emitters (pause emitter `birthRate`), `.critical` → still; occluded window → stop (display link already stops when off-display; occlusion covers "behind another window"). With CA animations, pausing = `speed = 0` on the scene's root layer.

**Expected gain.** Zero in the normal case; protects hot/battery cases. Cheap to add.

### 8. Measuring

**Evidence.**
- Instruments: Time Profiler for CPU hot spots; the Hitches template (Instruments 12+) shows render-server work and the "render count" of offscreen passes ([Demystify and eliminate hitches in the render phase](https://developer.apple.com/videos/play/tech-talks/10857/); [Explore UI animation hitches and the render loop](https://developer.apple.com/videos/play/tech-talks/10855/), read 2026-12-01). "To find and understand hitches, you need to look at the work on the main thread and the work on the render server" ([Understanding hitches](https://developer.apple.com/documentation/xcode/understanding-hitches-in-your-app), read 2026-12-01).
- Core Animation FPS instrument shows frame rate over time ([Power down, WWDC22](https://developer.apple.com/videos/play/wwdc2022/10083/), read 2026-12-01; shown on iOS).
- Power Profiler "is available on iPhone with iOS 26 or later, and iPad with iPadOS 26 or later" — **not documented for macOS** ([Measuring your app's power use with Power Profiler](https://developer.apple.com/documentation/xcode/measuring-your-app-s-power-use-with-power-profiler); [WWDC25 226](https://developer.apple.com/videos/play/wwdc2025/226/), read 2026-12-01).
- Xcode Energy Impact gauge shows CPU use and "CPU Wake Overhead" ([Ultimate application performance survival guide, WWDC21](https://developer.apple.com/videos/play/wwdc2021/10181/); [Analyzing your app's battery use](https://developer.apple.com/documentation/xcode/analyzing-your-app-s-battery-use), read 2026-12-01). This SwiftPM app isn't run from Xcode today, so it's optional.
- Activity Monitor's Energy pane has App Nap and Preventing Sleep columns; `pmset -g assertions` lists power assertions ([Extend App Nap](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/AppNap.html); [Prioritize Work at the App Level](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/PrioritizeWorkAtTheAppLevel.html), read 2026-12-01). How "Energy Impact" is computed: the Activity Monitor user guide on support.apple.com was unreachable here; not cited.
- Quartz Debug "Flash screen updates" paints regions about to update yellow — the direct way to see whether a `.discrete` CA animation or the card blur updates more than expected ([Avoid Extraneous Content Updates](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/UsingEfficientGraphics.html), read 2026-12-01).
- `top -stats power` and `powermetrics`: their definitions live in the macOS man pages (`man top`, `man powermetrics`), which could not be read from this Linux session. `script/measure_energy.sh` already uses `top -l … -stats pid,cpu,power`.

**Attributing WindowServer cost to us.** No Apple page gives a per-client split of WindowServer energy. Practical A/B: sample `top` for both `OpenUsage` and `WindowServer` pids in the same run, over four phases with nothing else on screen changing: panel closed; panel open scene off; scene still; scene animated. The WindowServer delta between "still" and "animated" is the render cost of our animation (repeat 3× to beat noise). Pair with Quartz Debug flashing and the Hitches instrument's render track.

---

## Proposed plan for this codebase

Each step is measured before the next one (extended `script/measure_energy.sh`). Steps 4 and 5 change the look → owner sign-off first.

1. **Baseline and attribution.** `script/measure_energy.sh`: also sample the WindowServer pid; add a "scene still" phase (Low Power Mode on, or a debug flag). Run Time Profiler on the animated scene to split drawing vs copying. `docs/debugging.md`: describe the new phases.
2. **Display link.** `Views/Scene/BaturiteSceneView.swift`: `BaturiteSceneNSView` uses `displayLink(target:selector:)` with `preferredFrameRateRange` 8…12, preferred 12, `.common` mode, `isPaused` when not animating, `invalidate()` on leaving the window; scene time from `targetTimestamp`. Keep a 60 s timer (with generous tolerance) for the still state. `BaturiteSceneRenderer.swift`: `SceneAnimationPolicy.frameInterval` becomes a frame-rate constant. `Tests/OpenUsageTests/SceneAnimationPolicyTests.swift`: update.
3. **Layer split + zero-copy buffers.** `BaturiteSceneView.swift`: `BaturiteSceneImages` becomes a small layer tree (background, behind, foreground, front), statics set only when `staticRenderCount` changes; opaque background image. `PixelCanvas.swift`: premultiplied storage, reusable buffers, dirty-rect clear, scratch arrays in `polygon`. `BaturiteAnimatedLayer.swift`: ridge clip from a per-column table instead of `let probe = canvas`. Existing pixel tests guard the output.
4. **Move loops into Core Animation** (owner: accept looping flames/water). New `Views/Scene/BaturiteSpriteLayers.swift` (sprite-sheet builder + layer/animation setup, discrete keyframes, `preferredFrameRateRange` on each animation, `magnificationFilter = .nearest`), and possibly `BaturiteEmitters.swift` for embers/fireflies/confetti. Shrink `BaturiteAnimatedLayer.swift`, `BaturiteFire.swift`, `BaturiteAmbient.swift` to what can't loop. Tests: sprite sheets are deterministic per state; frame count/size; animations carry the frame-rate range. Re-measure WindowServer; verify with Quartz Debug.
5. **Card material in scene mode** (owner decision). `Support/Theme.swift`, `.scene` case: try a solid dark fill (no `.ultraThinMaterial`); A/B the WindowServer number.
6. **Thermal + occlusion.** `BaturiteSceneRenderer.swift`: `SceneAnimationPolicy` gains `thermalState` and window visibility (`.serious` → fewer particles / 6 fps, `.critical` → still). `BaturiteSceneView.swift`: observe `thermalStateDidChangeNotification` (read `thermalState` first) and `NSWindow.didChangeOcclusionStateNotification`. `SceneAnimationPolicyTests.swift`: table cases.
7. **Docs.** `docs/dashboard.md` (scene behavior: what pauses when), `docs/debugging.md` (measurement), this plan's block files.

## Open questions

- Does a `.discrete` `CAKeyframeAnimation` (with `preferredFrameRateRange` max 12) make WindowServer composite only at keyframe changes, or every vsync? Not documented; measure with Quartz Debug and WindowServer CPU.
- Is `CAAnimation.preferredFrameRateRange` honored on macOS the way the iPhone/iPad ProMotion article describes? The macOS page has no discussion text.
- `CAEmitterLayer` has no frame-rate hint of its own; at what rate does it drive compositing on a 120 Hz MacBook Pro display? Not documented.
- Do CA animations in the panel keep costing render-server time while the panel is ordered out? Display links stop off-display (documented); for running CA animations it isn't documented — remove or pause them on hide to be safe.
- Is the owner OK with looping (repeating) flames/waterfall, and with cards losing the live blur in scene mode?
- How is Activity Monitor's "Energy Impact" computed, and what exactly is `top`'s `POWER` column? Needs the Activity Monitor guide (support.apple.com) and the local man pages; not reachable here.

## Sources (all read 2026-12-01)

Apple Developer Library archive — Energy Efficiency Guide for Mac Apps
- [Fundamental Concepts](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/FundamentalConcepts.html)
- [Extend App Nap](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/AppNap.html)
- [Notify Your App When Visibility Changes](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/WorkWhenVisible.html)
- [Minimize Timer Usage](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/Timers.html)
- [Avoid Extraneous Content Updates](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/UsingEfficientGraphics.html)
- [Prioritize Work at the App Level](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/PrioritizeWorkAtTheAppLevel.html)

Apple Developer Library archive — Core Animation Programming Guide
- [Core Animation Basics](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/CoreAnimationBasics/CoreAnimationBasics.html)
- [Setting Up Layer Objects](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/SettingUpLayerObjects/SettingUpLayerObjects.html)
- [Animating Layer Content](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/CreatingBasicAnimations/CreatingBasicAnimations.html)
- [Advanced Animation Tricks](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/AdvancedAnimationTricks/AdvancedAnimationTricks.html)
- [Improving Animation Performance](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/ImprovingAnimationPerformance/ImprovingAnimationPerformance.html)
- [Animatable Properties](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CoreAnimation_guide/AnimatableProperties/AnimatableProperties.html)

Apple Developer Documentation — AppKit / SwiftUI
- [NSView.displayLink(target:selector:)](https://developer.apple.com/documentation/appkit/nsview/displaylink(target:selector:))
- [NSWindow.displayLink(target:selector:)](https://developer.apple.com/documentation/appkit/nswindow/displaylink(target:selector:))
- [NSWindow.occlusionState](https://developer.apple.com/documentation/appkit/nswindow/occlusionstate-swift.property)
- [NSWindow.didChangeOcclusionStateNotification](https://developer.apple.com/documentation/appkit/nswindow/didchangeocclusionstatenotification)
- [NSView.layerContentsRedrawPolicy](https://developer.apple.com/documentation/appkit/nsview/layercontentsredrawpolicy-swift.property)
- [NSView.wantsUpdateLayer](https://developer.apple.com/documentation/appkit/nsview/wantsupdatelayer)
- [NSView.updateLayer()](https://developer.apple.com/documentation/appkit/nsview/updatelayer())
- [NSVisualEffectView](https://developer.apple.com/documentation/appkit/nsvisualeffectview)
- [NSVisualEffectView.BlendingMode](https://developer.apple.com/documentation/appkit/nsvisualeffectview/blendingmode-swift.enum)
- [NSVisualEffectView.state](https://developer.apple.com/documentation/appkit/nsvisualeffectview/state-swift.property)
- [SwiftUI Material](https://developer.apple.com/documentation/swiftui/material)

Apple Developer Documentation — Core Animation (QuartzCore)
- [CADisplayLink](https://developer.apple.com/documentation/quartzcore/cadisplaylink)
- [CADisplayLink.preferredFrameRateRange](https://developer.apple.com/documentation/quartzcore/cadisplaylink/preferredframeraterange)
- [CADisplayLink.isPaused](https://developer.apple.com/documentation/quartzcore/cadisplaylink/ispaused)
- [CADisplayLink.targetTimestamp](https://developer.apple.com/documentation/quartzcore/cadisplaylink/targettimestamp)
- [CADisplayLink.add(to:forMode:)](https://developer.apple.com/documentation/quartzcore/cadisplaylink/add(to:formode:))
- [CAFrameRateRange](https://developer.apple.com/documentation/quartzcore/caframeraterange)
- [CAAnimation.preferredFrameRateRange](https://developer.apple.com/documentation/quartzcore/caanimation/preferredframeraterange)
- [CAAnimation.isRemovedOnCompletion](https://developer.apple.com/documentation/quartzcore/caanimation/isremovedoncompletion)
- [Optimizing iPhone and iPad apps to support ProMotion displays](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays)
- [CAKeyframeAnimation](https://developer.apple.com/documentation/quartzcore/cakeyframeanimation)
- [CAKeyframeAnimation.values](https://developer.apple.com/documentation/quartzcore/cakeyframeanimation/values)
- [CAKeyframeAnimation.calculationMode](https://developer.apple.com/documentation/quartzcore/cakeyframeanimation/calculationmode)
- [CAAnimationCalculationMode.discrete](https://developer.apple.com/documentation/quartzcore/caanimationcalculationmode/discrete)
- [CALayer](https://developer.apple.com/documentation/quartzcore/calayer)
- [CALayer.contents](https://developer.apple.com/documentation/quartzcore/calayer/contents)
- [CALayer.contentsRect](https://developer.apple.com/documentation/quartzcore/calayer/contentsrect)
- [CALayer.contentsFormat](https://developer.apple.com/documentation/quartzcore/calayer/contentsformat)
- [CALayer.isOpaque](https://developer.apple.com/documentation/quartzcore/calayer/isopaque)
- [CALayer.drawsAsynchronously](https://developer.apple.com/documentation/quartzcore/calayer/drawsasynchronously)
- [CALayer.shouldRasterize](https://developer.apple.com/documentation/quartzcore/calayer/shouldrasterize)
- [CALayer.magnificationFilter](https://developer.apple.com/documentation/quartzcore/calayer/magnificationfilter)
- [CAEmitterLayer](https://developer.apple.com/documentation/quartzcore/caemitterlayer)
- [CAEmitterCell](https://developer.apple.com/documentation/quartzcore/caemittercell)

Apple Developer Documentation — Foundation / Core Graphics / IOSurface / Core Video
- [Timer](https://developer.apple.com/documentation/foundation/timer)
- [Timer.tolerance](https://developer.apple.com/documentation/foundation/timer/tolerance)
- [ProcessInfo.beginActivity(options:reason:)](https://developer.apple.com/documentation/foundation/processinfo/beginactivity(options:reason:))
- [ProcessInfo.ActivityOptions](https://developer.apple.com/documentation/foundation/processinfo/activityoptions)
- [ProcessInfo.isLowPowerModeEnabled](https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled)
- [NSProcessInfoPowerStateDidChange](https://developer.apple.com/documentation/foundation/nsnotification/name-swift.struct/nsprocessinfopowerstatedidchange)
- [ProcessInfo.thermalState](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.property)
- [ProcessInfo.ThermalState](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum)
- [ThermalState.fair](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum/fair)
- [ThermalState.serious](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum/serious)
- [ThermalState.critical](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum/critical)
- [ProcessInfo.thermalStateDidChangeNotification](https://developer.apple.com/documentation/foundation/processinfo/thermalstatedidchangenotification)
- [CGContext.makeImage()](https://developer.apple.com/documentation/coregraphics/cgcontext/makeimage())
- [CGImage init(width:height:…provider:…)](https://developer.apple.com/documentation/coregraphics/cgimage/init(width:height:bitspercomponent:bitsperpixel:bytesperrow:space:bitmapinfo:provider:decode:shouldinterpolate:intent:))
- [CGDataProvider init(data:)](https://developer.apple.com/documentation/coregraphics/cgdataprovider/init(data:))
- [IOSurface](https://developer.apple.com/documentation/iosurface)
- [IOSurfaceRef](https://developer.apple.com/documentation/iosurface/iosurfaceref)
- [CVDisplayLink](https://developer.apple.com/documentation/corevideo/cvdisplaylink)

Apple Developer Documentation — Xcode performance articles
- [Reducing your app's battery use](https://developer.apple.com/documentation/xcode/reducing-your-app-s-battery-use)
- [Improving your app's rendering efficiency](https://developer.apple.com/documentation/xcode/improving-your-app-s-rendering-efficiency)
- [Responding to power notifications](https://developer.apple.com/documentation/xcode/responding-to-power-notifications)
- [Scheduling CPU work efficiently](https://developer.apple.com/documentation/xcode/scheduling-cpu-work-efficiently)
- [Understanding hitches in your app](https://developer.apple.com/documentation/xcode/understanding-hitches-in-your-app)
- [Analyzing your app's battery use](https://developer.apple.com/documentation/xcode/analyzing-your-app-s-battery-use)
- [Measuring your app's power use with Power Profiler](https://developer.apple.com/documentation/xcode/measuring-your-app-s-power-use-with-power-profiler)
- [Addressing CPU bottlenecks](https://developer.apple.com/documentation/xcode/addressing-cpu-bottlenecks)

WWDC sessions and tech talks (transcripts)
- [What's new in AppKit — WWDC23](https://developer.apple.com/videos/play/wwdc2023/10054/)
- [Optimize for variable refresh rate displays — WWDC21](https://developer.apple.com/videos/play/wwdc2021/10147/)
- [Power down: Improve battery consumption — WWDC22](https://developer.apple.com/videos/play/wwdc2022/10083/)
- [Ultimate application performance survival guide — WWDC21](https://developer.apple.com/videos/play/wwdc2021/10181/)
- [Profile and optimize power usage in your app — WWDC25](https://developer.apple.com/videos/play/wwdc2025/226/)
- [Improving Battery Life and Performance — WWDC19](https://developer.apple.com/videos/play/wwdc2019/417/) (read; nothing specific to this question)
- [Explore UI animation hitches and the render loop — Tech Talks](https://developer.apple.com/videos/play/tech-talks/10855/)
- [Demystify and eliminate hitches in the render phase — Tech Talks](https://developer.apple.com/videos/play/tech-talks/10857/)

Tried, not reachable from this session: web.archive.org, support.apple.com (Activity Monitor guide), help.apple.com (Instruments help). The WWDC13/14 energy sessions (209, 710, 215, 419) returned empty pages on developer.apple.com.
