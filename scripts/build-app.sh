#!/usr/bin/env bash
# Build Lanes.app. Usage: scripts/build-app.sh [--install]
#   --install  copy to /Applications and (re)launch
set -euo pipefail
cd "$(dirname "$0")/.."

APP=build/Lanes.app
swift build -c release
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/Lanes "$APP/Contents/MacOS/Lanes"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Lanes</string>
  <key>CFBundleDisplayName</key><string>Lanes</string>
  <key>CFBundleIdentifier</key><string>com.gabrielcasemiro.lanes</string>
  <key>CFBundleExecutable</key><string>Lanes</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# A stable signing identity keeps the Accessibility permission across rebuilds.
IDENTITY="${LANES_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/{print $2; exit}')}"
codesign --force --options runtime --sign "${IDENTITY:--}" "$APP"
echo "Built $APP (signed with: ${IDENTITY:-ad-hoc})"

if [[ "${1:-}" == "--install" ]]; then
  LABEL=com.gabrielcasemiro.lanes
  AGENT="$HOME/Library/LaunchAgents/$LABEL.plist"
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  pkill -x Lanes 2>/dev/null || true
  sleep 1
  rm -rf /Applications/Lanes.app
  cp -R "$APP" /Applications/

  # Launch agent: start at login, restart after a crash, but stay closed after Quit (exit 0).
  mkdir -p "$(dirname "$AGENT")"
  cat > "$AGENT" <<AGENTPLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>/Applications/Lanes.app/Contents/MacOS/Lanes</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key>
  <dict><key>SuccessfulExit</key><false/></dict>
  <key>ThrottleInterval</key><integer>5</integer>
  <key>ProcessType</key><string>Interactive</string>
</dict>
</plist>
AGENTPLIST
  launchctl bootstrap "gui/$(id -u)" "$AGENT"
  echo "Installed /Applications/Lanes.app and launch agent $AGENT"
fi
