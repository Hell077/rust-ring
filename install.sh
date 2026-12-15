#!/usr/bin/env bash
# Install the last published release, or test a local release directory in CI.
set -euo pipefail
install_rust_ring() (
  set -euo pipefail
  base=https://github.com/Hell077/rust-ring/releases/latest/download
  case "$(uname -s):$(uname -m)" in
    Darwin:arm64)
      archive=rust-ring-macos-arm64.zip
      parent="$HOME/Applications"
      dest="$parent/Rust Ring.app"
      ;;
    Linux:x86_64)
      archive=rust-ring-linux-x64.tar.gz
      parent="$HOME/.local/opt"
      dest="$parent/rust-ring"
      ;;
    *) echo "Supported: Apple Silicon macOS 14+ and Linux x86_64." >&2; exit 1 ;;
  esac
  local_dir=""
  if [[ $# != 0 ]]; then
    [[ $# == 2 && $1 == --local-dir ]] || exit 2
    local_dir=$(cd "$2" && pwd)
  fi
  mkdir -p "$parent"
  work=$(mktemp -d "$parent/.rust-ring.XXXXXXXX")
  cleanup() {
    if [[ -e "$work/previous" ]]; then
      if [[ ! -e "$dest" ]]; then mv "$work/previous" "$dest" || return 1
      else echo "Backup retained in $work" >&2; return 1; fi
    fi
    rm -rf -- "$work"
  }
  trap cleanup EXIT
  cd "$work"
  for file in SHA256SUMS "$archive"; do
    if [[ -n "$local_dir" ]]; then
      cp "$local_dir/$file" "$file"
    else
      curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 "$base/$file" -o "$file"
    fi
  done
  expected=$(awk -v file="$archive" '$2==file {print $1}' SHA256SUMS)
  if [[ $archive == *.zip ]]; then
    actual=$(shasum -a 256 "$archive" | awk '{print $1}')
  else
    actual=$(sha256sum "$archive" | awk '{print $1}')
  fi
  [[ $expected == "$actual" && ${#expected} == 64 ]] || { echo "SHA-256 mismatch. Installation stopped." >&2; exit 1; }
  if [[ $archive == *.zip ]]; then
    ditto -x -k "$archive" .
    src="$work/Rust Ring/Rust Ring.app"
    codesign --verify --deep --strict "$src"
    if [[ -e "$dest" ]]; then
      [[ $(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist") == local.rustring.desktop ]] || exit 1
      if pgrep -fx "$dest/Contents/MacOS/RustRing" >/dev/null; then
        echo "Quit Rust Ring and run the command again." >&2; exit 1
      fi
    fi
  else
    src="$work/new"
    mkdir "$src"
    tar -xzf "$archive" -C "$src"
    test -x "$src/rust-ring"
    touch "$src/.rust-ring-install"
    mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications"
    link="$HOME/.local/bin/rust-ring"
    desktop="$HOME/.local/share/applications/rust-ring.desktop"
    if [[ -e "$dest" && ! -f "$dest/.rust-ring-install" ]] ||
       { [[ -e "$link" || -L "$link" ]] && [[ "$(readlink "$link" || true)" != "$dest/rust-ring" ]]; }; then
      echo "An unmanaged Rust Ring installation already exists." >&2; exit 1
    fi
    if [[ -e "$desktop" ]] && ! grep -q '^X-RustRing-Managed=true$' "$desktop"; then
      echo "An unmanaged desktop entry already exists." >&2; exit 1
    fi
  fi
  [[ ! -L "$dest" ]] || { echo "Refusing to replace a symbolic link." >&2; exit 1; }
  if [[ -e "$dest" ]]; then mv "$dest" "$work/previous"; fi
  mv "$src" "$dest"
  if [[ $archive == *.gz ]]; then
    ln -sfn "$dest/rust-ring" "$link"
    cat > "$work/launcher" <<ENTRY
[Desktop Entry]
Type=Application
Name=Rust Ring
Exec="$dest/rust-ring" %F
Icon=$dest/assets/icon.png
Categories=Utility;
Terminal=false
X-RustRing-Managed=true
ENTRY
    mv -f "$work/launcher" "$desktop"
  fi
  rm -rf -- "$work/previous"
  echo "Rust Ring installed in $dest. Open it from your applications menu or folder."
)
install_rust_ring "$@"
