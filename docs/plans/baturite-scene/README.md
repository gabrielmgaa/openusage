# Baturité scene: plan

Requested 2026-11-30: an animated pixel-art scene of Baturité (Ceará) behind the usage popover, changing with the time of day, the season, special dates and high usage (a wildfire), built in blocks and installed on the owner's Mac as a fork build.

## Brief

- **Goal**: the usage screen of the popover shows a living pixel-art Baturité (the serra, the Mosteiro, the Matriz, the town) in a tall header with a big clock, with the account cards as glass over it; everything that changes happens inside the scene.
- **Size**: MVP. One style (Poster). No themes for other screens, no per-account behavior, no new dependencies, no release pipeline for the fork.
- **Don't do**: anything driven by the AI/account in use (it changes nothing in the popover); the Woodblock style; scenes on Accounts or Settings; changing release.sh, the appcast URL or the Sparkle key (AGENTS.md guardrail).
- **Critical here**: the energy budget (block 5 stops the chain and waits for the owner); replacing the installed official app on the owner's Mac (block 7 touches /Applications and the Keychain-backed accounts).
- **Done when**: on the owner's Mac, the installed OpenUsage shows the Baturité scene on the usage screen, reacts to hour, season, dates and the Priority board's top limit, the menu bar shows a flame from 80%, and the final energy measurement is within budget.

## Branch

`feat/baturite-scene` (renamed from the session's `claude/youthful-lamport-4cdo4n` at the owner's request, 2026-11-30), one commit per block; at the end, one PR into the fork's `main` following the AGENTS.md PR structure (TL;DR, What was happening, What this changes, Heads-up, Tests, Screenshots — required, this is visual).

## Project conventions every block follows

Every block matches the closest existing code and tests instead of inventing a style:

- **Settings**: a Bool or enum setting follows `HideFromScreenShareSetting` (small `@MainActor @Observable` class, `static let key`, `defaults` injected, `didSet` writes) or `TimeFormatSetting` (enum with `key`, `current`, `label`); UI rows go in `SettingsScreen.swift` through its `picker(_:selection:options:)` helper; copy in Title Case.
- **Resources**: bundled like `Resources/ProviderIcons` (`.copy` in `Package.swift`, loaded through `Bundle.openUsageResources`).
- **Errors**: logged through `AppLog`, never silent (AGENTS.md "Fail loudly").
- **Motion**: Reduce Motion read from the existing `reduceAnimations` environment (`Support/Animations.swift`).
- **Tests** (XCTest, `@testable import OpenUsage`, run with `script/test_quiet.sh --filter <Suite>`):
  - one suite per behavior, named `<Feature>Tests`, `final class`, `@MainActor` when it touches UI or stores, a doc comment above the class stating the behavior;
  - test names are sentences (`testTheBandsUseRoundedPercentagesLeft`), a fixed `now` (`Date(timeIntervalSince1970:)`), table-driven cases with a message on each assert;
  - pure models like `MeterSeverityTests` / `PriorityBoardTests` (build `WidgetData`, `DashboardAccount`, `PriorityBoard.make(accounts:now:)` by hand);
  - images like `MenuBarUpdateIconTests` / `ShareCardRendererTests` (`XCTUnwrap` the image, read pixels, compare regions);
  - settings like `HideFromScreenShareSettingTests` / `BurningFastTests` (`isolatedDefaults()`, read the saved key, "relaunch" with the same defaults);
  - views like `DisplaySettingsTests` / `PopoverTopBarTests` (`QuietWindowTestCase`, `AppContainer.forTesting(accounts:defaults:)`, `show(_:size:)`, `waitUntil`, accessibility tree).
- **Docs**: each block updates the `docs/` page and `README.md` lines for the behavior it changes (AGENTS.md "Documentation").
- **Commits and PR**: English; the PR follows the AGENTS.md structure with screenshots.

## State

