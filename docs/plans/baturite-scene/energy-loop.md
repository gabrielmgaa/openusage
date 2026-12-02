# Energy loop: automated optimization on the owner's Mac

Hand-off for a Claude Code session running **on the owner's Mac**, in this repo, on branch
`feat/baturite-scene-0.7`. Goal: lower the scene's energy cost so more detail can be added, testing each
change automatically and showing the owner only the best results at the end.

Read first: `research-performance.md` (ranked recommendations with sources) and `bloco-5-energy-check.md`
(current numbers: the scene adds 1.92 CPU points with the panel open; budget +3).

## Step 0: make measurement hands-free

`script/measure_energy.sh` asks for Enter between phases and the owner opens the panel by hand. Add a
non-interactive mode so the loop can run alone:

- A debug-only way to open the panel and switch the scene on or off without clicks (for example a launch
  environment variable read in debug builds only). Release builds must not change.
- `script/measure_energy.sh --auto` runs the phases unattended: panel open with the scene off, panel open with
  the scene still, panel open with the scene moving. It prints the same table plus one machine-readable line
  per phase (app and WindowServer average CPU).
- Run it three times on the current branch to learn the noise. A change only counts as a win when it beats
  that noise.

## The loop

For each candidate, in order:

1. Implement it in its own commit.
2. `swift build` and `swift test`. A failure stops this candidate.
3. Quit the running OpenUsage, rebuild and relaunch it (no hot reload: see AGENTS.md).
4. `script/measure_energy.sh --auto`, twice.
5. Keep the commit when app CPU drops beyond the noise and WindowServer does not rise. Otherwise
   `git revert` it and record why.
6. Append the numbers to the results table below and go on.

Candidates that do not change the look (run these alone):

1. Stop allocating every frame (`let probe = canvas` in `BaturiteAnimatedLayer.behind`, buffer copies in
   `cgImage`/`makeImage`). Profile first with `xcrun xctrace record --template 'Time Profiler'`.
2. `NSView.displayLink(target:selector:)` at 12 fps instead of the `Timer`.
3. Separate layers: background and foreground set only when the static cache changes; only the two moving
   layers updated per frame.
4. Thermal state (`.serious` slower, `.critical` still) and window occlusion (stop when covered).

