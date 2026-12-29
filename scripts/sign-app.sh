#!/usr/bin/env bash
# Signs the bundle `make app-signed` built with the identity UC_SIGN_IDENTITY names, the name
# `security find-identity -v -p codesigning` prints: the CLI first, then the app, nested code
# before its container, each with the hardened runtime and no entitlements, since neither is
# sandboxed (PLAN.md §2.8). It asks for no secure timestamp, so a local build signs offline.
# codesign is bounded: if it stops to ask for the keychain password, the run fails rather than wait.
#
#   UC_SIGN_IDENTITY="Apple Development: <name> (<id>)" scripts/sign-app.sh <Unicord.app>
set -euo pipefail

APP="${1:?usage: sign-app.sh <Unicord.app>}"
IDENTITY="${UC_SIGN_IDENTITY:?set UC_SIGN_IDENTITY to the Developer ID Application or Apple Development identity name}"

sign_one() {
  local path="$1" pid killer status
  codesign --force --options runtime --timestamp=none --sign "$IDENTITY" "$path" &
  pid=$!
  ( sleep 60; kill -9 "$pid" 2>/dev/null ) >/dev/null 2>&1 </dev/null &
  killer=$!
  set +e
  wait "$pid"
  status=$?
  set -e
  pkill -P "$killer" sleep 2>/dev/null || true
  kill "$killer" 2>/dev/null || true
  wait "$killer" 2>/dev/null || true
  if [ "$status" -ne 0 ]; then
    echo "sign: codesign failed or did not finish for $path (status $status)" >&2
    exit 1
  fi
  printf 'signed %s\n' "$path"
}

sign_one "$APP/Contents/Helpers/unicord"
sign_one "$APP"
codesign --verify --deep --strict "$APP"
printf 'verified %s\n' "$APP"
