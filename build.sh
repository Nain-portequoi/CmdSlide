#!/bin/bash
# Compile CmdSlide, l'installe dans /Applications et la lance.
set -euo pipefail
cd "$(dirname "$0")"

NAME="CmdSlide"
ID="be.kalscheuer.cmdslide"
OUT="build/$NAME.app"

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Il manque les outils Apple. Lance : xcode-select --install"
  exit 1
fi

rm -rf build
mkdir -p "$OUT/Contents/MacOS"
mkdir -p "$OUT/Contents/Resources"
cp AppIcon.icns "$OUT/Contents/Resources/"
echo "Compilation..."
xcrun swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos13.0" \
  Sources/*.swift -o "$OUT/Contents/MacOS/$NAME"

cat > "$OUT/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleExecutable</key><string>$NAME</string>
  <key>CFBundleIdentifier</key><string>$ID</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST

codesign --force --sign - "$OUT"

# Chaque compilation change la signature : on retire l'ancienne autorisation
# de CmdSlide (et seulement la sienne) pour que macOS la redemande proprement.
pkill -x "$NAME" 2>/dev/null || true
for _ in $(seq 1 20); do pgrep -x "$NAME" >/dev/null || break; sleep 0.25; done
tccutil reset Accessibility "$ID" >/dev/null 2>&1 || true

rm -rf "/Applications/$NAME.app"
cp -R "$OUT" /Applications/
sleep 1
for _ in 1 2 3 4; do open "/Applications/$NAME.app" 2>/dev/null && break; sleep 2; done
echo "OK. Autorise CmdSlide dans System Settings > Privacy & Security > Accessibility."
