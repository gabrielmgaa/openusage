# Block 7: Fork install

A script that builds the fork with the official name and bundle id and replaces `/Applications/OpenUsage.app` on the owner's Mac, keeping a backup; plus the README steps. Repo: this fork. Depends on all code blocks (1–6).

## What changes

- New `script/install_fork.sh`: none → runs `BUNDLE_ID=com.robinebers.openusage CONFIG=release script/build_and_run.sh build`; quits a running OpenUsage (`osascript -e 'quit app id "com.robinebers.openusage"'`, then waits for the process to exit); moves the current `/Applications/OpenUsage.app` to `~/OpenUsage-backup-<yyyy-mm-dd-HHMM>.app`; copies `dist/OpenUsage.app` with `ditto`; opens it. Prints what it did and how to restore the backup. Bash with `set -euo pipefail`, refuses to run if the build failed or `dist/OpenUsage.app` is missing.
- `README.md` "Build from source": new "Install this fork" steps (clone, `script/install_fork.sh`, what to expect on first launch, how to go back to the official app).
- `docs/updates.md`: one paragraph: a fork build has no Sparkle feed (no `SUFeedURL`), so it never updates itself; reinstalling the official app replaces it.
- Not touched: `script/release.sh`, `.github/workflows/release.yml`, the appcast URL and the Sparkle key (AGENTS.md guardrail).

## Risk areas

- Secrets: the accounts' credentials live in the Keychain under the official app's signature. The fork is signed with the owner's Apple Development identity (or ad hoc); macOS may ask to allow access, or the accounts may need to be added again (`CredentialVault`). The script never reads or moves Keychain items.
- Writes to data: replaces `/Applications/OpenUsage.app`; the backup is moved, never deleted.

## Files above ~500 lines

None.

## Stops

- **Critical: the install runs on the owner's Mac.** Before running, the owner confirms the official app can be replaced. Settings (UserDefaults, same bundle id) are kept.

## Done criterion

No Swift code, so no seams. Done when: shellcheck is clean; a dry run (`INSTALL_FORK_DRY_RUN=1`) prints the steps without touching `/Applications`; on the owner's Mac the script installs the fork, `/Applications/OpenUsage.app` shows "dev (<sha>)" in Settings › Updates, the backup exists, and the usage screen shows the scene; the README steps were followed as written.

## Assumed without asking

(filled during execution)

## Result

(filled with the owner's confirmation)
