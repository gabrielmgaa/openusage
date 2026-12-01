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
# Prints "app_avg app_peak ws_avg ws_peak" (CPU %).
sample() {
    local pids=(-pid "$pid")
    [[ -n "$ws_pid" ]] && pids+=(-pid "$ws_pid")
    top -l "$((PHASE_SECONDS + 1))" -s 1 "${pids[@]}" -stats pid,cpu \
        | awk -v app="$pid" -v ws="${ws_pid:-0}" '
            $1 == app { if (seenApp++) { a += $2; if ($2 > ap) ap = $2; an++ } }
            $1 == ws  { if (seenWs++)  { w += $2; if ($2 > wp) wp = $2; wn++ } }
            END { printf "%.2f %.2f %.2f %.2f\n", an ? a / an : 0, ap, wn ? w / wn : 0, wp }'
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
    read -r closed_cpu closed_peak closed_ws closed_ws_peak < <(phase "Phase 1 of 3: panel closed" \
        "Close the OpenUsage panel and leave it closed.")
    read -r off_cpu off_peak off_ws off_ws_peak < <(phase "Phase 2 of 3: panel open, scene off" \
        "Settings › Scene: turn Baturité Scene off. Then open the panel on the dashboard and leave it open.")
    read -r on_cpu on_peak on_ws on_ws_peak < <(phase "Phase 3 of 3: panel open, scene on" \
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
    [[ -n "$keep_awake_pid" ]] && kill "$keep_awake_pid" 2>/dev/null || true
}

prepare_unattended_run() {
    saved_scene="$(remember_dev_setting "$SCENE_KEY")"
    saved_reduce_animations="$(remember_dev_setting "$REDUCE_ANIMATIONS_KEY")"
    trap finish_unattended_run EXIT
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

# One line per phase for the loop to parse.
machine_line() { echo "ENERGY_PHASE name=$1 app_avg_cpu=$2 app_peak_cpu=$3 ws_avg_cpu=$4 ws_peak_cpu=$5"; }

run_auto() {
    prepare_unattended_run
    echo "Measuring the energy probe build of OpenUsage (pid $pid). Leave the Mac alone while it runs." >&2
    read -r off_cpu off_peak off_ws off_ws_peak < <(unattended_phase "open-scene-off" off open)
    read -r still_cpu still_peak still_ws still_ws_peak < <(unattended_phase "open-scene-still" still open)
    read -r moving_cpu moving_peak moving_ws moving_ws_peak < <(unattended_phase "open-scene-moving" moving open)

    local open_delta animation_delta ws_delta
    open_delta="$(difference "$moving_cpu" "$off_cpu")"
    animation_delta="$(difference "$moving_cpu" "$still_cpu")"
    ws_delta="$(difference "$moving_ws" "$still_ws")"

    cat <<EOF

| Phase | OpenUsage avg CPU % | OpenUsage peak | WindowServer avg CPU % | WindowServer peak |
|---|---|---|---|---|
| Panel open, scene off | $off_cpu | $off_peak | $off_ws | $off_ws_peak |
| Panel open, scene still | $still_cpu | $still_peak | $still_ws | $still_ws_peak |
| Panel open, scene moving | $moving_cpu | $moving_peak | $moving_ws | $moving_ws_peak |

- Open: the scene adds $open_delta CPU points on average over scene off (budget ≤ +$OPEN_BUDGET): $(verdict "$open_delta" "$OPEN_BUDGET").
- Animation: moving costs $animation_delta CPU points over still in the app and $ws_delta in WindowServer.
$(footer)

EOF
    machine_line off "$off_cpu" "$off_peak" "$off_ws" "$off_ws_peak"
    machine_line still "$still_cpu" "$still_peak" "$still_ws" "$still_ws_peak"
    machine_line moving "$moving_cpu" "$moving_peak" "$moving_ws" "$moving_ws_peak"

    # Moving must cost more than holding still, or the phases did not take effect (a click closed the panel, the
    # settings did not reach the app).
    if ! awk -v moving="$moving_cpu" -v still="$still_cpu" 'BEGIN { exit !(moving > still) }'; then
        echo "SUSPECT RUN: scene moving ($moving_cpu%) did not cost more than scene still ($still_cpu%); the phases may not have applied." >&2
        exit 3
    fi
}

run_closed() {
    prepare_unattended_run
    echo "Measuring the energy probe build of OpenUsage with the panel closed (pid $pid)." >&2
    read -r off_cpu off_peak off_ws off_ws_peak < <(unattended_phase "closed-scene-off" off closed)
    read -r on_cpu on_peak on_ws on_ws_peak < <(unattended_phase "closed-scene-on" moving closed)

    local closed_delta
    closed_delta="$(difference "$on_cpu" "$off_cpu")"

    cat <<EOF

| Phase | OpenUsage avg CPU % | OpenUsage peak | WindowServer avg CPU % | WindowServer peak |
|---|---|---|---|---|
| Panel closed, scene off | $off_cpu | $off_peak | $off_ws | $off_ws_peak |
| Panel closed, scene on | $on_cpu | $on_peak | $on_ws | $on_ws_peak |

- Closed: the scene adds $closed_delta CPU points on average (budget ≤ +$CLOSED_BUDGET): $(verdict "$closed_delta" "$CLOSED_BUDGET").
$(footer)

EOF
    machine_line closed-off "$off_cpu" "$off_peak" "$off_ws" "$off_ws_peak"
    machine_line closed-on "$on_cpu" "$on_peak" "$on_ws" "$on_ws_peak"
}

case "$MODE" in
    guided) run_guided ;;
    --auto) run_auto ;;
    --closed) run_closed ;;
esac
