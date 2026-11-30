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

(filled during execution)

## Result

(filled at the end: /prove table, commits, "Where to look")
