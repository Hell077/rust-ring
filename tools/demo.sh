#!/bin/bash
# Render the macOS wheel with sample input and a scripted pointer.
set -euo pipefail
cd "$(dirname "$0")/.."
cargo build --release --locked
mkdir -p target/demo
sed '/^let app = NSApplication.shared/,$d' native/main.swift > target/demo/main.swift
cat tools/demo.swift >> target/demo/main.swift
swiftc target/demo/main.swift native/{Clipboard,Documents,Progress,Language}.swift -o target/release/demo
cp locales/ui.tsv target/release/ui.tsv
if [[ $# == 0 ]]; then set -- en ru; fi
for lang in "$@"; do
  case "$lang" in
    en) output=assets/demo.en.gif ;;
    ru) output=assets/demo.ru.gif ;;
    *) echo "Usage: $0 [en] [ru]" >&2; exit 1 ;;
  esac
  target/release/demo -language "$lang" -style 0 -accent 0 -material 0
  ffmpeg -loglevel error -y -framerate 15 -i 'target/demo/%03d.png' -filter_complex 'scale=760:420:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse=dither=bayer:bayer_scale=4' -loop 0 target/demo.gif
  magick target/demo.gif -coalesce -layers Optimize "$output"
done
