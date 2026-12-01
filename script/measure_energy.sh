#!/usr/bin/env bash
set -euo pipefail

# Measures how much CPU and energy the running OpenUsage uses, to check the Baturité scene against its budget
# (docs/plans/baturite-scene/bloco-5-energy-check.md). It samples with macOS `top` once a second (no sudo) and
# prints a Markdown table to paste into the plan.
#
# Usage: script/measure_energy.sh            guided, three phases with an Enter between them:
#                                              1. panel closed, 2. panel open with the scene off, 3. open with it on
#        script/measure_energy.sh --auto     unattended, on the energy probe build (ENERGY_PROBE=1
#                                              script/build_and_run.sh run): panel open with the scene off, still
#                                              and moving, plus one machine-readable line per phase
#        script/measure_energy.sh --closed   unattended, panel closed with the scene off and then on
# Env:   PHASE_SECONDS   seconds per phase (default 60)
#        SETTLE_SECONDS  seconds to open or close the panel before sampling starts (default 8)
#        SHOTS_DIR       with --auto or --closed, a folder for one screenshot of the panel per phase, taken before sampling
#        SCENARIO        with --auto or --closed, the scene the probe build holds fixed: heavy (a night with the fire at
#                        full blaze, the default) or calm-day (afternoon, no fire)

PHASE_SECONDS="${PHASE_SECONDS:-60}"
SETTLE_SECONDS="${SETTLE_SECONDS:-8}"
SHOTS_DIR="${SHOTS_DIR:-}"
OPEN_BUDGET="3.0"
CLOSED_BUDGET="0.2"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODE="${1:-guided}"
DEV_BINARY="$ROOT_DIR/dist/OpenUsage.app/Contents/MacOS/OpenUsage"
DEV_DEFAULTS_DOMAIN="com.robinebers.openusage.dev"
OPEN_PANEL_NOTIFICATION="com.openusage.energyprobe.panel.open"
CLOSE_PANEL_NOTIFICATION="com.openusage.energyprobe.panel.close"
SCENE_KEY="baturiteScene"
PROBE_SCENARIO_KEY="energyProbe.scene"
SCENARIO="${SCENARIO:-heavy}"
REDUCE_ANIMATIONS_KEY="reduceAnimations"

case "$MODE" in
    guided | --auto | --closed) ;;
    *) echo "usage: $0 [--auto | --closed]" >&2; exit 2 ;;
esac

if [[ "$MODE" == "guided" ]]; then
    pid="$(pgrep -x OpenUsage | head -n 1 || true)"
    missing_hint="Start it first (script/build_and_run.sh), then run this again."
else
    # The unattended modes drive the dev build in dist/, never the installed app.
    pid="$(pgrep -f "$DEV_BINARY" | head -n 1 || true)"
    missing_hint="Start the energy probe build first: ENERGY_PROBE=1 script/build_and_run.sh run"
fi
if [[ -z "$pid" ]]; then
    echo "OpenUsage is not running. $missing_hint" >&2
    exit 1
fi

ws_pid="$(pgrep -x WindowServer | head -n 1 || true)"

