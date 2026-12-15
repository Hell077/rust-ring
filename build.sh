#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
cargo build --release
app="target/Rust Ring.app"
bin="$app/Contents/MacOS"
mkdir -p "$bin" "$app/Contents/Resources" target/Ring.iconset
cp locales/ui.tsv "$app/Contents/Resources/"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [[ $scale == 2 ]]; then suffix="@2x"; fi
    sips -z $((size*scale)) $((size*scale)) assets/icon.png --out "target/Ring.iconset/icon_${size}x${size}${suffix}.png" >/dev/null
  done
done
iconutil -c icns target/Ring.iconset -o "$app/Contents/Resources/Ring.icns"
cp target/release/rust-ring "$bin/"
swiftc -swift-version 5 -O native/*.swift -o "$bin/RustRing"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIconFile</key><string>Ring.icns</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>ru</string><string>es</string></array>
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
for locale in ru en es; do
  case "$locale" in
    ru) reason="Управление музыкой и системными настройками по вашей команде." ;;
    es) reason="Controla la música y los ajustes del sistema cuando lo solicitas." ;;
    en) reason="Control music and system settings at your request." ;;
  esac
  folder="$app/Contents/Resources/$locale.lproj"
  mkdir -p "$folder"
  printf '"NSAppleEventsUsageDescription" = "%s";\n' "$reason" > "$folder/InfoPlist.strings"
done
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
if [[ ${1:-} == open ]]; then open "$app"; fi
dist="target/Rust Ring"
mkdir -p "$dist"
ditto "$app" "$dist/Rust Ring.app"
rm -f "$dist/README.en.md"
cp install.sh install.ps1 Install.command README*.md LICENSE "$dist/"
mkdir -p "$dist/assets"
rm -f "$dist/assets/demo.gif"
cp assets/icon.png assets/demo.en.gif assets/demo.ru.gif "$dist/assets/"
ditto -c -k --keepParent "$dist" "target/Rust Ring.zip"
