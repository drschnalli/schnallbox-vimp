#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="build/Schnallbox VIMP.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp launch.py catalog.py "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Schnallbox VIMP</string>
<key>CFBundleIdentifier</key><string>community.schnallbox.vimp</string>
<key>CFBundleExecutable</key><string>Browser</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.4</string>
<key>CFBundleVersion</key><string>5</string>
</dict></plist>
PLIST
MACOSX_DEPLOYMENT_TARGET=13.0 xcrun swiftc -parse-as-library Browser.swift Paths.swift TV.swift -o "$app/Contents/MacOS/Browser"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
