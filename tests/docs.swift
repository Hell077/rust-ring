import Cocoa
import PDFKit

@main struct Test {
  static func main() throws {
    _ = NSApplication.shared
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: root) }
    let png = root.appendingPathComponent("one.png")
    try saveImage(
      render(CGSize(width: 240, height: 300)) {
        NSColor.red.setFill()
        NSRect(x: 0, y: 0, width: 240, height: 300).fill()
      }, png)
    func test(_ action: String, _ input: [URL], _ value: String = "") throws -> [URL] {
      let dir = root.appendingPathComponent(UUID().uuidString)
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
      try document(action, value, input, dir)
      let urls = try FileManager.default.contentsOfDirectory(
        at: dir, includingPropertiesForKeys: nil)
      precondition(!urls.isEmpty)
      print(action, urls.count)
      return urls
    }
    let pdf = try test("Создать PDF", [png, png])[0]
    let merged = try test("Объединить PDF", [pdf, pdf])[0]
    precondition(PDFDocument(url: merged)?.pageCount == 4)
    let locked = try test("Пароль PDF", [pdf], "abc123")[0]
    precondition(PDFDocument(url: locked)?.isLocked == true)
    let unlocked = try test("Снять пароль", [locked], "abc123")[0]
    precondition(PDFDocument(url: unlocked)?.isEncrypted == false)
    for a in [
      "Повернуть PDF", "Нумерация", "Сжать PDF", "Страницы PNG", "Страницы JPG", "По страницам",
      "Выбрать страницы", "Текст PDF", "DOCX из текста", "Поиск в PDF",
    ] {
      let files = try test(a, [pdf], "2,1")
      if a == "По страницам" { precondition(files.count == 2) }
    }
  }
}
