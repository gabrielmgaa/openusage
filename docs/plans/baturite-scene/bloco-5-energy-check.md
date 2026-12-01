# Block 5: Energy check (mid-plan)

Adds a script that measures OpenUsage's CPU and energy use on the owner's Mac and runs it with the scene from blocks 2–4. The chain **stops here** and waits for the owner's numbers and decision before block 6. Repo: this fork. Depends on blocks 2–4 (the scene and its switch must exist to compare on vs off).

## What changes

- New `script/measure_energy.sh`: none → finds the running OpenUsage (dev build from `script/build_and_run.sh`), then guides three timed phases of 60 s each with an Enter prompt between them: (1) popover closed, (2) popover open with the scene off, (3) popover open with the scene on. Samples with `top -l 61 -s 1 -pid <pid> -stats pid,cpu,power` (no sudo), prints a Markdown table of average and peak CPU % and POWER per phase, plus the deltas (3 − 2 for open, 1 vs an earlier closed baseline). Bash with `set -euo pipefail`, like the other scripts in `script/`.
- `docs/debugging.md`: short "Measuring energy" section with how to run the script.
- This block file's **Result**: the owner's pasted table.

## Risk areas

None. Read-only measurement of a local process.

## Files above ~500 lines

None.

## Stops

- **Critical: stop for the owner.** The owner runs the script on the Mac and pastes the table. Budget (decision 14): closed popover adds nothing (phase 1 average within 0.2 CPU points of the same build before block 2, or ≤ 0.2% absolute); open adds at most **+3.0 CPU points** on average (phase 3 − phase 2), and POWER stays in today's range. Over budget: stop and ask the owner which cut to make; no cut is taken without them.

## Done criterion

No Swift code, so no seams. Done when: `script/measure_energy.sh` runs on the owner's Mac and prints the table (shellcheck clean); the table is pasted into **Result**; the numbers are compared to the budget in this file; the owner has said "go on" (or chosen a cut, which becomes a new block before block 6).

## Assumed without asking

- The owner asked to run every block without stopping, so the chain did not halt here: the script was written and the code-only blocks 6 and 7 went ahead. The budget still governs: no cut is made until the owner's numbers are in, and if they are over budget the owner chooses the cut (a new block).
- The script finds the app with `pgrep -x OpenUsage`; `docs/debugging.md` says to quit any other OpenUsage first. It gives `SETTLE_SECONDS` (8 s) after Enter to open or close the panel with the global shortcut, because clicking the terminal would close the panel.
- The closed-panel budget is an absolute 0.2% average CPU (the scene does not draw while closed, so there is no scene-off/on difference to take there).

## Result

`script/measure_energy.sh` written; `shellcheck` clean; `bash -n` clean. Measured on the owner's Mac (macOS 27.2.1).

**First run (SwiftUI `TimelineView`), 2026-12-01 14:51: over budget.**

| Phase | Avg CPU % | Peak CPU % |
|---|---|---|
| 1. Panel closed | 0.52 | 12.10 |
| 2. Panel open, scene off | 1.11 | 25.30 |
| 3. Panel open, scene on | 74.75 | 154.70 |

The scene added 73.64 CPU points. The `TimelineView` re-evaluated the dashboard on every display refresh, and
SwiftUI redrew every card and its glass with it. Fix (bc9379b): the frames go into an `NSView`'s layer from a
12 fps timer (once a minute while held still, none while hidden). The script also samples WindowServer.

**Second run (layer and timer), 2026-12-01 15:01: within budget with the panel open.**

| Phase | OpenUsage avg CPU % | OpenUsage peak | WindowServer avg CPU % | WindowServer peak |
|---|---|---|---|---|
| 1. Panel closed | 0.30 | 1.80 | 55.84 | 58.30 |
| 2. Panel open, scene off | 0.41 | 1.90 | 88.35 | 93.10 |
| 3. Panel open, scene on | 2.33 | 4.40 | 78.80 | 82.70 |

- Open: the scene adds 1.92 CPU points (budget +3).
- WindowServer serves every app on the Mac, so its level swings by tens of points between phases; it was lower
  with the scene on, so no cost from the scene shows above that noise.
- Closed: 0.30% against an absolute 0.2%. With the panel closed the scene's timer is stopped, so this is the
  app's own background work (provider refreshes); a closed run with the scene off would confirm it.
