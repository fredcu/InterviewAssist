#!/bin/bash
# Strictly non-interactive Keychain gate for automated live tests (Claude rebuild/UAT cycles).
# Runs the app-owned, timeout-contained `--keychain-preflight` probe and nothing else — it never
# invokes `--keychain-authorize` (which may present native Keychain UI) and never waits for GUI
# input. If the key isn't currently decryptable without interaction, this fails fast so the caller
# can stop cleanly instead of hanging, and reports that a human needs to run
# Settings > "Authorize Existing Key…" once.
#
# Usage: StealthApp/scripts/unattended-live-preflight.sh
# Exit 0 + "KEYCHAIN_READY"  -> safe to start the live Realtime test.
# Any other exit             -> do not proceed; a manual Keychain gate may be required.
#
# Deliberately not `set -e`: the app's own preflight exit code is expected to be nonzero on a
# non-ready result, and this script must still report that cleanly rather than aborting early.
set -uo pipefail

APP="/Applications/InterviewAssist.app/Contents/MacOS/InterviewAssist"
if [[ ! -x "$APP" ]]; then
  echo "KEYCHAIN_ERROR:app-not-installed"
  exit 4
fi

OUTPUT="$("$APP" --keychain-preflight)"
STATUS=$?
echo "$OUTPUT"

if [[ "$STATUS" -eq 0 && "$OUTPUT" == "KEYCHAIN_READY" ]]; then
  exit 0
fi

echo "MANUAL_KEYCHAIN_GATE_REQUIRED"
exit "$STATUS"
