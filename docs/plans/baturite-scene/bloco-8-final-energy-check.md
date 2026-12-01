# Block 8: Final energy check

Runs `script/measure_energy.sh` again on the installed fork with everything on (scene, festivity, a blaze from a high-usage account, and the menu bar flame) to confirm the budget still holds. Repo: this fork. Depends on blocks 5 and 7.

## What changes

- No code. This block file's **Result**: the owner's table for a normal day and for a blaze at night (the heaviest frame).

## Risk areas

None.

## Files above ~500 lines

None.

## Stops

- **Critical: stop for the owner** if any phase is over budget (decision 14); no cut is taken without them.

## Done criterion

Done when both tables are in **Result**, closed-popover cost is within 0.2 CPU points of the block 5 closed baseline, open-popover cost is at most +3.0 CPU points over the scene-off phase, and the owner has seen the numbers.

## Assumed without asking

(filled during execution)

## Result

(filled with the owner's tables)