Candidates that change the look (prepare, measure and preview, but **do not keep without the owner's OK**):

5. Core Animation loops (`CAKeyframeAnimation`, `.discrete`, `preferredFrameRateRange` capped near 12) for
   flames, waterfall, stars, clouds and car. They visibly repeat.
6. Solid card fill instead of `.ultraThinMaterial` while the scene is on.

## Rules

- The Mac stays on power and awake; the owner is asked not to use it during a run.
- No version bump, no PR, no change to `release.sh`, `release.yml`, the appcast URL or the Sparkle key.
- Push to `feat/baturite-scene-0.7` only.
- Commit messages end with the session's attribution lines.

## Deliverable

When the candidates are done: a short report to the owner in Portuguese with the before and after table, what
was kept and what was dropped and why, and previews for candidates 5 and 6 so the owner can decide.

## Results

Run on the owner's Mac (macOS 27.2.1, on power), 2026-12-01, with `script/measure_energy.sh --auto` on the energy
probe build (release configuration, scene pinned to a rainy-season night with the fire at full blaze, panel open,
60 s per phase). Two runs per candidate, three for the baseline.

**How a win is decided.** CPU % is time on a core, so the same scene read 2% to 7% between runs of one build (the
scheduler moves the work between efficiency and performance cores and changes the clock). The loop therefore decides
on cycles, from `top -stats cycles`, using the median second of the "scene moving" phase (a refresh of the providers
is a one-second burst and skews the mean). Baseline spread (max − min): 3.05 Mcycles/s for the app, 10.35 for
WindowServer. A candidate wins when both its runs fall below the baseline's lowest app value (75.84) and WindowServer
does not rise (mean ≤ 588).

| Candidate | App median Mcycles/s (moving) | WindowServer median Mcycles/s (moving) | App CPU % | Kept? | Note |
|---|---|---|---|---|---|
| Baseline (cc784be) | 75.84 / 78.89 / 78.05 | 573.88 / 584.23 / 575.45 | 6.13 / 7.13 / 6.04 | — | three runs, the noise floor |
| 1. Stop allocating and copying per frame (bbca873) | 71.09 / 71.08 | 587.32 / 586.64 | 5.70 / 5.53 | yes | sky clip from a per-column ridge table, one-pass conversion, reused buffers; pixel-identical |
| 1b. Fill shapes in one pass (c92e93a) | 62.73 / 61.94 | 585.71 / 570.80 | 5.07 / 5.13 | yes | not in the list: the profile showed `blend` and `ellipse` as the biggest cost; pixel-identical (tests against the old algorithm) |
| 2. Display link at 12 fps (8eb7f58, reverted 7913e35) | 64.66 / 62.83 | 590.63 / 568.65 | 4.54 / 5.03 | no | same cycles as 1b, inside the noise |
| 3. Separate layers (c05b1eb) | 52.97 / 52.17 | 574.69 / 579.68 | 4.41 / 4.21 | yes | still layers set only when the cache changes; WindowServer did not rise |
| 4. Thermal state and occlusion (628ca7b, reverted 396b4a9) | 52.37 / 52.07 | 579.49 / 570.26 | 4.30 / 4.03 | no | no change in the normal case, as expected; restore with `git revert 396b4a9` |
| 6. Dark card wash, no live blur (branch `energy/candidate-6-solid-card-fill`) | 52.58 / 52.46 | 516.01 / 511.64 | 4.24 / 4.23 | owner decides | WindowServer −11%; changes the look |
| 5. Wildfire as a Core Animation film (branch `energy/candidate-5-fire-loop`) | 23.13 / 24.44 / 23.70 / 26.29 | 575.38 / 442.31 / 560.87 / 573.20 | 1.8–2.9 | owner decides | app −56%; the fire repeats every 8.4 s |

**Where the branch stands.** App cycles with the scene moving: 77.6 → 52.6 (−32%); CPU points over the still scene on
the heavy frame: about +6 → +3.9. WindowServer is unchanged (≈ 577) and is about eleven times the app's cycles, so the
total (app + WindowServer) fell by about 4%; the next real saving is on the WindowServer side (candidate 6).
Budget (+3.0 CPU points over scene off): on a calm afternoon with no fire the final build adds **+1.57**, within
budget; on the heavy frame (night, fire at full blaze) it adds about +3.9, still over. With the panel closed the scene
adds nothing: 0.48% with it on, 1.66% with it off (the difference is bursts of the providers' own refresh, so the
~0.3% of block 5 is the app's background work, not the scene).

**The avenue (3e1cce8), measured 2026-12-01 on AC power (33% to 39%, charging), 60 s per phase.**

| Scene | App median Mcycles/s: off / still / moving | WindowServer median Mcycles/s: off / still / moving | Moving over off (CPU points) |
|---|---|---|---|
| Heavy (night, fire at full blaze) | 5.65 / 10.91 / 57.00 | 38.39 / 48.67 / 173.62 | +4.57 |
| Calm day | 5.28 / 5.33 / 31.57 | 34.93 / 41.66 / 161.74 | +3.03 |

The avenue changes only the still layers and the car's lane, so no new work per frame is expected. These numbers
cannot confirm it. The moving medians are 8% above the table above on the heavy frame (57.0 against 52.6) and 36%
above a calm-day run made earlier that evening on the previous build (31.6 against 23.2), but WindowServer fell from
about 575 to about 170 between those sessions, so the machine was in another state, and the same avenue code read 27.4
and 31.6 within an hour. Only an A/B of the previous build against this one, alternated in one session, would settle
it. In the calm-day moving phase a one-second burst (peak 33.6%) inflates the mean CPU. A first run that began on
battery and ended on AC was discarded, and so was one made in Low Power Mode, which freezes the scene.

**Candidates that change the look (not on this branch, each on its own local branch, not pushed):**

- 6. `energy/candidate-6-solid-card-fill`: the card is a dark wash (`0.07, 0.07, 0.09` at 0.80, then 0.92 in a second
  commit) instead of `.ultraThinMaterial` over 34% black. At 0.80 the town's roofs and windows show through unblurred
  behind the text; at 0.92 the text reads cleanly and the scene still shows between the cards. Previews in
  `dist/energy-previews/` (not tracked: they show the owner's usage numbers).
- 5. `energy/candidate-5-fire-loop`: only the fire, the largest part of a frame's drawing (about 80% of it), is
  pre-rendered into 67 frames at 8 a second and played by `CAKeyframeAnimation` on `contentsRect` of one sprite
  sheet. Swapping `contents` per frame instead raised WindowServer by about 100 Mcycles/s (663.87 / 692.91) and is
  not worth it. The fire's cycle repeats every 8.4 s with a visible seam; the other moving parts (waterfall, stars,
  clouds, car) were not moved, they are a small share of the app's drawing. One of four sheet runs showed WindowServer
  at 442, cause unknown (it stayed at ~570 in the other three).

**Other things the loop changed.** The energy script now samples cycles, instructions and POWER, uses the median
second, and has `--auto`, `--closed` and `SCENARIO=calm-day`; the probe build holds Keychain popups so an ad-hoc dev
build does not ask for the login password after every rebuild (this Mac has no code-signing identity).