# One sample per second of OpenUsage and of WindowServer, which composites the glass over the scene and so pays
# part of its cost. top's first reading for a process covers its whole life, so it is dropped.
# CPU % is time on a core, so it swings with the core type and clock the scheduler picks; cycles and instructions
# count the work itself, and POWER is the Energy Impact Activity Monitor shows.
# A refresh of the providers shows up as a one-second burst, so the median second is the steady cost of the scene.
# Prints "app_cpu app_peak ws_cpu ws_peak app_mcycles app_minstrs app_power ws_mcycles ws_power app_median_mcycles
# ws_median_mcycles": averages over the phase (peaks for CPU), cycles and instructions in millions per second.
sample() {
    local pids=(-pid "$pid")
    [[ -n "$ws_pid" ]] && pids+=(-pid "$ws_pid")
    top -l "$((PHASE_SECONDS + 1))" -s 1 "${pids[@]}" -stats pid,cpu,cycles,instrs,power \
        | awk -v app="$pid" -v ws="${ws_pid:-0}" '
            function number(text,   unit) {
                unit = substr(text, length(text))
                if (unit == "K") return text * 1e3
                if (unit == "M") return text * 1e6
                if (unit == "G" || unit == "B") return text * 1e9
                return text + 0
            }
            function median(values, count,   i, j, held) {
                for (i = 2; i <= count; i++) {
                    held = values[i]
                    for (j = i - 1; j >= 1 && values[j] > held; j--) values[j + 1] = values[j]
                    values[j + 1] = held
                }
                return count % 2 ? values[(count + 1) / 2] : (values[count / 2] + values[count / 2 + 1]) / 2
            }
            $1 == app { if (seenApp++) { a += $2; if ($2 > ap) ap = $2; ac += number($3); ai += number($4); apw += $5; an++; appCycles[an] = number($3) } }
            $1 == ws  { if (seenWs++)  { w += $2; if ($2 > wp) wp = $2; wc += number($3); wpw += $5; wn++; wsCycles[wn] = number($3) } }
            END { printf "%.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f\n",
                an ? a / an : 0, ap, wn ? w / wn : 0, wp, an ? ac / an / 1e6 : 0, an ? ai / an / 1e6 : 0,
                an ? apw / an : 0, wn ? wc / wn / 1e6 : 0, wn ? wpw / wn : 0,
                an ? median(appCycles, an) / 1e6 : 0, wn ? median(wsCycles, wn) / 1e6 : 0 }'
}

phase() {
    local title="$1" instructions="$2"
    echo >&2
    echo "== $title ==" >&2
    echo "$instructions" >&2
    read -r -p "Press Enter, then you have ${SETTLE_SECONDS} s before ${PHASE_SECONDS} s of sampling… " _ </dev/tty
    sleep "$SETTLE_SECONDS"
    echo "Sampling…" >&2
    sample
}

verdict() { awk -v value="$1" -v budget="$2" 'BEGIN { print (value <= budget) ? "within budget" : "OVER BUDGET" }'; }
difference() { awk -v a="$1" -v b="$2" 'BEGIN { printf "%.2f", a - b }'; }
footer() { echo "- Measured $(date "+%Y-%m-%d %H:%M"), $PHASE_SECONDS s per phase, on $(sw_vers -productVersion 2>/dev/null || uname -sr)."; }

run_guided() {
    echo "Measuring OpenUsage (pid $pid). Don't touch the panel while a phase samples." >&2
    read -r closed_cpu closed_peak closed_ws closed_ws_peak _ < <(phase "Phase 1 of 3: panel closed" \
        "Close the OpenUsage panel and leave it closed.")
    read -r off_cpu off_peak off_ws off_ws_peak _ < <(phase "Phase 2 of 3: panel open, scene off" \
        "Settings › Scene: turn Baturité Scene off. Then open the panel on the dashboard and leave it open.")
    read -r on_cpu on_peak on_ws on_ws_peak _ < <(phase "Phase 3 of 3: panel open, scene on" \
        "Turn Baturité Scene on. Then open the panel on the dashboard and leave it open.")

    local open_delta ws_delta
    open_delta="$(difference "$on_cpu" "$off_cpu")"
    ws_delta="$(difference "$on_ws" "$off_ws")"

    cat <<EOF

| Phase | OpenUsage avg CPU % | OpenUsage peak | WindowServer avg CPU % | WindowServer peak |
|---|---|---|---|---|
| 1. Panel closed | $closed_cpu | $closed_peak | $closed_ws | $closed_ws_peak |
| 2. Panel open, scene off | $off_cpu | $off_peak | $off_ws | $off_ws_peak |
| 3. Panel open, scene on | $on_cpu | $on_peak | $on_ws | $on_ws_peak |

- Closed: $closed_cpu% average CPU (budget ≤ $CLOSED_BUDGET%): $(verdict "$closed_cpu" "$CLOSED_BUDGET").
- Open: the scene adds $open_delta CPU points on average (budget ≤ +$OPEN_BUDGET): $(verdict "$open_delta" "$OPEN_BUDGET").
- WindowServer: $ws_delta CPU points more with the scene on (budget ≤ +$OPEN_BUDGET): $(verdict "$ws_delta" "$OPEN_BUDGET").
$(footer)
EOF
}

# --- unattended modes -------------------------------------------------------------------------------------------

saved_scene=""
saved_reduce_animations=""
saved_scenario=""
keep_awake_pid=""

