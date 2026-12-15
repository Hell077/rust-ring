let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let wheel = Wheel(frame: NSRect(x: 0, y: 0, width: 360, height: 360))
let host = NSWindow(
  contentRect: wheel.bounds, styleMask: .borderless, backing: .buffered, defer: false)
host.isOpaque = false
host.backgroundColor = .clear
host.contentView = wheel
let english = RingLanguage.code == "en"
precondition(!english || tr("Формат") == "Format", "English menu translations missing")
let heading = english ? "File menu" : "Меню файла"
let fileHint = english ? "Drag a photo and press ⌥" : "Перетащите фото и нажмите ⌥"
let shortcut = english ? "Press ⌥ + ⌘" : "Нажмите ⌥ + ⌘"
let lime = accents[0]
let cursor = NSCursor.arrow.image
func text(_ s: String, _ y: CGFloat, _ size: CGFloat, _ color: NSColor, _ bold: Bool = false) {
  (s as NSString).draw(
    at: NSPoint(x: 42, y: y),
    withAttributes: [
      .foregroundColor: color,
      .font: NSFont.systemFont(ofSize: size, weight: bold ? .bold : .medium),
    ])
}
for n in 0..<105 {
  let file = n >= 45
  let lines = try call(engine.path, file ? ["menu", "forest.png"] : ["menu"]).components(
    separatedBy: "\n")
  wheel.title = lines[0]
  wheel.detail = file ? "forest.png" : "Rust Ring"
  wheel.rows = lines.dropFirst().map { $0.components(separatedBy: "|") }
  let t = CGFloat(file ? n - 45 : n)
  let angle = CGFloat.pi / 2 - (file ? max(0, 1 - min(1, t / 30)) : min(3, t / 10)) * wheel.step
  let point = wheel.point(angle, min(124, t * 11))
  wheel.hover = wheel.hit(point)
  wheel.needsDisplay = true
  let frame = render(CGSize(width: 760, height: 420)) {
    NSGradient(
      starting: NSColor(white: 0.075, alpha: 1),
      ending: NSColor(red: 0.17, green: 0.22, blue: 0.21, alpha: 1))!.draw(
        in: NSRect(x: 0, y: 0, width: 760, height: 420), angle: 0)
    text("RUST RING     /     macOS", 324, 13, lime, true)
    text(file ? heading : tr("Инструменты"), 226, 32, .white, true)
    text(file ? fileHint : shortcut, 194, 16, .lightGray)
    if wheel.hover >= 0 {
      text(tr(wheel.rows[wheel.hover][0]), 119, 21, lime, true)
      if file && wheel.hover == 0 { text("JPG    PNG    HEIC    WEBP", 93, 14, .white) }
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current!.cgContext.translateBy(x: 370, y: 30)
    wheel.draw(wheel.bounds)
    NSGraphicsContext.restoreGraphicsState()
    cursor.draw(in: NSRect(x: 370 + point.x - 4, y: 30 + point.y - 26, width: 30, height: 30))
  }
  try saveImage(frame, URL(fileURLWithPath: String(format: "target/demo/%03d.png", n)))
}
