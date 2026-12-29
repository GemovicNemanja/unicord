#!/usr/bin/env bash
# Completes the app bundle xcodebuild made, so one bundle holds everything the owner launches
# (PLAN.md §2.8): the unicord CLI in Contents/Helpers, where case-insensitive APFS cannot collide it
# with the app's own executable, and the built-in template packs in Contents/Resources/Templates,
# each pack's files without its test fixtures. Then it removes the bundle's Launch Services record,
# so a build copy never answers `open -b dev.unicord.app` (apps/macos/AGENTS.md).
#
#   bundle-app.sh <Unicord.app> <debug|release>
set -euo pipefail

APP="${1:?usage: bundle-app.sh <Unicord.app> <debug|release>}"
CONFIG="${2:?usage: bundle-app.sh <Unicord.app> <debug|release>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[ -d "$APP/Contents" ] || { echo "bundle-app: $APP is not an app bundle" >&2; exit 1; }

swift build --package-path "$ROOT" -c "$CONFIG" --arch arm64 --product unicord --force-resolved-versions
BIN="$(swift build --package-path "$ROOT" -c "$CONFIG" --arch arm64 --show-bin-path)"
mkdir -p "$APP/Contents/Helpers"
cp "$BIN/unicord" "$APP/Contents/Helpers/unicord"

TEMPLATES="$APP/Contents/Resources/Templates"
rm -rf "$TEMPLATES"
for pack in "$ROOT"/templates/*/; do
  name="$(basename "$pack")"
  mkdir -p "$TEMPLATES/$name"
  rsync -a --exclude fixtures "$pack" "$TEMPLATES/$name/"
done

# lsregister lives inside the LaunchServices framework, not on PATH.
PATH="$PATH:/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support"
lsregister -u "$(cd "$APP" && pwd -P)" >/dev/null 2>&1 || true
echo "bundled the CLI and $(find "$TEMPLATES" -name '*.md' | wc -l | tr -d ' ') template files into $APP"
