#!/bin/bash
# Wrapper around the authoritative Keychain preflight — the check itself runs inside the
# installed, signed InterviewAssist binary (Keychain trusted-application/ACL decisions are
# caller-identity dependent, so a standalone script under a different process would not be
# meaningful evidence). Prints the app's one status line and exits with its matching code.
#
# Usage: StealthApp/scripts/keychain-preflight.sh
set -euo pipefail

APP="/Applications/InterviewAssist.app/Contents/MacOS/InterviewAssist"
if [[ ! -x "$APP" ]]; then
  echo "KEYCHAIN_ERROR:app-not-installed" >&2
  exit 4
fi

exec "$APP" --keychain-preflight
