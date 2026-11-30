#!/usr/bin/env bash
set -euo pipefail

# Measures how much CPU and energy the running OpenUsage uses in three phases, to check the Baturité scene
# against its budget (docs/plans/baturite-scene/bloco-5-energy-check.md):
#   1. panel closed            — the scene must add nothing;
#   2. panel open, scene off   — the baseline;
#   3. panel open, scene on    — at most +3 CPU points over phase 2, on average.
# It samples with macOS `top` once a second (no sudo) and prints a Markdown table to paste into the plan.
#
# Usage: script/measure_energy.sh
# Env:   PHASE_SECONDS   seconds per phase (default 60)
#        SETTLE_SECONDS  seconds to open or close the panel before sampling starts (default 8)

PHASE_SECONDS="${PHASE_SECONDS:-60}"
SETTLE_SECONDS="${SETTLE_SECONDS:-8}"
OPEN_BUDGET="3.0"
CLOSED_BUDGET="0.2"

pid="$(pgrep -x OpenUsage | head -n 1 || true)"
if [[ -z "$pid" ]]; then
    echo "OpenUsage is not running. Start it first (script/build_and_run.sh), then run this again." >&2
    exit 1
fi

# One sample per second; top's first reading for a process covers its whole life, so it is dropped.
sample() {
    top -l "$((PHASE_SECONDS + 1))" -s 1 -pid "$pid" -stats pid,cpu,power \
        | awk -v pid="$pid" '$1 == pid { print $2, $3 }' \
        | tail -n +2
}

# Average and peak of CPU % and POWER: "avg_cpu peak_cpu avg_power peak_power".
summarize() {
    awk '{ cpu += $1; power += $2; if ($1 > peakCPU) peakCPU = $1; if ($2 > peakPower) peakPower = $2; n++ }
         END { if (n == 0) { print "0 0 0 0"; exit } printf "%.2f %.2f %.2f %.2f\n", cpu / n, peakCPU, power / n, peakPower }'
}

phase() {
    local title="$1" instructions="$2"
    echo >&2
    echo "== $title ==" >&2
    echo "$instructions" >&2
    read -r -p "Press Enter, then you have ${SETTLE_SECONDS} s before ${PHASE_SECONDS} s of sampling… " _ </dev/tty
    sleep "$SETTLE_SECONDS"
    echo "Sampling…" >&2
    sample | summarize
}

echo "Measuring OpenUsage (pid $pid). Don't touch the panel while a phase samples." >&2
read -r closed_cpu closed_peak closed_power closed_power_peak < <(phase "Phase 1 of 3: panel closed" \
    "Close the OpenUsage panel and leave it closed.")
read -r off_cpu off_peak off_power off_power_peak < <(phase "Phase 2 of 3: panel open, scene off" \
    "Settings › Display › Scene: turn Baturité Scene off. Then open the panel with the global shortcut on the usage screen and leave it open.")
read -r on_cpu on_peak on_power on_power_peak < <(phase "Phase 3 of 3: panel open, scene on" \
    "Turn Baturité Scene on. Then open the panel with the global shortcut on the usage screen and leave it open.")

open_delta="$(awk -v a="$on_cpu" -v b="$off_cpu" 'BEGIN { printf "%.2f", a - b }')"
verdict() { awk -v value="$1" -v budget="$2" 'BEGIN { print (value <= budget) ? "within budget" : "OVER BUDGET" }'; }

cat <<EOF

| Phase | Avg CPU % | Peak CPU % | Avg POWER | Peak POWER |
|---|---|---|---|---|
| 1. Panel closed | $closed_cpu | $closed_peak | $closed_power | $closed_power_peak |
| 2. Panel open, scene off | $off_cpu | $off_peak | $off_power | $off_power_peak |
| 3. Panel open, scene on | $on_cpu | $on_peak | $on_power | $on_power_peak |

- Closed: $closed_cpu% average CPU (budget ≤ $CLOSED_BUDGET%): $(verdict "$closed_cpu" "$CLOSED_BUDGET").
- Open: the scene adds $open_delta CPU points on average (budget ≤ +$OPEN_BUDGET): $(verdict "$open_delta" "$OPEN_BUDGET").
- Measured $(date "+%Y-%m-%d %H:%M"), $PHASE_SECONDS s per phase, on $(sw_vers -productVersion 2>/dev/null || uname -sr).
EOF