# The scene's two real settings in the dev build's defaults, restored when the run ends.
remember_dev_setting() { defaults read "$DEV_DEFAULTS_DOMAIN" "$1" 2>/dev/null || true; }

restore_dev_setting() {
    local key="$1" saved="$2"
    if [[ -z "$saved" ]]; then
        defaults delete "$DEV_DEFAULTS_DOMAIN" "$key" 2>/dev/null || true
    else
        defaults write "$DEV_DEFAULTS_DOMAIN" "$key" -bool "$( [[ "$saved" == "1" ]] && echo true || echo false )"
    fi
}

finish_unattended_run() {
    notifyutil -p "$CLOSE_PANEL_NOTIFICATION" || true
    restore_dev_setting "$SCENE_KEY" "$saved_scene"
    restore_dev_setting "$REDUCE_ANIMATIONS_KEY" "$saved_reduce_animations"
    if [[ -z "$saved_scenario" ]]; then
        defaults delete "$DEV_DEFAULTS_DOMAIN" "$PROBE_SCENARIO_KEY" 2>/dev/null || true
    else
        defaults write "$DEV_DEFAULTS_DOMAIN" "$PROBE_SCENARIO_KEY" -string "$saved_scenario"
    fi
    [[ -n "$keep_awake_pid" ]] && kill "$keep_awake_pid" 2>/dev/null || true
}

prepare_unattended_run() {
    saved_scene="$(remember_dev_setting "$SCENE_KEY")"
    saved_reduce_animations="$(remember_dev_setting "$REDUCE_ANIMATIONS_KEY")"
    saved_scenario="$(remember_dev_setting "$PROBE_SCENARIO_KEY")"
    trap finish_unattended_run EXIT
    case "$SCENARIO" in
        heavy | calm-day) defaults write "$DEV_DEFAULTS_DOMAIN" "$PROBE_SCENARIO_KEY" -string "$SCENARIO" ;;
        *) echo "SCENARIO is '$SCENARIO', expected heavy or calm-day" >&2; exit 2 ;;
    esac
    # A display that sleeps mid-run would silently corrupt every number after it.
    caffeinate -d -i -w "$$" &
    keep_awake_pid="$!"
}

# off: the scene is not drawn. still: drawn once and held (what Reduce Animations does). moving: the full scene.
set_scene() {
    local scene_enabled="true" reduce_animations="false"
    case "$1" in
        off) scene_enabled="false" ;;
        still) reduce_animations="true" ;;
        moving) ;;
    esac
    defaults write "$DEV_DEFAULTS_DOMAIN" "$SCENE_KEY" -bool "$scene_enabled"
    defaults write "$DEV_DEFAULTS_DOMAIN" "$REDUCE_ANIMATIONS_KEY" -bool "$reduce_animations"
}

# The id of the app's open panel window, or nothing while it is closed. A screenshot of this window alone never
# shows the rest of the owner's screen.
panel_window_id() {
    swift - "$pid" <<'SWIFT'
import CoreGraphics
let appProcessID = Int32(CommandLine.arguments[1]) ?? 0
let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
let panel = windows.first { window in
    let height = (window[kCGWindowBounds as String] as? [String: Any])?["Height"] as? Double ?? 0
    return (window[kCGWindowOwnerPID as String] as? Int32) == appProcessID && height > 200
}
print(panel?[kCGWindowNumber as String] as? Int ?? "")
SWIFT
}

capture_screenshot() {
    [[ -n "$SHOTS_DIR" ]] || return 0
    local window_id
    window_id="$(panel_window_id)"
    if [[ -z "$window_id" ]]; then
        echo "no panel window to capture for '$1'" >&2
        return 0
    fi
    mkdir -p "$SHOTS_DIR"
    screencapture -x -l "$window_id" "$SHOTS_DIR/$1.png" || echo "screenshot of '$1' failed" >&2
}

# Puts the app in one state, waits for it to settle, then samples. The state is the scene setting and whether the
# panel is open: "$2" is off | still | moving, "$3" is open | closed.
unattended_phase() {
    local name="$1" scene="$2" panel="$3"
    echo "== $name ==" >&2
    set_scene "$scene"
    if [[ "$panel" == "open" ]]; then notifyutil -p "$OPEN_PANEL_NOTIFICATION"; else notifyutil -p "$CLOSE_PANEL_NOTIFICATION"; fi
    sleep "$SETTLE_SECONDS"
    capture_screenshot "$name"
    echo "Sampling…" >&2
    sample
}

