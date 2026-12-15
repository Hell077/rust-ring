<img src="assets/icon.png" width="88" alt="Rust Ring">

# Rust Ring

[English](README.md) · [Русский](README.ru.md) · **Español**

Rust Ring es un menú radial gratuito para trabajar con archivos en **macOS, Windows y Linux**. Procesa los archivos en tu equipo y se distribuye con licencia MIT.

![Menús de herramientas y formatos de imagen en macOS](assets/demo.en.gif)

La demostración muestra la interfaz de macOS en inglés con movimientos programados del puntero. En Windows y Linux el menú aparece en una ventana independiente.

## Idioma

Al abrir Rust Ring por primera vez, se usa el idioma principal del sistema. La aplicación admite español, inglés y ruso, incluidas sus variantes regionales. Si el idioma no está disponible, se usa el inglés.

- **macOS** — pulsa el icono de Rust Ring en la barra de menús y elige **Ajustes → Idioma**.
- **Windows y Linux** — abre **Ajustes → Idioma** en la parte superior de la ventana.

Si el menú está en inglés, elige **Settings → Language → Español**. En ruso, elige **Настройки → Язык → Español**. El cambio es inmediato y se conserva al reiniciar. Selecciona **Idioma del sistema** para volver al modo automático. Los cuadros de diálogo del sistema y las herramientas externas pueden usar otro idioma.

## Versiones

| Función | macOS 14+ | Windows y Linux |
| --- | --- | --- |
| Menú | Barra de menús y anillo bajo el puntero | Ventana con anillo y panel de acciones |
| Entrada | Pulsa ⌥ al arrastrar o selecciona archivos desde el menú | Arrastra archivos, abre el selector o pasa rutas como argumentos |
| Fotos, multimedia y documentos | ImageMagick, FFmpeg y LibreOffice | Las mismas herramientas |
| PDF | PDFKit y Vision | qpdf y Poppler |
| Guardado | Vista previa y confirmación | Nombres únicos en la carpeta del primer archivo |
| Archivos | Estante, organización, traslado, copia y ZIP | Copia, duplicado, nombre, ruta y ZIP |
| Herramientas del sistema, historial del portapapeles, OCR y eliminación de fondos | Disponibles | No disponibles |

El núcleo usa Rust. La interfaz de macOS usa Swift y AppKit. Windows y Linux usan Rust y egui. No hay versiones móviles.

## Instalación

Cierra Rust Ring. El mismo comando instala o actualiza la versión estable para el usuario actual. El instalador verifica el SHA-256 del paquete con SHA256SUMS.

**macOS 14+ (Apple Silicon) / Linux x64**

```bash
curl -fsSL https://raw.githubusercontent.com/Hell077/rust-ring/main/install.sh | bash
```

**Windows x64 (PowerShell)**

```powershell
irm https://raw.githubusercontent.com/Hell077/rust-ring/main/install.ps1 | iex
```

Los comandos ejecutan código de este repositorio. Puedes revisar [install.sh](install.sh) e [install.ps1](install.ps1) antes de ejecutarlos. Abre ~/Applications/Rust Ring.app en macOS, el menú de aplicaciones o ~/.local/bin/rust-ring en Linux y el menú Inicio en Windows. Los conversores se instalan por separado.

