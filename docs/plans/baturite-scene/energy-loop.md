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

| Candidate | App avg CPU | WindowServer avg CPU | Kept? | Note |
|---|---|---|---|---|
| Baseline (bc9379b layer and timer) | 2.33 (scene on) | 78.80 | — | from block 5 |