# The names of the numbers sample prints, in order.
METRIC_NAMES=(app_cpu app_peak ws_cpu ws_peak app_mcycles app_minstrs app_power ws_mcycles ws_power app_median_mcycles ws_median_mcycles)

# One named number out of a line sample printed: metric app_cpu "$line".
metric() {
    local index
    for index in "${!METRIC_NAMES[@]}"; do
        if [[ "${METRIC_NAMES[$index]}" == "$1" ]]; then
            awk -v column="$((index + 1))" '{ print $column }' <<<"$2"
            return
        fi
    done
    echo "unknown metric '$1'" >&2
    return 1
}

# One line per phase for the loop to parse: every metric as name=value.
machine_line() {
    local line="ENERGY_PHASE name=$1" name
    for name in "${METRIC_NAMES[@]}"; do line+=" $name=$(metric "$name" "$2")"; done
    echo "$line"
}

phase_row() {
    echo "| $1 | $(metric app_cpu "$2") | $(metric app_peak "$2") | $(metric app_median_mcycles "$2") | $(metric app_power "$2") | $(metric ws_cpu "$2") | $(metric ws_peak "$2") | $(metric ws_median_mcycles "$2") |"
}

TABLE_HEADER='| Phase | OpenUsage CPU % | peak | median Mcycles/s | POWER | WindowServer CPU % | peak | median Mcycles/s |
|---|---|---|---|---|---|---|---|'

run_auto() {
    prepare_unattended_run
    echo "Measuring the energy probe build of OpenUsage (pid $pid). Leave the Mac alone while it runs." >&2
    local off still moving
    off="$(unattended_phase "open-scene-off" off open)"
    still="$(unattended_phase "open-scene-still" still open)"
    moving="$(unattended_phase "open-scene-moving" moving open)"

    local open_delta animation_delta ws_delta
    open_delta="$(difference "$(metric app_cpu "$moving")" "$(metric app_cpu "$off")")"
    animation_delta="$(difference "$(metric app_cpu "$moving")" "$(metric app_cpu "$still")")"
    ws_delta="$(difference "$(metric ws_cpu "$moving")" "$(metric ws_cpu "$still")")"

    cat <<EOF

$TABLE_HEADER
$(phase_row "Panel open, scene off" "$off")
$(phase_row "Panel open, scene still" "$still")
$(phase_row "Panel open, scene moving" "$moving")

- Open: the scene adds $open_delta CPU points on average over scene off (budget ≤ +$OPEN_BUDGET): $(verdict "$open_delta" "$OPEN_BUDGET").
- Animation: moving costs $animation_delta CPU points over still in the app and $ws_delta in WindowServer.
$(footer)

EOF
    machine_line off "$off"
    machine_line still "$still"
    machine_line moving "$moving"

    # Moving must cost more than holding still, or the phases did not take effect (a click closed the panel, the
    # settings did not reach the app).
    if ! awk -v moving="$(metric app_median_mcycles "$moving")" -v still="$(metric app_median_mcycles "$still")" 'BEGIN { exit !(moving > still) }'; then
        echo "SUSPECT RUN: the scene moving did not use more cycles than the scene still; the phases may not have applied." >&2
        exit 3
    fi
}

run_closed() {
    prepare_unattended_run
    echo "Measuring the energy probe build of OpenUsage with the panel closed (pid $pid)." >&2
    local off on
    off="$(unattended_phase "closed-scene-off" off closed)"
    on="$(unattended_phase "closed-scene-on" moving closed)"

    local closed_delta
    closed_delta="$(difference "$(metric app_cpu "$on")" "$(metric app_cpu "$off")")"

    cat <<EOF

$TABLE_HEADER
$(phase_row "Panel closed, scene off" "$off")
$(phase_row "Panel closed, scene on" "$on")

- Closed: the scene adds $closed_delta CPU points on average (budget ≤ +$CLOSED_BUDGET): $(verdict "$closed_delta" "$CLOSED_BUDGET").
$(footer)

EOF
    machine_line closed-off "$off"
    machine_line closed-on "$on"
}

case "$MODE" in
    guided) run_guided ;;
    --auto) run_auto ;;
    --closed) run_closed ;;
esac
