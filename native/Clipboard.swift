import Cocoa

struct Clip: Equatable {
  let label: String
  let type: NSPasteboard.PasteboardType
  let data: Data
  let paths: [URL]
  var pinned = false
  var cost: Int { data.count + label.utf8.count }
  init?(_ board: NSPasteboard) {
    let files = urls(board)
    paths = files
    if !files.isEmpty {
      label = "📁 " + files.map { $0.lastPathComponent }.joined(separator: ", ")
      type = .fileURL
      data = Data()
    } else if let t = board.availableType(from: [.png, .tiff]), let bytes = board.data(forType: t),
      bytes.count < 12_000_000
    {
      label =
        tr("Фото") + " · "
        + ByteCountFormatter.string(fromByteCount: Int64(bytes.count), countStyle: .file)
      type = t
      data = bytes
    } else if let text = board.string(forType: .string), !text.isEmpty, text.utf8.count <= 100000 {
      label = text
      type = .string
      data = Data(text.utf8)
    } else {
      return nil
    }
  }
  func restore() {
    let board = NSPasteboard.general
    board.clearContents()
    if !paths.isEmpty {
      board.writeObjects(paths as [NSURL])
    } else if type == .string {
      board.setString(label, forType: .string)
    } else {
      board.setData(data, forType: type)
    }
  }
}
extension App {
  func collect(_ board: NSPasteboard) {
    guard let c = Clip(board) else { return }
    if history.contains(where: { $0.pinned && $0.data == c.data && $0.paths == c.paths }) { return }
    history.removeAll { $0 == c }
    history.insert(c, at: history.firstIndex(where: { !$0.pinned }) ?? history.count)
    while history.count > 50 || history.reduce(0, { $0 + $1.cost }) > 40_000_000 {
      history.removeLast()
    }
  }
  func clipboardMenu(_ query: String = "") {
    let m = NSMenu()
    m.addItem(
      Action(defaults.bool(forKey: "history") ? "Приостановить" : "Включить историю") {
        self.last = NSPasteboard.general.changeCount
        defaults.set(!defaults.bool(forKey: "history"), forKey: "history")
        self.menu()
      })
    m.addItem(
      Action("Очистить историю и очередь") {
        self.history = []
        self.queue = []
      })
    m.addItem(
      Action("Поиск…") {
        if let q = input("Поиск по тексту и именам файлов") { self.clipboardMenu(q) }
      })
    if !queue.isEmpty {
      m.addItem(
        Action(tr("Скопировать следующий") + " · \(queue.count)") {
          self.queue.removeFirst().restore()
          self.last = NSPasteboard.general.changeCount
        })
    }
    m.addItem(.separator())
    for clip in history where query.isEmpty || clip.label.localizedCaseInsensitiveContains(query) {
      let label =
        (clip.pinned ? "★ " : "")
        + String(clip.label.prefix(64)).replacingOccurrences(of: "\n", with: " ")
      let actions = NSMenu()
      actions.addItem(
        Action("Скопировать") {
          clip.restore()
          self.last = NSPasteboard.general.changeCount
        })
      actions.addItem(
        Action(clip.pinned ? "Открепить" : "Закрепить") {
          guard let i = self.history.firstIndex(of: clip) else { return }
          var entry = self.history.remove(at: i)
          entry.pinned.toggle()
          self.history.insert(
            entry,
            at: entry.pinned
              ? 0 : self.history.firstIndex(where: { !$0.pinned }) ?? self.history.count)
        })
      actions.addItem(
        Action("В очередь") {
          if self.queue.count < 50 && self.queue.reduce(clip.cost, { $0 + $1.cost }) <= 40_000_000 {
            self.queue.append(clip)
          }
        })
      actions.addItem(Action("Удалить") { self.history.removeAll { $0 == clip } })
      m.addItem(withTitle: label, action: nil, keyEquivalent: "").submenu = actions
    }
    m.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
  }
}
