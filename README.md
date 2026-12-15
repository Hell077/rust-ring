<img src="assets/icon.png" width="88" alt="Rust Ring">

# Rust Ring

**English** · [Русский](README.ru.md) · [Español](README.es.md)

Rust Ring is a free radial file menu for **macOS, Windows and Linux**. It processes files locally and is available under the MIT license.

![Opening the tools and image format menus on macOS](assets/demo.en.gif)

The demo shows the macOS interface in English with a scripted pointer. Windows and Linux use a separate window.

## Language

On first launch, Rust Ring follows your primary system language. It supports English, Russian and Spanish, including regional variants. Other languages fall back to English.

- **macOS** — click the Rust Ring menu bar icon and choose **Settings → Language**.
- **Windows and Linux** — open **Settings → Language** at the top of the window.

If the menu is in Russian, choose **Настройки → Язык → English**. In Spanish, choose **Ajustes → Idioma → English**. The change takes effect immediately and persists between sessions. Choose **System default** to follow the system again. System dialogs and third-party tools may use their own language.

## Choose a version

| Feature | macOS 14+ | Windows and Linux |
| --- | --- | --- |
| Menu | Menu bar and radial menu under the pointer | Window with a wheel and command panel |
| Input | Hold ⌥ during a drag or select files from the menu | Drop files, use the file picker or pass paths as arguments |
| Images, media and documents | ImageMagick, FFmpeg and LibreOffice | Same tools |
| PDF | PDFKit and Vision | qpdf and Poppler |
| Output | Preview and confirm | Unique names in the first file’s folder |
| Files | Shelf, sorting, moving, copying and ZIP | Copy, duplicate, name, path and ZIP |
| System tools, clipboard history, OCR and background removal | Available | Unavailable |

The core uses Rust. The macOS interface uses Swift and AppKit. Windows and Linux use Rust and egui. There are no mobile builds.

## Installation

Quit Rust Ring first. Run the same command to install or update the latest stable release. The installer verifies the archive against SHA256SUMS and installs for the current user.

**macOS 14+ (Apple Silicon) / Linux x64**

```bash
curl -fsSL https://raw.githubusercontent.com/Hell077/rust-ring/main/install.sh | bash
```

**Windows x64 (PowerShell)**

```powershell
irm https://raw.githubusercontent.com/Hell077/rust-ring/main/install.ps1 | iex
```

The commands run installer code from this repository. Review [install.sh](install.sh) or [install.ps1](install.ps1) first. On macOS open ~/Applications/Rust Ring.app. On Linux use the application menu or ~/.local/bin/rust-ring. On Windows use the Start menu. External converters are optional and installed separately.

For manual installation, download the archive for your platform from [GitHub Releases](https://github.com/Hell077/rust-ring/releases/latest). Each push to main triggers a new release after all three builds and tests pass. Pull requests run checks only.

### Windows x64

Run `rust-ring.exe`. For conversions and archives, install FFmpeg with ffprobe, ImageMagick 7, qpdf, Poppler and 7-Zip. Make sure `ffmpeg`, `ffprobe`, `magick`, `qpdf`, `pdftotext`, `pdftoppm` and `7z` are on PATH. Rust Ring looks for LibreOffice in Program Files or on PATH. Restart the app after changing PATH.

### Linux x64

The build targets Ubuntu 24.04 with X11 or Wayland. In the extracted directory, run

```sh
tar xzf rust-ring-linux-x64.tar.gz
sudo apt install libxkbcommon-x11-0 libegl1 libgl1 libgl1-mesa-dri ffmpeg libreoffice qpdf poppler-utils zip xdg-utils
./rust-ring
```

Image processing requires ImageMagick 7 with the `magick` command. File pickers require XDG Desktop Portal. On other distributions, build with `cargo build --release --locked` and run `./target/release/rust-ring`.

### macOS

Extract rust-ring-macos-arm64.zip. Double-click Install.command to copy the app to ~/Applications and launch it, or drag Rust Ring.app to Applications. Quit before replacing an older version. The local build uses an ad hoc signature without Apple notarization. If Gatekeeper blocks it, you can build from source.

Use `brew install imagemagick ffmpeg` for images and media. Install LibreOffice in /Applications for office documents. These tools are separate downloads. PDFKit, Vision and system commands work independently. macOS may request permission for screen capture, automation or keyboard control. Denying permission affects the corresponding command.

## Using Rust Ring on macOS

- Press ⌥⌘ and choose a sector. Click the center to dismiss the menu.
- Drag a file in Finder, press ⌥ and drop it on a sector. You can also use **Choose files…** in the menu bar or **Open With** in Finder.
- The lower-right progress panel tracks encoding position, pages or files. The ≈ symbol marks estimated remaining time based on average speed. When progress is unknown, the panel shows elapsed time.
- Check the size and choose **Preview** before saving. Copies appear beside the originals. Batches run sequentially. Check the order before joining files.
- **Undo file changes** reverses the last move, sort, rename or copy during the current session. Copies go to Trash. Empty folders created during sorting remain.
- The menu bar controls style, color, opacity, login launch and clipboard history. History is off by default. When enabled, it keeps up to 50 entries in memory, potentially including sensitive content. Pins expire on quit. Advance the queue manually. The shelf stores paths between launches.
- To uninstall, disable **Open at login**, quit and move Rust Ring to Trash.

## macOS features and limits

| Area | Details |
| --- | --- |
| Photos | Convert, compress JPEGs, resize, crop, edit backgrounds, create collages, apply effects, read QR codes and recognize text. Masking covers detected text and faces. Review the result before sharing. |
| Video and audio | Convert, trim, join, change speed, extract frames or audio and make GIFs. Joining requires compatible streams, equal frame dimensions and consistent audio presence. Target size guides bitrate and can vary. |
| PDF | Create from photos, merge, extract, reorder, rotate, number, compress, protect and export images or text. Searchability depends on PDFKit OCR. DOCX preserves extracted text without layout. PDF tables cannot be exported to Excel. Signing and markup open a copy in Preview. |
| Files | ZIP, AirDrop, shelf, sorting, moving, copying, renaming, Terminal, Finder and Quick Look. Uninstall checks selected directories by bundle ID. Review the list before deleting. Some files may remain. |
| System | Screenshots, color picker, dark mode, Mission Control, sound, screen lock, Music and Spotify. Focus hides other apps. Stay awake uses caffeinate and cannot keep a closed laptop awake. |

Keyboard cleaning lock, window blur, a floating lyrics player and a full graphical editor are unavailable. Commands depend on OS version, permissions, formats and codecs.

## Building and testing on macOS

Install Rust and Xcode Command Line Tools. From the project root, run

```sh
./build.sh
cargo test
python3 tests/media.py
swiftc native/Documents.swift tests/docs.swift -o target/docs && target/docs
"target/Rust Ring.app/Contents/MacOS/RustRing" --smoke
```

The build creates target/Rust Ring.app and target/Rust Ring.zip. Use `cargo run` to build and launch. Media tests use Python 3, ImageMagick and FFmpeg with temporary test files. To regenerate both GIFs, run `./tools/demo.sh` with Swift, Rust, FFmpeg and ImageMagick. The script renders the wheel without recording your desktop.
