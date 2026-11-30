# Block 3: Header and layout

Puts the scene behind the usage screen and replaces its top bar with a tall header (Priority / All Usage segments, big pixel clock, phase line in Portuguese), with the account cards as dark glass over the scene, as in the prototype. Repo: this fork. Depends on blocks 1 and 2.

## What changes

- `Sources/OpenUsage/Views/DashboardView.swift` (297 lines): usage screen background `Theme.panelBody` → `BaturiteSceneView` filling the panel when the scene is on; Accounts and Settings unchanged. The usage screen gets `.environment(\.colorScheme, .dark)` while the scene is on.
- `Sources/OpenUsage/Views/PopoverTopBar.swift` (169 lines): dashboard case `CapsuleSegments` only → new `SceneHeader` when the scene is on (segments on top, clock and phase line at the bottom, ~220 pt tall); unchanged when off.
- New `Sources/OpenUsage/Views/Scene/SceneHeader.swift`: none → the header view; clock refreshes each minute with `TimelineView(.everyMinute)`; text from `ScenePhase` label + festivity ("Pôr do sol · Baturité", "São João · Baturité").
- `Sources/OpenUsage/Views/PopoverScrollView.swift` (124 lines): top bar background `Theme.panelBody` → clear over the scene, with content clipped below the header so cards never scroll under the clock.
- `Sources/OpenUsage/Support/Theme.swift` (90 lines): `CardSurfaceModifier` → reads a new `sceneBackdrop` environment flag and uses a dark glass fill (material + dark tint, hairline) over the scene; unchanged otherwise.
- `Package.swift`: resources `.copy("Resources/ProviderIcons")` → also `.copy("Resources/Fonts")`.
- New `Sources/OpenUsage/Resources/Fonts/PixelifySans-Medium.ttf` and `OFL.txt` (pending 1 in the README).
- New `Sources/OpenUsage/Support/SceneFonts.swift`: none → registers the font once from `Bundle.openUsageResources` with `CTFontManagerRegisterFontsForURL`, logs a failure through `AppLog` and falls back to the system monospaced font.
- Panel height: the measured dashboard height includes the header height (check `DashboardView` `onScrollGeometryChange` and `PanelHeightController` keys).
- `docs/dashboard.md`: new "Baturité scene" section (what it shows and what changes it). `README.md` Features list: one bullet.

## Risk areas

None of the listed kinds. Visual regressions are the risk: legibility of card text over the scene, and the panel height jumping when the scene toggles.

## Files above ~500 lines

None. `DashboardView.swift` grows by ~15 lines; the header lives in its own file.

## Stops

None.

## Seams

View tests follow `PopoverTopBarTests` and `DisplaySettingsTests` (`QuietWindowTestCase`, `isolatedDefaults()`, `AppContainer.forTesting(accounts:defaults:)`, `show(_:size:)` at `PanelMetrics.width`, `waitUntil`, accessibility tree); height checks follow `PanelContentHeightTests` and `MeasuredPanelHeightsTests`.

| Seam | Behavior | Input | Expected | Test type | Test |
|---|---|---|---|---|---|
| Header text | Phase and date line in Portuguese | `SceneState` at 17:40 on a normal Thursday; 21:00 on 24 Jun | "Pôr do sol · Baturité"; "Noite · São João · Baturité" | Unit | `SceneHeaderTests.testTheHeaderNamesThePhaseAndTheDateInPortuguese` |
| Usage screen hosts the scene | On → header with clock; off → today's top bar | container with the scene setting on and off, hosted `DashboardView` | clock text in the accessibility tree only when on; Priority and All Usage segments in both | View | `SceneLayoutTests.testTheUsageScreenShowsTheSceneHeaderOnlyWhileTheSceneIsOn` |
| Other screens untouched | Accounts and Settings keep the plain background | `popover.screen = .accounts`, `.settings` with the scene on | no scene in their hierarchy | View | `SceneLayoutTests.testAccountsAndSettingsNeverShowTheScene` |
| Panel height | Header counted once | same content, scene on vs off | height difference = header height − old top bar height (± 1 pt) | View | `SceneLayoutTests.testThePanelGrowsByTheHeaderAndNothingMore` |
| Cards over the scene | Cards turn to dark glass only over the scene | `CardSurfaceModifier` with `sceneBackdrop` true and false, rendered | the two renders differ; false matches today's render | Image | `SceneLayoutTests.testCardsTurnToDarkGlassOnlyOverTheScene` |
| Font | Bundled font registers | `SceneFonts.register()` | true, and `NSFont(name: "PixelifySans-Medium", size: 12)` is non-nil | Unit | `SceneFontsTests.testThePixelFontShipsInTheResourceBundle` |
| No regression | Existing top bar behavior with the scene off | existing suite | passes unchanged | View (existing) | `PopoverTopBarTests` |

Screenshots of the usage screen (noon, sunset, night, blaze) go in the PR.

## Assumed without asking

(filled during execution)

## Result

(filled at the end)
