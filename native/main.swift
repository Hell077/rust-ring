import Cocoa
import ServiceManagement

let fm = FileManager.default
let defaults = UserDefaults.standard
let engine = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent(
  "rust-ring")
@discardableResult func call(_ path: String, _ args: [String], progress: ((Double) -> Void)? = nil)
  throws -> String
{
  let p = Process()
  let pipe = Pipe()
  p.executableURL = URL(fileURLWithPath: path)
  p.arguments = args
  p.environment = ProcessInfo.processInfo.environment.merging([
    "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
  ]) { _, new in new }
  p.standardOutput = pipe
  p.standardError = pipe
  if progress != nil { p.environment?["RING_PROGRESS"] = "1" }
  try p.run()
  var data = Data()
  if let progress = progress {
    var seconds = 0.0
    var log = ""
    while true {
      let chunk = pipe.fileHandleForReading.availableData
      if chunk.isEmpty { break }
      data.append(chunk)
      while let end = data.firstIndex(of: 10) {
        let line = String(decoding: data[..<end], as: UTF8.self)
        data.removeSubrange(...end)
        if !line.contains("=") || line.hasPrefix("Error:") {
          log = String((log + line + "\n").suffix(1000))
        }
        if line.hasPrefix("ring_seconds=") { seconds = Double(line.dropFirst(13)) ?? 0 }
        if line.hasPrefix("out_time_us="), seconds > 0, let us = Double(line.dropFirst(12)),
          us.isFinite
        {
          progress(min(0.995, us / 1_000_000 / seconds))
        }
      }
    }
    data = Data(log.utf8) + data
  } else {
    data = pipe.fileHandleForReading.readDataToEndOfFile()
  }
  p.waitUntilExit()
  let s = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
  if p.terminationStatus != 0 {
    let message =
      s.hasPrefix("Error: \"") && s.hasSuffix("\"") ? String(s.dropFirst(8).dropLast()) : s
    throw Failure(message.isEmpty ? "Команда не выполнена" : String(message.suffix(700)))
  }
  return s
}
func alert(_ title: String, _ note: String = "", _ buttons: [String] = ["OK"]) -> Int {
  NSApp.activate(ignoringOtherApps: true)
  let box = NSAlert()
  box.messageText = tr(title)
  box.informativeText = tr(note)
  for b in buttons { box.addButton(withTitle: tr(b)) }
  return box.runModal().rawValue - 1000
}
func input(_ title: String, _ value: String = "", secret: Bool = false) -> String? {
  NSApp.activate(ignoringOtherApps: true)
  let box = NSAlert()
  box.messageText = tr(title)
  let field: NSTextField = secret ? NSSecureTextField() : NSTextField()
  field.frame = NSRect(x: 0, y: 0, width: 320, height: 26)
  field.stringValue = value
  box.accessoryView = field
  box.addButton(withTitle: tr("Продолжить"))
  box.addButton(withTitle: tr("Отмена"))
  box.window.initialFirstResponder = field
  return box.runModal() == .alertFirstButtonReturn ? field.stringValue : nil
}
func choose(_ folders: Bool = false) -> [URL] {
  NSApp.activate(ignoringOtherApps: true)
  let p = NSOpenPanel()
  p.canChooseDirectories = true
  p.canChooseFiles = !folders
  p.allowsMultipleSelection = !folders
  return p.runModal() == .OK ? p.urls : []
}
func unique(_ url: URL) -> URL {
  var next = url
  var n = 2
  let suffix = url.pathExtension.isEmpty ? "" : "." + url.pathExtension
  while fm.fileExists(atPath: next.path) {
    next = url.deletingPathExtension()
    next = next.deletingLastPathComponent().appendingPathComponent(
      next.lastPathComponent + " \(n)" + suffix)
    n += 1
  }
  return next
}
func copyText(_ s: String) {
  let b = NSPasteboard.general
  b.clearContents()
  b.setString(s, forType: .string)
}
func urls(_ pb: NSPasteboard) -> [URL] {
  pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
}
final class Action: NSMenuItem {
  var beforeAction: (() -> Void)?
  let block: () -> Void
  init(_ text: String, _ f: @escaping () -> Void) {
    block = f
    super.init(title: tr(text), action: #selector(runAction), keyEquivalent: "")
    target = self
  }
  required init(coder: NSCoder) { fatalError() }
  @objc func runAction() {
    beforeAction?()
    block()
  }
}
let accents: [NSColor] = [
  NSColor(red: 0.72, green: 0.97, blue: 0.53, alpha: 1), .systemOrange, .systemCyan, .white,
  .systemPink,
]
let styles = ["Кольцо", "Орбиты", "Плитки", "Капсулы", "Значки"]
let icons = [
  "Формат": "photo", "Размер": "arrow.up.left.and.arrow.down.right", "Кадр": "crop",
  "Фон": "person.crop.square", "Разметка": "pencil.tip", "Собрать": "square.grid.2x2",
  "Эффекты": "wand.and.stars", "Файл": "folder", "Буфер": "doc.on.clipboard", "Снимок": "camera",
  "Бодрствовать": "cup.and.saucer", "Система": "switch.2", "Музыка": "music.note", "Полка": "tray",
  "Открыть": "plus", "Разобрать папку": "folder.badge.gearshape", "Видео": "film",
  "Аудио": "waveform", "Монтаж": "scissors", "Скорость": "speedometer",
  "Сжатие": "arrow.down.right.and.arrow.up.left", "Звук": "speaker.wave.2",
  "Страницы": "doc.on.doc", "Экспорт": "square.and.arrow.up", "Защита": "lock",
  "Подписать": "signature", "Сжать PDF": "arrow.down.doc", "Документ": "doc", "Удаление": "trash",
]
// A global mouse monitor cannot consume clicks sent to another application.
// Keep a hit-testable panel below the wheel on each display until mouse-up.
final class MenuShield: NSPanel {
  var dismiss: (() -> Void)?
  init(screen: NSScreen) {
    super.init(
      contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue - 1)
    animationBehavior = .none
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    hidesOnDeactivate = false
    hasShadow = false
    ignoresMouseEvents = false
    isOpaque = false
    // A completely clear surface lets the window server pass clicks through.
    backgroundColor = NSColor.black.withAlphaComponent(0.025)
    setFrame(screen.frame, display: false)
  }
  override func sendEvent(_ event: NSEvent) {
    switch event.type {
    case .leftMouseUp, .rightMouseUp, .otherMouseUp: dismiss?()
    case .leftMouseDown, .rightMouseDown, .otherMouseDown,
      .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .scrollWheel:
      break
    default: super.sendEvent(event)
    }
  }
}
final class Wheel: NSView {
  var rows = [[String]](), title = "", detail = "", hover = -1
  var callback: ((Int) -> Void)?
  var radius: CGFloat { bounds.width / 2 }
  var center: NSPoint { NSPoint(x: radius, y: radius) }
  var step: CGFloat { 2 * .pi / CGFloat(max(3, rows.count)) }
  var style: Int { defaults.integer(forKey: "style") }
  func point(_ angle: CGFloat, _ r: CGFloat) -> CGPoint {
    CGPoint(x: radius + cos(angle) * r, y: radius + sin(angle) * r)
  }
  func hit(_ p: NSPoint) -> Int {
    let x = p.x - radius
    let y = p.y - radius
    let r = hypot(x, y)
    if r < 68 || r > radius - 5 { return -1 }
    let n =
      Int(round((.pi / 2 - atan2(y, x)) / step) + CGFloat(max(3, rows.count))) % max(3, rows.count)
    return n < rows.count ? n : -1
  }
  func track() {
    guard let w = window else { return }
    let n = hit(w.mouseLocationOutsideOfEventStream)
    if n != hover {
      hover = n
      needsDisplay = true
    }
  }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func mouseDown(with event: NSEvent) {}
  override func mouseUp(with event: NSEvent) {
    callback?(hit(convert(event.locationInWindow, from: nil)))
  }
  override func rightMouseDown(with event: NSEvent) {}
  override func rightMouseUp(with event: NSEvent) { callback?(-1) }
  override func otherMouseDown(with event: NSEvent) {}
  override func otherMouseUp(with event: NSEvent) { callback?(-1) }
  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }
  override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
    track()
    return .copy
  }
  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    let n = hit(sender.draggingLocation)
    DispatchQueue.main.async { self.callback?(n) }
    return true
  }
  override func draw(_ dirtyRect: NSRect) {
    let accent = accents[defaults.integer(forKey: "accent")]
    let base = NSColor(
      white: 0.085, alpha: [0.94, 0.76, 1.0][defaults.integer(forKey: "material")])
    func label(_ text: String, _ p: NSPoint, _ size: CGFloat, _ color: NSColor, _ width: CGFloat) {
      let para = NSMutableParagraphStyle()
      para.alignment = .center
      para.lineBreakMode = .byTruncatingTail
      (text as NSString).draw(
        in: NSRect(x: p.x - width / 2, y: p.y - size * 0.8, width: width, height: size * 1.55),
        withAttributes: [
          .font: NSFont.systemFont(ofSize: size, weight: .semibold), .foregroundColor: color,
          .paragraphStyle: para,
        ])
    }
    let hub = NSBezierPath(ovalIn: bounds.insetBy(dx: radius - 62, dy: radius - 62))
    base.setFill()
    hub.fill()
    NSColor.white.withAlphaComponent(0.2).setStroke()
    hub.stroke()
    label(
      tr(hover < 0 ? title : rows[hover][0]), NSPoint(x: radius, y: radius + 10), 13, accent, 114)
    label(
      hover < 0 ? detail : tr("Выбрать"), NSPoint(x: radius, y: radius - 10), 11, .lightGray, 108)
    for (i, row) in rows.enumerated() {
      let angle = CGFloat.pi / 2 - CGFloat(i) * step
      let pos = point(angle, 124)
      let shape = NSBezierPath()
      if style == 0 {
        let d = angle * 180 / .pi
        let h = step * 90 / .pi - 1
        shape.appendArc(withCenter: center, radius: 175, startAngle: d - h, endAngle: d + h)
        shape.appendArc(
          withCenter: center, radius: 69, startAngle: d + h, endAngle: d - h, clockwise: true)
        shape.close()
      } else {
        let width: CGFloat = style == 4 ? 54 : 90
        let height: CGFloat = [90, 90, 72, 58, 54][style]
        shape.appendRoundedRect(
          NSRect(x: pos.x - width / 2, y: pos.y - height / 2, width: width, height: height),
          xRadius: style == 2 ? 15 : height / 2, yRadius: style == 2 ? 15 : height / 2)
      }
      let active = i == hover
      (active ? accent : base).setFill()
      shape.fill()
      NSColor.white.withAlphaComponent(0.16).setStroke()
      shape.stroke()
      let ink: NSColor = active ? .black : .white
      if let icon = NSImage(
        systemSymbolName: icons[row[0]] ?? "circle", accessibilityDescription: nil)
      {
        let config = NSImage.SymbolConfiguration(paletteColors: [ink])
        let im = icon.withSymbolConfiguration(config) ?? icon
        let scale = 22 / max(im.size.width, im.size.height)
        let w = im.size.width * scale
        let h = im.size.height * scale
        im.draw(
          in: NSRect(x: pos.x - w / 2, y: pos.y - h / 2 + (style == 4 ? 0 : 9), width: w, height: h)
        )
      }
      if style != 4 {
        label(tr(row[0]), NSPoint(x: pos.x, y: pos.y - 15), tr(row[0]).count > 10 ? 9 : 11, ink, 87)
      }
    }
  }
}
final class App: NSObject, NSApplicationDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let wheel = Wheel(frame: NSRect(x: 0, y: 0, width: 360, height: 360))
  lazy var panel = NSPanel(
    contentRect: wheel.bounds, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: false)
  var files = [URL](), previous = false, dragging = false, busy = false
  var history = [Clip](), queue = [Clip](), last = NSPasteboard.general.changeCount
  var awake: Process?, shelf: NSPanel?, undo = [(URL, URL?)]()
  var front: NSRunningApplication?
  private(set) var shields = [MenuShield]()
  private var presentation = 0
  private weak var trackingMenu: NSMenu?
  private func coverDisplays() {
    guard shields.isEmpty else { return }
    shields = NSScreen.screens.map { screen in
      let shield = MenuShield(screen: screen)
      shield.dismiss = { [weak self] in self?.dismissMenu() }
      shield.orderFrontRegardless()
      return shield
    }
  }
  @objc func dismissMenu() {
    presentation += 1
    dragging = false
    trackingMenu?.cancelTracking()
    trackingMenu = nil
    panel.orderOut(nil)
    for shield in shields {
      shield.ignoresMouseEvents = true
      shield.orderOut(nil)
    }
    shields.removeAll()
  }
  func popup(_ menu: NSMenu) {
    coverDisplays()
    trackingMenu = menu
    // Release the shields before opening a file picker, alert or another menu.
    func prepare(_ menu: NSMenu) {
      for item in menu.items {
        if let child = item.submenu { prepare(child) }
        (item as? Action)?.beforeAction = { [weak self] in
          self?.trackingMenu = nil
          self?.dismissMenu()
        }
      }
    }
    prepare(menu)
    let token = presentation
    menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    if token == presentation {
      trackingMenu = nil
      // A native menu can cancel on mouse-down. Keep its backdrop until release.
      if NSEvent.pressedMouseButtons == 0 { dismissMenu() }
    }
  }
  var shelfFiles: [URL] {
    get { (defaults.stringArray(forKey: "shelf") ?? []).map { URL(fileURLWithPath: $0) } }
    set { defaults.set(newValue.map { $0.path }, forKey: "shelf") }
  }
  func applicationDidFinishLaunching(_ notification: Notification) {
    item.button?.image = NSImage(
      systemSymbolName: "circle.hexagongrid", accessibilityDescription: "Rust Ring")
    item.button?.toolTip = "Rust Ring · ⌥⌘"
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.level = .popUpMenu
    panel.animationBehavior = .none
    panel.hidesOnDeactivate = false
    panel.ignoresMouseEvents = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    panel.contentView = wheel
    wheel.registerForDraggedTypes([.fileURL])
    wheel.callback = { [weak self] n in self?.select(n) }
    NotificationCenter.default.addObserver(
      self, selector: #selector(screenChanged(_:)),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(screenChanged(_:)),
      name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    menu()
    Timer.scheduledTimer(withTimeInterval: 0.045, repeats: true) { [weak self] _ in self?.tick() }
    if CommandLine.arguments.contains("--smoke") {
      show([])
      if let path = ProcessInfo.processInfo.environment["RING_PREVIEW"],
        let rep = wheel.bitmapImageRepForCachingDisplay(in: wheel.bounds)
      {
        wheel.cacheDisplay(in: wheel.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { NSApp.terminate(nil) }
    }
  }
  func application(_ sender: NSApplication, open urls: [URL]) { show(urls) }
  @objc func screenChanged(_ notification: Notification) {
    if !shields.isEmpty { dismissMenu() }
  }
  func applicationWillTerminate(_ notification: Notification) {
    dismissMenu()
    if awake?.isRunning == true { awake?.terminate() }
  }
  func tick() {
    if !shields.isEmpty && !panel.isVisible && trackingMenu == nil
      && NSEvent.pressedMouseButtons == 0
    {
      dismissMenu()
    }
    if panel.isVisible {
      wheel.track()
      if CGEventSource.keyState(.combinedSessionState, key: 53) { dismissMenu() }
      if dragging && NSEvent.pressedMouseButtons & 1 == 0 {
        dragging = false
        let token = presentation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
          if token == self.presentation && self.panel.isVisible { self.dismissMenu() }
        }
      }
    }
    let flags = NSEvent.modifierFlags
    let drag = NSEvent.pressedMouseButtons & 1 == 1
    let hot = flags.contains(.option) && (drag || flags.contains(.command))
    if hot && !previous && !busy && shields.isEmpty {
      let f = drag ? urls(NSPasteboard(name: .drag)) : []
      if drag && f.isEmpty { return }
      show(f, drag)
    }
    previous = hot
    let pb = NSPasteboard.general
    if defaults.bool(forKey: "history"), last != pb.changeCount {
      last = pb.changeCount
      if pb.types?.contains(where: {
        $0.rawValue.contains("concealed") || $0.rawValue.contains("transient")
      }) == true {
        return
      }
      collect(pb)
    }
  }
  func show(_ f: [URL], _ drag: Bool = false) {
    guard !busy else { return }
    front = NSWorkspace.shared.frontmostApplication
    do {
      let lines = try call(engine.path, ["menu"] + f.map { $0.path }).components(separatedBy: "\n")
      files = f
      dragging = drag
      wheel.title = lines[0]
      wheel.detail =
        f.isEmpty
        ? "Rust Ring" : f.count > 1 ? tr("Файлов") + ": \(f.count)" : f[0].lastPathComponent
      wheel.rows = lines.dropFirst().map { $0.components(separatedBy: "|") }
      wheel.hover = -1
      wheel.needsDisplay = true
      let p = NSEvent.mouseLocation
      let b = (NSScreen.screens.first { $0.frame.contains(p) } ?? NSScreen.main!).visibleFrame
      panel.setFrameOrigin(
        NSPoint(
          x: min(max(b.minX, p.x - 180), b.maxX - 360), y: min(max(b.minY, p.y - 180), b.maxY - 360)
        ))
      presentation += 1
      coverDisplays()
      panel.orderFrontRegardless()
    } catch { _ = alert(error.localizedDescription) }
  }
  func select(_ n: Int) {
    panel.orderOut(nil)
    dragging = false
    guard wheel.rows.indices.contains(n) else {
      dismissMenu()
      return
    }
    let row = wheel.rows[n]
    let f = files
    if row.count == 1 {
      if row[0] != "Буфер" { dismissMenu() }
      perform(row[0], f)
      return
    }
    let m = NSMenu()
    for s in row.dropFirst() { m.addItem(Action(s) { self.perform(s, f) }) }
    popup(m)
  }
  func menu() {
    let m = NSMenu()
    m.addItem(Action("Инструменты   ⌥⌘") { self.show([]) })
    m.addItem(Action("Выбрать файлы…") { self.perform("Открыть", []) })
    m.addItem(Action("Полка") { self.perform("Полка", []) })
    m.addItem(Action("Отменить изменения файлов") { self.rollback() })
    m.addItem(.separator())
    let settings = NSMenu()
    let languages = NSMenu()
    for (code, label) in RingLanguage.choices {
      let entry = Action(label) {
        defaults.set(code, forKey: "language")
        self.wheel.needsDisplay = true
        if self.shelf?.isVisible == true { self.showShelf() }
        self.menu()
      }
      if code == RingLanguage.choice { entry.state = .on }
      languages.addItem(entry)
    }
    settings.addItem(withTitle: tr("Язык"), action: nil, keyEquivalent: "").submenu = languages
    m.addItem(withTitle: tr("Настройки"), action: nil, keyEquivalent: "").submenu = settings
    for (key, name, choices) in [
      ("style", "Вид", styles), ("accent", "Цвет", ["Лайм", "Янтарь", "Лёд", "Белый", "Розовый"]),
      ("material", "Плотность", ["Матовая", "Прозрачная", "Сплошная"]),
    ] {
      let sub = NSMenu()
      for (i, label) in choices.enumerated() {
        let op = Action(label) {
          defaults.set(i, forKey: key)
          self.menu()
        }
        if defaults.integer(forKey: key) == i { op.state = .on }
        sub.addItem(op)
      }
      m.addItem(withTitle: tr(name), action: nil, keyEquivalent: "").submenu = sub
    }
    let hist = Action("История буфера в памяти") {
      self.last = NSPasteboard.general.changeCount
      defaults.set(!defaults.bool(forKey: "history"), forKey: "history")
      self.menu()
    }
    hist.state = defaults.bool(forKey: "history") ? .on : .off
    m.addItem(hist)
    let login = Action("Запуск при входе") {
      do {
        if SMAppService.mainApp.status == .enabled {
          try SMAppService.mainApp.unregister()
        } else {
          try SMAppService.mainApp.register()
        }
        self.menu()
      } catch { _ = alert(error.localizedDescription) }
    }
    login.state = SMAppService.mainApp.status == .enabled ? .on : .off
    m.addItem(login)
    m.addItem(.separator())
    m.addItem(Action("Выйти") { NSApp.terminate(nil) })
    item.menu = m
  }
  func perform(_ a: String, _ f: [URL]) {
    do {
      let ws = NSWorkspace.shared
      let scripts = [
        "Тёмная тема":
          "tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode",
        "Без звука Mac": "set volume output muted (not (output muted of (get volume settings)))",
        "Эмодзи":
          "tell application \"System Events\" to keystroke space using {control down, command down}",
        "Блокировка":
          "tell application \"System Events\" to keystroke \"q\" using {control down, command down}",
        "Воспроизведение": "tell application \"Music\" to playpause",
        "Далее": "tell application \"Music\" to next track",
        "Назад": "tell application \"Music\" to previous track",
        "Spotify ▶": "tell application \"Spotify\" to playpause",
        "Spotify →": "tell application \"Spotify\" to next track",
        "Spotify ←": "tell application \"Spotify\" to previous track",
      ]
      if let s = scripts[a] {
        try call("/usr/bin/osascript", ["-e", s])
        return
      }
      switch a {
      case "Открыть":
        let list = choose()
        if !list.isEmpty { show(list) }
      case "Буфер": clipboardMenu()
      case "Область", "Окно", "Весь экран", "Панель снимка":
        let flag = ["Область": "-is", "Окно": "-iw", "Весь экран": "-x", "Панель снимка": "-iU"][a]!
        let dest = unique(fm.homeDirectoryForCurrentUser.appendingPathComponent("Desktop/Ring.png"))
        _ = try? call("/usr/sbin/screencapture", [flag, dest.path])
      case "1 час", "3 часа", "8 часов", "Без срока", "Остановить":
        if awake?.isRunning == true { awake?.terminate() }
        item.button?.title = ""
        if a != "Остановить" {
          let p = Process()
          p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
          p.arguments =
            ["-di", "-w", String(ProcessInfo.processInfo.processIdentifier)]
            + (a == "Без срока" ? [] : ["-t", String(Int(String(a.prefix(1)))! * 3600)])
          p.terminationHandler = { proc in
            DispatchQueue.main.async { if self.awake === proc { self.item.button?.title = "" } }
          }
          try p.run()
          awake = p
          item.button?.title = " ☕"
        }
      case "Пипетка":
        NSColorSampler().show { c in
          if let rgb = c?.usingColorSpace(.sRGB) {
            copyText(
              String(
                format: "#%02X%02X%02X", Int(rgb.redComponent * 255), Int(rgb.greenComponent * 255),
                Int(rgb.blueComponent * 255)))
          }
        }
      case "Mission Control": try call("/usr/bin/open", ["-a", "Mission Control"])
      case "Фокус":
        if let app = front {
          app.activate(options: [])
          for other in ws.runningApplications
          where other != app && other.activationPolicy == .regular { other.hide() }
        }
      case "Полка":
        shelfFiles = Array(NSOrderedSet(array: shelfFiles + f)) as? [URL] ?? f
        showShelf()
      case "В Finder": ws.activateFileViewerSelecting(f)
      case "Путь": copyText(f.map { $0.path }.joined(separator: "\n"))
      case "Имя": copyText(f.map { $0.lastPathComponent }.joined(separator: "\n"))
      case "Просмотр": try call("/usr/bin/qlmanage", ["-p"] + f.map { $0.path })
      case "Сведения":
        _ = alert(
          f[0].lastPathComponent,
          try call("/usr/bin/stat", ["-f", "%N · %z " + tr("байт") + " · %Sm"] + f.map { $0.path }))
      case "Терминал":
        try call(
          "/usr/bin/open",
          [
            "-a", "Terminal",
            f[0].hasDirectoryPath ? f[0].path : f[0].deletingLastPathComponent().path,
          ])
      case "AirDrop": NSSharingService(named: .sendViaAirDrop)?.perform(withItems: f)
      case "Подписать":
        let u = unique(
          f[0].deletingLastPathComponent().appendingPathComponent("Ring " + f[0].lastPathComponent))
        try fm.copyItem(at: f[0], to: u)
        try call("/usr/bin/open", ["-a", "Preview", u.path])
      case "Удаление":
        guard let id = Bundle(url: f[0])?.bundleIdentifier, !id.isEmpty, !id.contains("/"),
          id != ".", id != ".."
        else { throw Failure("Нет идентификатора приложения") }
        let extras = [
          "Caches/" + id, "Preferences/" + id + ".plist", "Application Support/" + id, "Logs/" + id,
          "Containers/" + id, "Saved Application State/" + id + ".savedState",
        ].map { fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/" + $0) }.filter {
          fm.fileExists(atPath: $0.path)
        }
        let result = alert(
          "Переместить в Корзину?", ([f[0]] + extras).map { $0.path }.joined(separator: "\n"),
          ["Отмена", "Только приложение", "Всё из списка"])
        if result == 1 || result == 2 {
          for u in result == 1 ? [f[0]] : [f[0]] + extras {
            try fm.trashItem(at: u, resultingItemURL: nil)
          }
        }
      case "Разобрать папку", "Копировать в", "Переместить в", "Дубликат", "Переименовать":
        try manage(a, f)
      default: try convert(a, f)
      }
    } catch { _ = alert("Rust Ring", error.localizedDescription) }
  }
  func showShelf() {
    shelf?.orderOut(nil)
    let p = NSPanel(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 320),
      styleMask: [.titled, .closable, .resizable, .utilityWindow], backing: .buffered, defer: false)
    p.title = tr("Полка") + " · Rust Ring"
    p.level = .floating
    p.hidesOnDeactivate = false
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    let scroll = NSScrollView(frame: p.contentView!.bounds)
    scroll.autoresizingMask = [.width, .height]
    scroll.hasVerticalScroller = true
    let stack = NSStackView()
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 8
    stack.edgeInsets = NSEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
    for u in shelfFiles {
      let line = NSPathControl(frame: NSRect(x: 0, y: 0, width: 280, height: 28))
      line.url = u
      line.target = self
      line.doubleAction = #selector(openPath(_:))
      line.widthAnchor.constraint(equalToConstant: 280).isActive = true
      stack.addArrangedSubview(line)
    }
    for (name, action) in [("Добавить…", #selector(addShelf)), ("Очистить", #selector(clearShelf))]
    { stack.addArrangedSubview(NSButton(title: tr(name), target: self, action: action)) }
    stack.setFrameSize(stack.fittingSize)
    scroll.documentView = stack
    p.contentView?.addSubview(scroll)
    p.center()
    p.orderFrontRegardless()
    shelf = p
  }
  @objc func openPath(_ path: NSPathControl) { if let u = path.url { NSWorkspace.shared.open(u) } }
  @objc func addShelf() { perform("Полка", choose()) }
  @objc func clearShelf() {
    shelfFiles = []
    showShelf()
  }
  func manage(_ a: String, _ f: [URL]) throws {
    var plan = [(URL, URL)]()
    if a == "Разобрать папку" {
      guard let dir = f.first ?? choose(true).first else { return }
      let list = try fm.contentsOfDirectory(
        at: dir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
      ).filter { !$0.hasDirectoryPath }
      let types = try call(engine.path, ["classify"] + list.map { $0.path }).components(
        separatedBy: "\n")
      guard types.count == list.count else { throw Failure("Нет файлов для сортировки") }
      for (index, u) in list.enumerated() {
        let type = tr(types[index])
        let folder = dir.appendingPathComponent(type)
        if (try? folder.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true {
          throw Failure(tr("Ссылка") + ": " + folder.path)
        }
        plan.append((u, folder.appendingPathComponent(u.lastPathComponent)))
      }
      guard !plan.isEmpty,
        alert(
          tr("Разобрать файлы (%@)?").replacingOccurrences(of: "%@", with: String(plan.count)),
          plan.prefix(12).map {
            $0.0.lastPathComponent + " → " + $0.1.deletingLastPathComponent().lastPathComponent
          }.joined(separator: "\n"), ["Разобрать", "Отмена"]) == 0
      else { return }
    } else if a == "Переименовать" {
      guard let name = input("Имя файла", f[0].lastPathComponent), !name.isEmpty,
        !name.contains("/"), name != ".", name != ".."
      else { return }
      if name == f[0].lastPathComponent { return }
      plan = [(f[0], f[0].deletingLastPathComponent().appendingPathComponent(name))]
    } else {
      let dir = a == "Дубликат" ? nil : choose(true).first
      if a != "Дубликат" && dir == nil { return }
      plan = f.map {
        ($0, (dir ?? $0.deletingLastPathComponent()).appendingPathComponent($0.lastPathComponent))
      }
    }
    undo = []
    for (source, target) in plan {
      let dest = unique(target)
      if source.hasDirectoryPath
        && dest.resolvingSymlinksInPath().path.hasPrefix(
          source.resolvingSymlinksInPath().path + "/")
      {
        throw Failure("Нельзя вложить папку в себя")
      }
      try fm.createDirectory(
        at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
      if a == "Копировать в" || a == "Дубликат" {
        try fm.copyItem(at: source, to: dest)
        undo.append((dest, nil))
      } else {
        try fm.moveItem(at: source, to: dest)
        undo.append((dest, source))
      }
    }
    if alert(tr("Готово") + " · \(undo.count)", "", ["OK", "Отменить изменения"]) == 1 {
      rollback()
    }
  }
  func rollback() {
    if undo.isEmpty {
      _ = alert("Нет изменений для отмены")
      return
    }
    do {
      while let (u, old) = undo.last {
        if let old = old {
          try fm.moveItem(at: u, to: old)
        } else {
          try fm.trashItem(at: u, resultingItemURL: nil)
        }
        undo.removeLast()
      }
    } catch { _ = alert(error.localizedDescription) }
  }
  func convert(_ a: String, _ f: [URL]) throws {
    guard !f.isEmpty, !busy else { return }
    let prompts = [
      "Ширина": "1200", "Высота": "800", "Масштаб": "50", "Сжать JPG": "75",
      "Обрезать": "800x600+0+0", "Цвет фона": "ffffff", "Кадр в PNG": "0",
      "Обрезать видео": "640:480:0:0", "Фрагмент": "0 10", "Разделить": "10", "Лимит МБ": "10",
      "Выбрать страницы": "1", "Пароль PDF": "", "Снять пароль": "",
    ]
    let hints = [
      "Фрагмент": "Начало и длительность в секундах", "Разделить": "Длина части в секундах",
      "Кадр в PNG": "Время в секундах", "Выбрать страницы": "Номера через запятую в нужном порядке",
      "Сжать JPG": "Качество JPEG, 1–100", "Цвет фона": "Цвет HEX без #",
      "Обрезать видео": "Ширина:высота:x:y", "Масштаб": "Масштаб, %",
    ]
    var value = ""
    if let start = prompts[a] {
      guard let s = input(hints[a] ?? a, start, secret: start.isEmpty), !s.isEmpty else { return }
      value = s
    }
    let group = [
      "Объединить PDF", "Создать PDF", "Коллаж", "Вертикально", "Горизонтально", "Соединить", "ZIP",
    ].contains(a)
    if group && f.count > 1
      && alert(a, f.map { $0.lastPathComponent }.joined(separator: "\n"), ["Продолжить", "Отмена"])
        != 0
    {
      return
    }
    let display = OperationProgress(a)
    let param = value
    busy = true
    item.button?.title = " …"
    DispatchQueue.global(qos: .userInitiated).async {
      var results = [(URL, URL)]()
      let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      do {
        let batches = group ? [f] : f.map({ [$0] })
        for (index, batch) in batches.enumerated() {
          let name =
            batch.count > 1 ? tr("Файлов") + ": \(batch.count)" : batch[0].lastPathComponent
          let report: (Double) -> Void = { display.update(name, index, batches.count, $0) }
          report(0)
          let dir = root.appendingPathComponent(UUID().uuidString)
          try fm.createDirectory(at: dir, withIntermediateDirectories: true)
          if nativeActions.contains(a) {
            try document(a, param, batch, dir, progress: report)
          } else {
            try call(
              engine.path, ["run", a, param, dir.path] + batch.map { $0.path }, progress: report)
          }
          report(1)
          let outputs = try fm.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
          if outputs.isEmpty { throw Failure("Нет результата") }
          for file in outputs {
            let source = batch[0]
            let stem = String(source.deletingPathExtension().lastPathComponent.prefix(65))
            let name =
              stem + " — "
              + (outputs.count == 1 ? "Ring." + file.pathExtension : file.lastPathComponent)
            results.append((file, source.deletingLastPathComponent().appendingPathComponent(name)))
          }
        }
        let bytes = try results.reduce(0) {
          try $0 + ($1.0.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
        }
        let ready = results
        DispatchQueue.main.async {
          display.close()
          defer { self.finish(root) }
          let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
          let warning =
            a == "Скрыть лица и текст"
            ? "\n" + tr("Проверьте маску перед отправкой. Распознавание может ошибаться.") : ""
          var choice = 2
          while choice == 2 {
            choice = alert(
              tr(a) + " · " + size,
              tr("Файлов") + ": \(ready.count). " + tr("Сохранить рядом с оригиналами?") + warning,
              ["Сохранить", "Отмена", "Просмотр"])
            if choice == 2 { _ = try? call("/usr/bin/qlmanage", ["-p"] + ready.map { $0.0.path }) }
          }
          if choice == 0 {
            do {
              var saved = [URL]()
              for (temp, target) in ready {
                let dest = unique(target)
                try fm.moveItem(at: temp, to: dest)
                saved.append(dest)
              }
              NSWorkspace.shared.activateFileViewerSelecting(saved)
            } catch { _ = alert(error.localizedDescription) }
          }
        }
      } catch {
        DispatchQueue.main.async {
          display.close()
          self.finish(root)
          _ = alert(a, error.localizedDescription)
        }
      }
    }
  }
  func finish(_ root: URL) {
    try? fm.removeItem(at: root)
    busy = false
    item.button?.title = awake?.isRunning == true ? " ☕" : ""
  }
}
let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
