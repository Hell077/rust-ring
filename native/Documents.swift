import Cocoa
import CoreImage
import PDFKit
import Vision

struct Failure: LocalizedError {
  let message: String
  init(_ s: String) { message = s }
  var errorDescription: String? { message }
}
let nativeActions = [
  "Создать PDF", "Объединить PDF", "Выбрать страницы", "По страницам", "Повернуть PDF", "Нумерация",
  "Страницы PNG", "Страницы JPG", "Текст PDF", "DOCX из текста", "Поиск в PDF", "Пароль PDF",
  "Снять пароль", "Сжать PDF", "Убрать фон", "Распознать текст", "QR-код", "Скрыть лица и текст",
]
func recognize(_ image: CGImage) throws -> [VNRecognizedTextObservation] {
  let r = VNRecognizeTextRequest()
  r.automaticallyDetectsLanguage = true
  try VNImageRequestHandler(cgImage: image).perform([r])
  return r.results ?? []
}
func raster(_ image: NSImage) throws -> CGImage {
  guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    throw Failure("Не удалось прочитать изображение")
  }
  return cg
}
func render(_ size: CGSize, _ draw: () -> Void) -> NSImage {
  let image = NSImage(size: size)
  image.lockFocus()
  draw()
  image.unlockFocus()
  return image
}
func saveImage(_ image: NSImage, _ url: URL, _ jpg: Bool = false) throws {
  guard
    let data = NSBitmapImageRep(cgImage: try raster(image)).representation(
      using: jpg ? .jpeg : .png, properties: [.compressionFactor: 0.65])
  else { throw Failure("Ошибка кодирования") }
  try data.write(to: url)
}
func document(
  _ a: String, _ v: String, _ files: [URL], _ dir: URL, progress: (Double) -> Void = { _ in }
) throws {
  func dest(_ s: String) -> URL { dir.appendingPathComponent(s) }
  if ["Убрать фон", "Распознать текст", "QR-код", "Скрыть лица и текст"].contains(a) {
    guard let image = NSImage(contentsOf: files[0]) else {
      throw Failure("Формат не поддерживается")
    }
    let cg = try raster(image)
    let h = VNImageRequestHandler(cgImage: cg)
    if a == "Убрать фон" {
      let r = VNGenerateForegroundInstanceMaskRequest()
      try h.perform([r])
      guard let mask = r.results?.first else { throw Failure("Объект не найден") }
      let buf = try mask.generateMaskedImage(
        ofInstances: mask.allInstances, from: h, croppedToInstancesExtent: false)
      try CIContext().writePNGRepresentation(
        of: CIImage(cvPixelBuffer: buf), to: dest("cutout.png"), format: .RGBA8,
        colorSpace: CGColorSpaceCreateDeviceRGB())
    } else if a == "Скрыть лица и текст" {
      let r = VNDetectFaceRectanglesRequest()
      try h.perform([r])
      let boxes =
        try recognize(cg).map { $0.boundingBox } + (r.results ?? []).map { $0.boundingBox }
      let size = image.size
      try saveImage(
        render(size) {
          image.draw(at: .zero, from: .zero, operation: .copy, fraction: 1)
          NSColor.black.setFill()
          for b in boxes {
            NSRect(
              x: b.minX * size.width, y: b.minY * size.height, width: b.width * size.width,
              height: b.height * size.height
            ).insetBy(dx: -4, dy: -4).fill()
          }
        }, dest("masked.png"))
    } else {
      var lines: [String]
      if a == "QR-код" {
        let r = VNDetectBarcodesRequest()
        try h.perform([r])
        lines = (r.results ?? []).compactMap { $0.payloadStringValue }
      } else {
        lines = try recognize(cg).compactMap { $0.topCandidates(1).first?.string }
      }
      if lines.isEmpty { throw Failure("Ничего не найдено") }
      try lines.joined(separator: "\n").write(
        to: dest("text.txt"), atomically: true, encoding: .utf8)
    }
    return
  }
  let out = PDFDocument()
  var text = ""
  for (index, f) in files.enumerated() {
    defer { progress(Double(index + 1) / Double(files.count)) }
    if a == "Создать PDF" {
      guard let i = NSImage(contentsOf: f), let p = PDFPage(image: i) else {
        throw Failure(f.lastPathComponent)
      }
      out.insert(p, at: out.pageCount)
      continue
    }
    guard let pdf = PDFDocument(url: f) else { throw Failure("Не удаётся открыть PDF") }
    if pdf.isLocked && !pdf.unlock(withPassword: v) { throw Failure("Требуется правильный пароль") }
    var indices = Array(0..<pdf.pageCount)
    if a == "Выбрать страницы" {
      indices = try v.components(separatedBy: ",").map { s in
        guard let n = Int(s.trimmingCharacters(in: .whitespaces)), n > 0, n <= pdf.pageCount else {
          throw Failure("Неверный номер страницы")
        }
        return n - 1
      }
    }
    for (offset, i) in indices.enumerated() {
      defer {
        if offset % max(1, indices.count / 100) == 0 {
          progress(
            (Double(index) + Double(offset + 1) / Double(indices.count)) / Double(files.count))
        }
      }
      guard let page = pdf.page(at: i)?.copy() as? PDFPage else {
        throw Failure("Ошибка чтения страницы")
      }
      switch a {
      case "Текст PDF", "DOCX из текста":
        text += (page.string ?? "") + "\n"
        continue
      case "Повернуть PDF": page.rotation = (page.rotation + 90) % 360
      case "По страницам":
        let one = PDFDocument()
        one.insert(page, at: 0)
        if !one.write(to: dest("page-\(i+1).pdf")) { throw Failure("Ошибка записи") }
        continue
      case "Нумерация":
        let box = page.bounds(for: .mediaBox)
        let mark = PDFAnnotation(
          bounds: NSRect(x: box.midX - 30, y: box.minY + 10, width: 60, height: 20),
          forType: .freeText, withProperties: nil)
        mark.contents = String(i + 1)
        mark.alignment = .center
        mark.color = .clear
        mark.font = .systemFont(ofSize: 12)
        page.addAnnotation(mark)
      case "Страницы PNG", "Страницы JPG":
        let jpg = a.hasSuffix("JPG")
        try saveImage(
          page.thumbnail(of: NSSize(width: 1600, height: 1600), for: .mediaBox),
          dest("page-\(i+1)." + (jpg ? "jpg" : "png")), jpg)
        continue
      default: break
      }
      out.insert(page, at: out.pageCount)
    }
  }
  if a == "Текст PDF" || a == "DOCX из текста" {
    if a == "Текст PDF" {
      try text.write(to: dest("text.txt"), atomically: true, encoding: .utf8)
    } else {
      let s = NSAttributedString(string: text)
      try s.data(
        from: NSRange(location: 0, length: s.length),
        documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML]
      ).write(to: dest("text.docx"))
    }
    return
  }
  if out.pageCount == 0 { return }
  var opt: [PDFDocumentWriteOption: Any] = [:]
  if a == "Пароль PDF" {
    guard !v.isEmpty, v.utf8.count <= 32, v.utf8.allSatisfy({ 32...126 ~= $0 }) else {
      throw Failure("Для PDF используйте до 32 символов ASCII (латиница, цифры, знаки).")
    }
    opt = [
      .userPasswordOption: v,
      .ownerPasswordOption: UUID().uuidString.replacingOccurrences(of: "-", with: ""),
    ]
  }
  if a == "Сжать PDF" {
    opt = [.saveImagesAsJPEGOption: true, .optimizeImagesForScreenOption: true]
  }
  if a == "Поиск в PDF" { opt = [.saveTextFromOCROption: true] }
  if !out.write(to: dest("result.pdf"), withOptions: opt) { throw Failure("PDF не сохранён") }
}
