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

(filled during execution)

## Result

(filled with the owner's table and decision)
