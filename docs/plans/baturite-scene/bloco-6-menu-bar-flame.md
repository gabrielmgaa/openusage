# Block 6: Menu bar flame

From 80% used on the Priority board's top limit (the same `SceneFire` as the scene), the status item shows a small pixel flame next to the strip; it goes away below 80% and when the scene is off. Repo: this fork. Depends on blocks 1 and 4.

## What changes

- `Sources/OpenUsage/Support/MenuBarStripRenderer.swift` (140 lines): strip image → strip image with a flame mark appended on the right when `MenuBarContent.flame` is set, drawn the same way `appIconWithUpdateDot` adds its dot. The image stays a **template** (monochrome, like every status item image today, so it follows the menu bar's light/dark/highlight states); the flame is a pixel silhouette, not orange. An orange flame would need a non-template image that re-renders on every appearance change; that is left out of the MVP and noted in Heads-up.
- `Sources/OpenUsage/Models/MenuBarContent.swift`: `MenuBarContent` gains `flame: Bool`, and `accessibilityText` gains "; Close to the limit" when set.
- `Sources/OpenUsage/App/StatusItemController.swift` (316 lines): `showStrip` sets `flame` from `SceneFire.make(board:)` and `SceneSetting.isEnabled`; `withObservationTracking` in `updateImage()` also tracks the setting. `StripGate` already skips identical content.
- `docs/menu-bar.md`: one paragraph on the flame.

## Risk areas

None of the listed kinds.

## Files above ~500 lines

None.

## Stops

None.

## Seams

Tests follow `MenuBarUpdateIconTests` (`XCTUnwrap` the image, raster it, check `isTemplate`, size and the pixels of the corner the mark occupies) and `MenuBarContentTests`.

| Seam | Behavior | Input | Expected | Test type | Test |
|---|---|---|---|---|---|
| Flame drawn | The flame adds ink on the far right only | same strip with `flame` false and true | wider image; extra ink only in the new right columns; still `isTemplate` | Image | `MenuBarFlameTests.testTheFlameAddsAMarkAfterTheStripAndStaysATemplate` |
| Accessibility | The flame is announced | `flame` true | `accessibilityText` ends with "; Close to the limit" | Unit | `MenuBarFlameTests.testTheFlameIsAnnouncedToVoiceOver` |
| Threshold | Flame from 80%, not below, not when out | board top at 79%, 80%, 96%, used up | false, true, true, true | Unit | `MenuBarFlameTests.testTheFlameFollowsTheSceneFireFromEightyPercent` |
| Switch | No flame while the scene is off | top at 96%, scene off | false | Unit | `MenuBarFlameTests.testTheFlameStaysOffWhileTheSceneIsOff` |
| With the update dot | Both marks fit | `flame` and `updateAvailable` true | the dotted app icon is still last; the flame sits before it | Image | `MenuBarFlameTests.testTheUpdateIconStaysLastAfterTheFlame` |

## Assumed without asking

- The flame reads the scene's fire from every account (`WidgetDataStore.sceneFire`), so it also shows with **App Icon Only**, next to the app icon; with nothing on the strip and no flame the image stays `nil` (the plain app icon), as before.
- It never shows while Hide From Screen Share conceals usage, so the icon gives nothing away.
- The rule lives in `SceneFire.showsMenuBarFlame(sceneEnabled:concealing:)` (pure, tested on Linux); the image tests are in `MenuBarFlameTests`, modeled on `MenuBarUpdateIconTests` with their own `raster` helper (the one there is private).
- The flame is a 7×10 pixel silhouette at 1.5 pt a pixel (`PixelFlame`).

## Result

Linux: `SceneFireTests.testTheMenuBarFlameNeedsTheSceneOnAndUsageVisible` green (28 tests total). **Not compiled or run in this session**: `MenuBarStripRenderer`, `StatusItemController` and `MenuBarFlameTests` (AppKit); run `script/test_quiet.sh --filter 'MenuBar'` on the Mac.

/prove:

| Rule broken | Tests that turned red |
|---|---|
| Flame shows while screen sharing hides usage | `SceneFireTests.testTheMenuBarFlameNeedsTheSceneOnAndUsageVisible` |
| Flame shows with the scene off | `SceneFireTests.testTheMenuBarFlameNeedsTheSceneOnAndUsageVisible` |

Where to look: `Support/MenuBarStripRenderer.swift` (`PixelFlame`), `App/StatusItemController.swift` (`updateImage`), `docs/menu-bar.md`.