- Done: plan; blocks 1, 2, 4, 3, 6 and the scripts of 5 and 7. 28 tests green on Linux; the SwiftUI/AppKit code is **not compiled in this session**.
- To do (owner's Mac): build and run the full suite, the block 5 measurement, the install (block 7), the final measurement (block 8); then `/plan-close` and the end-of-plan report.
- Next: on the Mac, `swift build && script/test_quiet.sh`, then `./script/build_and_run.sh run` and `./script/measure_energy.sh`.
- Reviewed up to: nothing reviewed.

## Port to 0.7.16 (2026-12-01)

The fork first sat on `main` (0.8.0-beta), which removed the Cost / Total Spend card and the 0.7 menu bar pins. The owner uses 0.7.16 and wants both, so the scene moved to `feat/baturite-scene-0.7`, cut from the `v0.7.16` tag; `feat/baturite-scene` stays as it was.

- The fire follows the most-used bounded metric pinned to the menu bar (0.7.16 has no Priority board).
- Settings are `@AppStorage` keys (`SceneSetting`), as 0.7.16's display settings are; the section is Settings › Scene, after Appearance.
- The scene is the dashboard page's background through a third `PopoverSurfaceTreatment`, `.scene` (dark glass cards); the time and caption open the dashboard's scroll (`SceneHeader`), in the system font.
- The menu bar flame is drawn after the strip in both styles (`MenuBarStripRenderer.withFlame`).
- Menu bar logos: each provider's own mark on a one-point grid (16×16 in the 16 pt box) while the scene is on (`PixelMark`); hand-drawn pixel logos were rejected as unlike the originals, and 9 or 12 px grids turned thin-stroke logos (Claude, Codex, Grok, Ollama) into blobs.
- The footer's refresh line gains a ↻ mark and press feedback, at the owner's request (it was already clickable and ⌘R).

## Blocks

| Block | File | What | Status |
|---|---|---|---|
| 1 | [bloco-1-scene-rules.md](bloco-1-scene-rules.md) | Pure scene rules: phase and light by hour, season, special dates, fire level from the Priority board | done (board tests: run on macOS) |
| 2 | [bloco-2-scene-drawing.md](bloco-2-scene-drawing.md) | Pixel-art renderer of Baturité (Poster), static layer cache + animated layer, pause policy | done (view: compile on macOS) |
| 3 | [bloco-3-header-layout.md](bloco-3-header-layout.md) | Scene behind the usage screen, tall header with pixel clock, glass cards, panel height | done (build and UI tests: run on macOS) |
| 4 | [bloco-4-settings.md](bloco-4-settings.md) | Display › Scene: on/off toggle and season override | done (UI tests: run on macOS) |
| 5 | [bloco-5-energy-check.md](bloco-5-energy-check.md) | Energy measurement script and mid-plan measurement — **stops for the owner** | script done; measurement pending (owner) |
| 6 | [bloco-6-menu-bar-flame.md](bloco-6-menu-bar-flame.md) | Flame on the menu bar icon from 80% | done (AppKit tests: run on macOS) |
| 7 | [bloco-7-fork-install.md](bloco-7-fork-install.md) | Script that builds with the official bundle id and replaces /Applications/OpenUsage.app; README | script done; install pending (owner) |
| 8 | [bloco-8-final-energy-check.md](bloco-8-final-energy-check.md) | Final energy measurement with everything on | todo |
| — | — | `/plan-close` | todo |
| — | — | End-of-plan report for the owner's manager (`relatorio` skill), after `/plan-close` | todo |

Order: 1 → 2 → 4 → 3 → 5 (stop) → 6 → 7 → 8 → `/plan-close` → report. (4 moved before 3 on 2026-11-30: the header reads the setting.)

## Decisions

1. (2026-11-30) Only the **Poster** style of the Baturité scene, in pixel art. Woodblock is out.
2. (2026-11-30) Layout **as in the prototype**: tall header with the scene, the clock and the phase of day; account cards as glass over the scene.
3. (2026-11-30) The scene appears **only on the usage screen**; Accounts and Settings stay as today.
4. (2026-11-30) Theme **on by default**, with a switch in Settings.
5. (2026-11-30) **Season by month** (Jan–Jun rainy, Jul–Dec dry), with an override in Settings.
6. (2026-11-30) **The AI/account in use changes nothing** in the popover — "não deve mudar NADA sobre o popover, nem cores". Bars keep today's colors.
7. (2026-11-30) **Fire** from the Priority board's **top limit**: flame at 80% used, blaze at 95%, out at 100% (burnt slope and smoke). Empty board, no fire.
8. (2026-11-30) **Dates**: São João 20–30 June; Christmas 20 Dec–6 Jan; Friday night from Friday 18:00 to Saturday 02:00.
9. (2026-11-30) **Flame on the menu bar icon** from 80%.
10. (2026-11-30, reversed 2026-12-01) ~~Pixelify Sans for the header~~. The owner does not want the font changed: the clock and the caption use the system font, light and tightly tracked at display size; the font file is gone.
11. (2026-11-30) Header text in **Portuguese** ("Pôr do sol · Baturité"); everything in the repository — plan, code, commits, docs, PR — in **English**, PRs following the AGENTS.md structure.
12. (2026-11-30) Install by **building on the owner's Mac**, and the fork **replaces the official app** (same name and bundle id).
13. (2026-11-30) One branch, `feat/baturite-scene`, **one commit per block**, one PR at the end.
14. (2026-11-30) Energy budget: **closed popover, zero extra**; **open, at most +3 CPU points** (average) over the same build with the scene off. Over budget: **stop and ask**.
15. (2026-11-30) **Low Power Mode freezes the scene** (still drawn, not animated).
16. (2026-12-01) The scene was redone crisper after the first look on the Mac (see block 2, Rework), following the emil-design-eng and apple-design skills: system type with size-specific tracking, a shadow on the type only, a soft scroll edge under the header on macOS 26 instead of a hard cut, no new animation on the panel (it opens many times a day).

## Assumed without asking

- The scene uses the Mac's local time and calendar, not Baturité's time zone: the clock in the header must match the menu bar clock.
- "Top limit" is the first `PriorityItem` of `PriorityBoard.make` (the same ranking as the menu bar); its used percent is `1 − remainingFraction`. A used-up top item is "out" (burnt slope).
- Overlapping dates: Christmas > São João > Friday night.
- The usage screen is forced into the dark color scheme while the scene is on, so card text stays white on dark glass as in the prototype; Light/Dark appearance still applies to Accounts and Settings.
- Animation runs at about 12 fps, and only while the popover is shown, Reduce Motion is off and Low Power Mode is off.
- The scene is drawn on a 0.4× pixel grid with antialiasing off, so it needs no palette quantization pass.
- The menu bar flame is a monochrome pixel silhouette (the status item image stays a template, like every status item image today, so it follows light/dark/highlight); an orange flame would need a non-template image re-rendered on appearance changes.
- The approved prototype is kept in `prototype/` (`baturite.html` to open in a browser, `baturite.js` the scene code) as the reference block 2 ports from.
- Settings copy is English and Title Case ("Scene", "Baturité Scene", "Season": Automatic / Rainy / Dry), per AGENTS.md.

## Pending

| # | Pending | Origin | Needs |
|---|---|---|---|
| 1 | Build and run the whole suite on macOS: `swift build`, then `script/test_quiet.sh` (and the focus tests per AGENTS.md if headers changed: `swift test --filter 'InlineRenameFocusTests|UpdateControlsTests'`). The SwiftUI/AppKit code of blocks 2–4 and 6 was never compiled in the cloud session | Blocks 2, 3, 4, 6 | Owner |
| 2 | Energy measurement: `./script/build_and_run.sh run`, then `./script/measure_energy.sh`; paste the table into block 5 | Block 5 | Owner |
| 3 | Install on the Mac with `script/install_fork.sh`; the first launch may ask for Keychain access or need accounts re-added | Block 7 | Owner |
| 4 | Final measurement on the installed app (block 8) | Block 8 | Owner |
| 5 | Delete the old remote branch `claude/youthful-lamport-4cdo4n` (the session's proxy refuses branch deletion) | Branch rename | Owner |
| 6 | Screenshots of the usage screen (noon, sunset, night, blaze, São João) for the PR | Block 3, PR | Owner (taken on the Mac) |
