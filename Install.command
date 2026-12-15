#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app='Rust Ring.app'
src="$app"
if [[ ! -d "$src" ]]; then
    src="target/$app"
    if [[ ! -d "$src" ]]; then ./build.sh; fi
fi
codesign --verify --deep --strict "$src"
dest="$HOME/Applications/$app"
if [[ -e "$dest" ]]; then
    echo "Rust Ring уже установлен. Для обновления закройте приложение и замените его вручную."
    exit 1
fi
mkdir -p "$HOME/Applications"
ditto "$src" "$dest"
codesign --verify --deep --strict "$dest"
open "$dest"
echo "Rust Ring установлен. Нажмите ⌥⌘ или выберите значок кольца в строке меню."
for dep in ffmpeg ffprobe magick; do
    if ! PATH="/opt/homebrew/bin:/usr/local/bin:$PATH" command -v "$dep" >/dev/null; then
        echo "Для мультимедиа установите зависимости через Homebrew: brew install ffmpeg imagemagick"
        break
    fi
done
if [[ ! -x /Applications/LibreOffice.app/Contents/MacOS/soffice ]]; then
    echo "Для конвертации документов установите LibreOffice в /Applications."
fi
