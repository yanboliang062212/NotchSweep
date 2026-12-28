#!/bin/bash
set -e
cd "$(dirname "$0")"
APP="build/净岛.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -swift-version 5 -O \
  -o "$APP/Contents/MacOS/NotchSweep" \
  Sources/Model.swift Sources/Guard.swift Sources/NotchWindow.swift Sources/UI.swift Sources/main.swift

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>净岛</string>
  <key>CFBundleDisplayName</key><string>净岛</string>
  <key>CFBundleIdentifier</key><string>com.notchsweep.app</string>
  <key>CFBundleExecutable</key><string>NotchSweep</string>
  <key>CFBundleVersion</key><string>1.0</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSSupportsAutomaticTermination</key><false/>
  <key>NSHumanReadableCopyright</key><string>净岛 NotchSweep · 本地工具</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP" 2>/dev/null || true
echo "打包完成：$APP"