Para instalar manualmente, descarga el paquete de tu sistema desde [GitHub Releases](https://github.com/Hell077/rust-ring/releases/latest). Cada envío a main publica una nueva versión cuando las tres plataformas superan las pruebas. Las solicitudes de incorporación solo ejecutan las pruebas.

### Windows x64

Ejecuta `rust-ring.exe`. Para convertir y comprimir archivos, instala FFmpeg con ffprobe, ImageMagick 7, qpdf, Poppler y 7-Zip. Comprueba que `ffmpeg`, `ffprobe`, `magick`, `qpdf`, `pdftotext`, `pdftoppm` y `7z` estén en PATH. Rust Ring busca LibreOffice en Program Files o en PATH. Reinicia la aplicación después de modificar PATH.

### Linux x64

La compilación está preparada para Ubuntu 24.04 con X11 o Wayland. Desde la carpeta descomprimida, ejecuta

```sh
tar xzf rust-ring-linux-x64.tar.gz
sudo apt install libxkbcommon-x11-0 libegl1 libgl1 libgl1-mesa-dri ffmpeg libreoffice qpdf poppler-utils zip xdg-utils
./rust-ring
```

Las fotos requieren ImageMagick 7 con el comando `magick`. El selector de archivos requiere XDG Desktop Portal. En otras distribuciones puedes compilar con `cargo build --release --locked` y ejecutar `./target/release/rust-ring`.

### macOS

Descomprime rust-ring-macos-arm64.zip. Haz doble clic en Install.command para copiar la aplicación a ~/Applications y abrirla, o arrastra Rust Ring.app a Aplicaciones. Cierra la versión anterior antes de sustituirla. La compilación local lleva una firma ad hoc sin certificación de Apple. Si Gatekeeper impide abrirla, puedes compilarla desde el código fuente.

Para fotos y multimedia ejecuta `brew install imagemagick ffmpeg`. Instala LibreOffice en /Applications para documentos de oficina. Estas herramientas se descargan por separado. PDFKit, Vision y los comandos del sistema funcionan sin ellas. macOS puede pedir permisos para capturas, automatización o control del teclado. Si los deniegas, la acción correspondiente puede fallar.

## Primeros pasos en macOS

- Pulsa ⌥⌘ y elige un sector. Haz clic en el centro para cerrar el menú.
- Arrastra un archivo en Finder, pulsa ⌥ y suéltalo sobre un sector. También puedes usar **Elegir archivos…** en la barra de menús o **Abrir con** en Finder.
- El indicador inferior derecho mide el progreso por posición de codificación, páginas o archivos. El símbolo ≈ indica el tiempo restante estimado según la velocidad media. Si no se puede medir, se muestra el tiempo transcurrido.
- Comprueba el tamaño y abre **Vista previa** antes de guardar. Las copias aparecen junto a los originales. Los lotes se procesan en orden. Comprueba el orden antes de unir archivos.
- **Deshacer cambios en archivos** revierte el último traslado, organización, cambio de nombre o copia de la sesión. Las copias van a la papelera. Las carpetas vacías creadas al organizar archivos se conservan.
- En la barra de menús puedes ajustar el estilo, el color, la opacidad, el inicio automático y el historial del portapapeles. El historial está desactivado inicialmente. Al activarlo guarda hasta 50 entradas en memoria, que pueden incluir datos confidenciales. Los elementos fijados se conservan hasta salir. La cola avanza manualmente. El estante guarda rutas entre sesiones.
- Para desinstalar, desactiva **Abrir al iniciar sesión**, cierra la aplicación y muévela a la papelera.

## Funciones y límites en macOS

| Área | Detalles |
| --- | --- |
| Fotos | Conversión, compresión JPEG, tamaño, recorte, fondos, collages, efectos, QR y OCR. La máscara cubre el texto y las caras detectadas. Revisa el resultado antes de compartirlo. |
| Vídeo y audio | Conversión, recorte, unión, velocidad, extracción de fotogramas y audio, y GIF. Para unir clips, sus formatos y dimensiones deben ser compatibles y todos deben tener audio o ninguno. El tamaño objetivo orienta la tasa de bits y puede variar. |
| PDF | Creación desde fotos, unión, extracción, reordenación, giro, numeración, compresión, contraseña y exportación de imágenes o texto. La búsqueda depende del OCR de PDFKit. DOCX conserva el texto sin el diseño original. No se exportan tablas PDF a Excel. Para firmar o anotar se abre una copia en Vista Previa. |
| Archivos | ZIP, AirDrop, estante, organización, traslado, copia, cambio de nombre, Terminal, Finder y Vista Rápida. El desinstalador revisa algunas carpetas según el identificador de la aplicación. Revisa la lista antes de eliminarla. Pueden quedar archivos. |
| Sistema | Capturas, cuentagotas, modo oscuro, Mission Control, sonido, bloqueo, Música y Spotify. Concentración oculta otras aplicaciones. No suspender usa caffeinate y no evita la suspensión al cerrar la tapa. |

No se incluyen bloqueo del teclado para limpieza, desenfoque de ventanas, reproductor flotante con letras ni editor gráfico completo. Las acciones dependen de la versión del sistema, los permisos, los formatos y los códecs.

## Compilación y pruebas en macOS

Instala Rust y Xcode Command Line Tools. Desde la raíz del proyecto ejecuta

```sh
./build.sh
cargo test
python3 tests/media.py
swiftc native/Documents.swift tests/docs.swift -o target/docs && target/docs
"target/Rust Ring.app/Contents/MacOS/RustRing" --smoke
```

La compilación genera target/Rust Ring.app y target/Rust Ring.zip. Usa `cargo run` para compilar y abrir la aplicación. Las pruebas multimedia usan Python 3, ImageMagick y FFmpeg con archivos temporales. Para regenerar ambos GIF ejecuta `./tools/demo.sh` con Swift, Rust, FFmpeg e ImageMagick. El script dibuja el menú sin grabar el escritorio.
