# Block 1: Scene rules

Pure, UI-free rules that turn "now" and the Priority board into a `SceneState`: phase of day and light, season, special date, fire level. Everything later draws from this, so it is built and tested first. Repo: this fork. Depends on nothing.

## What changes

- New `Sources/OpenUsage/Models/Scene/SceneClock.swift`: none → `ScenePhase` (madrugada, amanhecer, dia, pôr do sol, noite) from a `Date` + `Calendar`, with its Portuguese label; `SceneLight` (color multiplier, sky top and horizon colors) interpolated between the prototype's hour keys; sun and moon arc position (0…1, nil below the horizon).
- New `Sources/OpenUsage/Models/Scene/SceneCalendar.swift`: none → `SceneSeason` (rainy Jan–Jun, dry Jul–Dec) resolved against a `SceneSeasonSetting` (`automatic`, `rainy`, `dry`, the enum that block 4 persists); `SceneFestivity` (`none`, `fridayNight`, `saoJoao`, `christmas`) with the windows of decision 8 and the precedence Christmas > São João > Friday night.
- New `Sources/OpenUsage/Models/Scene/SceneFire.swift`: none → `SceneFire` (`calm`, `flame(intensity)`, `blaze(intensity)`, `out`) from the board's first `PriorityItem`: used ≥ 80% flame, ≥ 95% blaze, used up → out; intensity continuous inside each band (prototype curve: 0.30→0.62 for 80–94%, 0.86→1.0 for 95–99%).
- New `Sources/OpenUsage/Models/Scene/SceneState.swift`: none → `SceneState.make(now:calendar:board:season:)` combining the three.

Matches: value types like `Models/DashboardRowModel.swift` and `Models/PriorityBoard.swift` (static `make`, `now` injected, no singletons).

## Risk areas

None. No auth, money, persisted data, external API, conversions or secrets: pure value types.

## Files above ~500 lines

None. Each file stays under ~150 lines.

## Stops

None.

## Seams

Tests follow `MeterSeverityTests` and `PriorityBoardTests`: fixed `now`, a `Calendar` with an explicit time zone, table-driven cases with a message per assert, boards built by hand with `WidgetData` / `DashboardAccount` / `PriorityBoard.make(accounts:now:)`.

| Seam | Behavior | Input | Expected | Test type | Test |
|---|---|---|---|---|---|
| `ScenePhase(date:calendar:)` | Hour boundaries map to the right phase | 04:59, 05:00, 07:59, 08:00, 16:59, 17:00, 19:29, 19:30 local | madrugada, amanhecer, amanhecer, dia, dia, pôr do sol, pôr do sol, noite | Unit | `SceneClockTests.testEachHourFallsInItsPhaseOfTheDay` |
| `SceneLight.at(hour:)` | Interpolates between keys and wraps at midnight | 0.0 vs 23.99; a key hour; the midpoint of two keys | equal at the wrap; key values at a key; the average at the midpoint | Unit | `SceneClockTests.testTheLightBlendsBetweenKeysAndWrapsAtMidnight` |
| Sun and moon arc | Sun 06:00–18:00, moon the rest | 05:59, 12:00, 18:01 | moon only / sun at 0.5 / moon only | Unit | `SceneClockTests.testTheSunCrossesTheSkyByDayAndTheMoonByNight` |
| `SceneSeason.resolve(date:setting:)` | Month rule and override | 30 Jun, 1 Jul, 31 Dec, 1 Jan with `.automatic`; any date with `.rainy` / `.dry` | rainy, dry, dry, rainy; the override wins | Unit | `SceneCalendarTests.testTheSeasonFollowsTheMonthUnlessItIsFixed` |
| `SceneFestivity.at(date:calendar:)` | Windows | 19 Jun 23:59, 20 Jun 00:00, 30 Jun 23:59, 1 Jul 00:00; 19 Dec 23:59, 20 Dec, 6 Jan 23:59, 7 Jan; Fri 17:59, Fri 18:00, Sat 01:59, Sat 02:00 | none, saoJoao, saoJoao, none; none, christmas, christmas, none; none, fridayNight, fridayNight, none | Unit | `SceneCalendarTests.testEachDateShowsOnlyInsideItsWindow` |
| Precedence | Overlaps pick one | Friday 26 Dec 20:00; a Friday 21 Jun 20:00 | christmas; saoJoao | Unit | `SceneCalendarTests.testChristmasThenSaoJoaoWinOverFridayNight` |
| `SceneFire.make(board:)` | Thresholds and intensity | empty board; top at 79%, 80%, 94%, 95%, 99% used | calm; calm, flame(0.30), flame(0.62), blaze(0.86), blaze(≈1.0) | Unit | `SceneFireTests.testTheTopLimitSetsTheFireBand` |
| Used up | Out only when the top item is used up | top used up; a 96% item ranked above a used-up one | out; blaze | Unit | `SceneFireTests.testTheFireGoesOutOnlyWhenTheTopLimitIsUsedUp` |
| `SceneState.make` | Uses the injected calendar, not the process time zone | one `Date`, calendars in America/Fortaleza and UTC | phases differ as the two zones differ | Unit | `SceneStateTests.testTheSceneReadsTheInjectedCalendar` |

