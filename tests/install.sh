#!/usr/bin/env bash
set -euo pipefail
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export HOME="$root/home"
mkdir -p "$HOME" "$root/release"
case $(uname -s) in
  Darwin) name=rust-ring-macos-arm64.zip; binary="$HOME/Applications/Rust Ring.app/Contents/MacOS/RustRing" ;;
  Linux) name=rust-ring-linux-x64.tar.gz; binary="$HOME/.local/bin/rust-ring" ;;
esac
cp "$1" "$root/release/$name"
(cd "$root/release"; shasum -a 256 "$name" > SHA256SUMS)
bash install.sh --local-dir "$root/release"
test -x "$binary"
bash install.sh --local-dir "$root/release"
test -x "$binary"
printf bad >> "$root/release/$name"
if bash install.sh --local-dir "$root/release"; then echo "Accepted a corrupted package"; exit 1; fi
test -x "$binary"
