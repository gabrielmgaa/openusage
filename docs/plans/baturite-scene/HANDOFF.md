# Hand-off: the Baturité scene, continued on the owner's Mac

Everything a new Claude Code session on the owner's Mac needs to pick up this work. Read it whole, then
`energy-loop.md`, then `research-performance.md`.

## Who and how

- The owner writes in Portuguese. **Reply in Portuguese**; keep everything in the repo (code, comments, docs,
  commit messages) in **English**. The scene's on-screen caption is Portuguese ("Noite · Natal · Baturité").
- The owner wants the work done **automatically**: make changes, test, measure, keep what wins, and come back
  only with the best results and a short report. Do not stop to ask between steps, except for the decisions
  marked **owner decides** below.
- Read `AGENTS.md` first: it is the repo's rulebook (no hot reload, docs updated with logic changes, files
  under ~500 lines, regression tests for bugs, title case for titles, no proactive tooltips, PR format).

## The repo

- This is the owner's fork, `gabrielmgaa/openusage`, of OpenUsage (a SwiftPM SwiftUI menu-bar app showing AI
  usage). Remote `origin` is the fork.
- Work branch: **`feat/baturite-scene-0.7`**, based on the official **v0.7.16**. Push only there:
  `git push origin HEAD:feat/baturite-scene-0.7`. A `0.8` attempt exists elsewhere; ignore it.
- Install the fork on the Mac: `script/install_fork.sh`. It builds, replaces `/Applications/OpenUsage.app`
  and moves the old app to `~/OpenUsage-backup-<date>.app` (never deletes it). Same bundle id, so settings
  carry over; no update feed.
- Dev run: `script/build_and_run.sh`. Every code change needs the running app quit, rebuilt and relaunched.

## Hard rules

- **Never** bump the version, cut a release, open a PR, or touch `script/release.sh`,
  `.github/workflows/release.yml`, the appcast URL or the Sparkle key, unless the owner asks in so many words.
- Never include the owner's email or personal details in requests to outside services.
- The official look of 0.7.16 stays: Cost card, numbers in the menu bar, system font. **No pixel-art menu bar
  logos** (tried and rejected, reverted in af51016).
- Energy budget (from `bloco-5-energy-check.md`): with the panel closed the scene adds nothing; with it open,
  at most **+3 CPU points** on average. Low Power Mode and Reduce Motion freeze the scene.

## What the scene is

An animated pixel-art view of Baturité (Ceará) at the top of the panel: sky, serra with forest, the Mosteiro
dos Jesuítas on the slope, waterfall on the rock, the town, the Matriz (white with yellow trim, ribbed domes,
clock on the right tower), the plaza with palms. A wildfire on the serra grows with AI usage. Light follows
the clock; rainy (Jan–Jun) vs dry season; festive dates: Carnaval, São João, 7 de Setembro, Natal, Ano Novo
(fireworks), Friday night.

Code: `Sources/OpenUsage/Views/Scene/` (drawing) and `Sources/OpenUsage/Models/Scene/` (calendar, fire,
state). Tests: `Tests/OpenUsageTests/Scene*.swift`, `BaturiteSceneRendererTests.swift`. Behaviour doc:
`docs/dashboard.md`.

How it draws:

- `PixelCanvas`: pure-Swift RGBA buffer, 0.5 px per point (170 px across the 340 pt panel), coverage
  antialiasing, `hard:` polygons for crisp shapes, `snapped(x:y:)` so moving things land on whole pixels.
- `BaturiteSceneRenderer`: four layers. `background` and `foreground` are static and cached per five-minute
  light step (static detail is free per frame). `behind` and `front` are redrawn every frame
  (`BaturiteAnimatedLayer`, `BaturiteAmbient`, `BaturiteFire`, `BaturiteFestivities`).
- `BaturiteAmbient.step(t, fps:)` holds small motions on twos or fours, like hand-animated pixel art.
- `BaturiteSceneView`: an `NSViewRepresentable` whose layer-backed `NSView` redraws from a `Timer` at 12 fps
  (RunLoop `.common`, 20% tolerance), once a minute while still, never while hidden. The four layers are
  composited into one `CGImage` in a reused `CGContext` and set as `layer.contents`.

## History in short

| Commit | What |
|---|---|
| 9040b66 | Scene ported to 0.7.16 |
| 278da24 → af51016 | Pixel menu bar logos, then reverted (owner rejected) |
| a1a72ab | Livelier animation at lower cost per frame |
| 3226f7e | Matriz true to the owner's photos, detailed town, more festive dates |
| bc9379b | **Energy fix**: SwiftUI `TimelineView` cost +73.6 CPU points (it redrew the whole dashboard every display refresh); replaced by the `NSView` layer and 12 fps timer |
| 72c9dc1 | Energy check recorded: now **+1.92** CPU points with the panel open |
| 3645454 | Serra (haze, shaded crowns, gullies, outcrops, rock face), Mosteiro on the pixel grid, palms |
| 4ee02b8 | `research-performance.md`: how to lower the cost further |
| 8f93f53 | `energy-loop.md`: the automated loop |

Measured numbers (owner's Mac, macOS 27.2.1, panel open): OpenUsage 0.41% scene off, 2.33% scene on.
Panel closed: 0.30% (likely the app's own refreshes; a closed run with the scene off would confirm).
Per-frame render cost (Linux bench): 0.16–0.29 ms.

## What to do now

1. `git pull`, `swift build`, `swift test` to see the baseline is green on the Mac.
2. Run the loop in **`energy-loop.md`**: step 0 (hands-free `measure_energy.sh --auto`), then the
   candidates in order, keeping only what beats the noise. Record every result in its table.
3. **Owner decides** (prepare, measure, show previews, do not keep without a yes):
   - Core Animation loops for flames, water, stars, clouds, car (they would visibly repeat);
   - a solid card fill instead of `.ultraThinMaterial` while the scene is on.
4. With the energy headroom known, the owner wants **more detail** in the art. Static detail goes in the
   cached layers (free per frame); keep moving detail small.
5. Report to the owner in Portuguese: before/after table, what was kept or dropped and why, previews (take
   screenshots of the panel; `screencapture` works).

## Open items

- Possible new dates: the town's patron saint feast and Holy Week. Ask the owner for the dates before adding.
- Closed-panel energy run with the scene off, to confirm the 0.30% is not the scene.

## Commits

Small commits, English, imperative subject. End each message with the attribution lines your session's
instructions give you.