## Assumed without asking

- The board-reading code (`SceneFire.make(board:)`, `SceneState.make(…board:…)`) lives in its own file, `Scene+PriorityBoard.swift`, so the four rule files depend only on Foundation. `SceneState`'s core `make` takes a `SceneFire` instead of a board. Reason: the rules can be built and tested on Linux, where `PriorityBoard`'s dependencies (CryptoKit, AppKit) don't exist.
- `SceneFireTests` tests the bands on `SceneFire.Reading`; the board seams moved to `SceneFireBoardTests` (same test names as planned). `SceneTestCalendar.swift` is a small test helper for dates in a fixed time zone.
- `SceneRGB` (0…1 per channel, `init(hex:)`) carries the prototype's colors; `SceneSkyBody` names the sun/moon arc.
- Used percent is rounded to a whole percent, like `WidgetData.severity`. A limit at 100% that is not yet "spent" stays a blaze at full intensity.
- `isAlerting` (true for flame, blaze and out) is added now for block 6.
- Swift 6.2 for Linux was installed in the session scratchpad (environment allows `download.swift.org`) to run the pure tests here.

## Result

Linux (Swift 6.2): the pure suites `SceneClockTests`, `SceneCalendarTests`, `SceneFireTests` and `SceneStateTests` run 12 tests, all green. `SceneFireBoardTests` needs macOS (`script/test_quiet.sh --filter SceneFireBoardTests`); it was written against the same helpers as `PriorityBoardTests` but **not run in this session**.

One real fix came out of the first run: at an exact key hour the light came back off by a rounding error; `SceneLight.at` now returns the key itself.

/prove — one production rule broken at a time, then restored:

| Rule broken | Tests that turned red |
|---|---|
| Pôr do sol ends at 19:00 | `SceneClockTests.testEachHourFallsInItsPhaseOfTheDay` |
| No exact light at a key hour | `SceneClockTests.testTheLightBlendsBetweenKeysAndWrapsAtMidnight` |
| Sun gone at 18:00 | `SceneClockTests.testTheSunCrossesTheSkyByDayAndTheMoonByNight` |
| Rains end in May | `SceneCalendarTests.testTheSeasonFollowsTheMonthUnlessItIsFixed`, `SceneStateTests.testTheSceneReadsTheInjectedCalendar` |
| São João starts on the 21st | `SceneCalendarTests.testEachDateShowsOnlyInsideItsWindow` |
| Friday night until 03:00 | `SceneCalendarTests.testEachDateShowsOnlyInsideItsWindow` |
| Friday night beats Christmas | `SceneCalendarTests.testChristmasThenSaoJoaoWinOverFridayNight` |
| Flame from 81% | `SceneFireTests.testTheFireBandsFollowTheUsedPercent` |
| Blaze from 96% | `SceneFireTests.testTheFireBandsFollowTheUsedPercent` |
| Used up does not put the fire out | `SceneFireTests.testNoTopLimitMeansNoFireAndAUsedUpLimitPutsItOut` |
| Flame alert gone when out | `SceneFireTests.testTheMenuBarFlameShowsFromEightyPercentAndWhileTheFireIsOut` |
| State ignores the fixed season | `SceneStateTests.testTheStateCarriesTheFireAndTheSeasonSetting` |

Where to look: `Sources/OpenUsage/Models/Scene/` (5 files, all under 120 lines) and `Tests/OpenUsageTests/Scene*.swift`.
