# Block 4: Settings

Adds a "Scene" section to Settings › Display with the on/off switch (on by default) and the season override. The scene views from block 3 read these settings. Repo: this fork. Depends on blocks 1–3.

## What changes

- New `Sources/OpenUsage/Stores/SceneSetting.swift`: none → `@MainActor @Observable final class SceneSetting` modeled on `HideFromScreenShareSetting`: `static let isEnabledKey = "baturiteScene"` (Bool, default true), `static let seasonKey = "baturiteSceneSeason"` (`SceneSeasonSetting`, default `.automatic`), `defaults` injected, `didSet` writes. Uses `bool(forKey:default:)` and `enumValue(forKey:default:)` from `Stores/UserDefaults+Settings.swift`.
- `Sources/OpenUsage/Models/Scene/SceneCalendar.swift`: `SceneSeasonSetting` gains `label` ("Automatic", "Rainy", "Dry"), like `TimeFormatSetting.label`.
- `Sources/OpenUsage/App/AppContainer.swift` (183 lines): owns one `SceneSetting`, injected in the environment like the other settings.
- `Sources/OpenUsage/Views/SettingsScreen.swift` (302 lines): Display tab gains a "Scene" section after "Appearance": `Toggle("Baturité Scene", …)` and `picker("Season", …)`, the picker disabled while the toggle is off.
- `Tests/OpenUsageTests/DisplaySettingsTests.swift`: the expected Display headings list gains "Scene" and its picker in their place.
- `docs/settings.md`: new "Scene" entry (what each control does, defaults). `docs/dashboard.md`: the Baturité section points to the switch.

## Risk areas

- Persisted data: two new UserDefaults keys (`baturiteScene`, `baturiteSceneSeason`) in `Stores/SceneSetting.swift`. New keys only; nothing existing is read or migrated.

## Files above ~500 lines

None. `SettingsScreen.swift` grows from 302 to about 320 lines.

## Stops

None.

## Seams

Settings tests follow `HideFromScreenShareSettingTests` and `BurningFastTests` (`isolatedDefaults()`, read the saved key, relaunch with the same defaults); the UI check extends `DisplaySettingsTests`.

| Seam | Behavior | Input | Expected | Test type | Test |
|---|---|---|---|---|---|
| Defaults | On, automatic season | fresh `isolatedDefaults()` | `isEnabled == true`, `season == .automatic` | Unit | `SceneSettingTests.testTheSceneIsOnWithTheSeasonFollowingTheMonthByDefault` |
| Persistence | Values survive a relaunch | set off and `.dry`, build a second `SceneSetting` on the same defaults | off and `.dry`; keys hold `false` and `"dry"` | Unit | `SceneSettingTests.testTheSwitchAndTheSeasonSurviveARelaunch` |
| Unknown saved value | A bad saved season falls back | `"monsoon"` saved under the season key | `.automatic` | Unit | `SceneSettingTests.testAnUnknownSavedSeasonFallsBackToAutomatic` |
| Display tab | Section in place, Title Case | hosted `SettingsScreen` on `.display` | headings: Priority Icons, Priority Limits, Appearance, Scene, … with "Automatic" as the Season value | View | `DisplaySettingsTests.testPriorityIconsLeadsTheDisplayTab` (updated) |
| Picker follows the switch | Season disabled while the scene is off | toggle off | Season picker reports not enabled in the accessibility tree | View | `DisplaySettingsTests.testTheSeasonPickerIsDisabledWhileTheSceneIsOff` |
| The popover reacts | Turning the scene off restores today's usage screen without rebuilding the container | hosted `DashboardView`, flip `isEnabled` | clock text disappears; same `AppContainer` instance | View | `SceneLayoutTests.testTurningTheSceneOffRestoresThePlainUsageScreen` |

## Assumed without asking

(filled during execution)

## Result

(filled at the end)
