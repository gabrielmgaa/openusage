#!/usr/bin/env bash
set -euo pipefail

# Builds this fork and installs it as /Applications/OpenUsage.app, in place of the official app.
#   - Same name and bundle id (com.robinebers.openusage), so your settings carry over.
#   - Signed with your Apple Development identity (or ad hoc), so macOS may ask once to let it read the
#     accounts' Keychain items; if it can't, add the accounts again.
#   - No update feed: it never updates itself, and reinstalling the official OpenUsage replaces it.
#   - The app it replaces is moved to ~/OpenUsage-backup-<date>.app, never deleted.
#
# Usage: script/install_fork.sh
# Env:   INSTALL_FORK_DRY_RUN=1   print each step without building or touching /Applications

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OFFICIAL_ID="com.robinebers.openusage"
TARGET="/Applications/OpenUsage.app"
BUILT="$ROOT_DIR/dist/OpenUsage.app"
BACKUP="$HOME/OpenUsage-backup-$(date +%Y-%m-%d-%H%M).app"
DRY_RUN="${INSTALL_FORK_DRY_RUN:-0}"

step() {
    echo "==> $*"
}

run() {
    if [[ "$DRY_RUN" == "1" ]]; then
        echo "    (dry run) $*"
    else
        "$@"
    fi
}

step "Building the fork as $OFFICIAL_ID"
run env BUNDLE_ID="$OFFICIAL_ID" CONFIG=release "$ROOT_DIR/script/build_and_run.sh" build
if [[ "$DRY_RUN" != "1" && ! -d "$BUILT" ]]; then
    echo "error: the build did not produce $BUILT; nothing was installed." >&2
    exit 1
fi

if pgrep -x OpenUsage >/dev/null 2>&1; then
    step "Quitting the running OpenUsage"
    run osascript -e "quit app id \"$OFFICIAL_ID\""
    for _ in $(seq 1 20); do
        pgrep -x OpenUsage >/dev/null 2>&1 || break
        [[ "$DRY_RUN" == "1" ]] && break
        sleep 0.5
    done
    if [[ "$DRY_RUN" != "1" ]] && pgrep -x OpenUsage >/dev/null 2>&1; then
        echo "error: OpenUsage is still running; quit it from its menu and run this again." >&2
        exit 1
    fi
fi

if [[ -d "$TARGET" ]]; then
    step "Keeping the current app at $BACKUP"
    run mv "$TARGET" "$BACKUP"
fi

step "Installing $TARGET"
run /usr/bin/ditto "$BUILT" "$TARGET"

step "Opening it"
run /usr/bin/open "$TARGET"

cat <<EOF

Done. Settings › General › Updates shows "dev (<commit>)" for this build.
To go back to the official app: quit OpenUsage, then
  rm -rf "$TARGET" && mv "$BACKUP" "$TARGET"
or reinstall it from https://github.com/robinebers/openusage/releases.
EOF
