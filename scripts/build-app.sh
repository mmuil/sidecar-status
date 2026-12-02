#!/usr/bin/env bash
# Builds "sidecar-status.app" into build/. With --install, copies it to /Applications and starts it.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="sidecar-status"
EXECUTABLE="sidecar-status"
APP="build/$APP_NAME.app"

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$EXECUTABLE" "$APP/Contents/MacOS/$EXECUTABLE"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x "$EXECUTABLE" 2>/dev/null || true
  # Earlier builds were called "Sidecar Status.app"
  pkill -x SidecarStatus 2>/dev/null || true
  rm -rf "/Applications/Sidecar Status.app"
  rm -rf "/Applications/$APP_NAME.app"
  cp -R "$APP" /Applications/
  open "/Applications/$APP_NAME.app"
  echo "Installed and started /Applications/$APP_NAME.app"
fi
