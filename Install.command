#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
language=$(defaults read -g AppleLanguages 2>/dev/null | sed -n '2p' | tr -d ' ",')
message() {
    case "$language" in
        ru*) echo "$1" ;;
        es*) echo "$3" ;;
        *) echo "$2" ;;
    esac
}
app='Rust Ring.app'
src="$app"
if [[ ! -d "$src" ]]; then
    src="target/$app"
    if [[ ! -d "$src" ]]; then ./build.sh; fi
fi
codesign --verify --deep --strict "$src"
dest="$HOME/Applications/$app"
if [[ -e "$dest" ]]; then
    message "Rust Ring уже установлен. Для обновления закройте приложение и замените его вручную." "Rust Ring is already installed. Quit the app and replace it manually to update." "Rust Ring ya está instalado. Para actualizarlo, cierra la aplicación y sustitúyela manualmente."
    exit 1
fi
mkdir -p "$HOME/Applications"
ditto "$src" "$dest"
codesign --verify --deep --strict "$dest"
open "$dest"
message "Rust Ring установлен. Нажмите ⌥⌘ или выберите значок кольца в строке меню." "Rust Ring installed. Press ⌥⌘ or click its menu bar icon." "Rust Ring instalado. Pulsa ⌥⌘ o haz clic en el icono de la barra de menús."
for dep in ffmpeg ffprobe magick; do
    if ! PATH="/opt/homebrew/bin:/usr/local/bin:$PATH" command -v "$dep" >/dev/null; then
        message "Для мультимедиа установите зависимости через Homebrew: brew install ffmpeg imagemagick" "Install media tools with Homebrew: brew install ffmpeg imagemagick" "Instala las herramientas multimedia con Homebrew: brew install ffmpeg imagemagick"
        break
    fi
done
if [[ ! -x /Applications/LibreOffice.app/Contents/MacOS/soffice ]]; then
    message "Для конвертации документов установите LibreOffice в /Applications." "Install LibreOffice in /Applications to convert documents." "Instala LibreOffice en /Applications para convertir documentos."
fi
