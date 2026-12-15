#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
cargo build --release
app="target/Rust Ring.app"
bin="$app/Contents/MacOS"
mkdir -p "$bin"
cp target/release/rust-ring "$bin/"
swiftc -swift-version 5 -O native/*.swift -o "$bin/RustRing"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.rustring.desktop</string>
<key>CFBundleName</key><string>Rust Ring</string>
<key>CFBundleExecutable</key><string>RustRing</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSAppleEventsUsageDescription</key><string>Управление музыкой и системными настройками по вашей команде.</string>
<key>CFBundleDocumentTypes</key><array><dict>
<key>CFBundleTypeRole</key><string>Viewer</string>
<key>LSHandlerRank</key><string>Alternate</string>
<key>LSItemContentTypes</key><array><string>public.item</string></array>
</dict></array>
</dict></plist>
PLIST
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
if [[ ${1:-} == open ]]; then open "$app"; fi
dist="target/Rust Ring"
mkdir -p "$dist"
ditto "$app" "$dist/Rust Ring.app"
cp Install.command README.md LICENSE "$dist/"
ditto -c -k --keepParent "$dist" "target/Rust Ring.zip"
