import Foundation

enum RingLanguage {
  static let choices = [
    ("auto", "Как в системе"), ("ru", "Русский"), ("en", "English"), ("es", "Español"),
  ]
  static var choice: String {
    let raw = UserDefaults.standard.string(forKey: "language") ?? "auto"
    return choices.contains(where: { $0.0 == raw }) ? raw : "auto"
  }
  static func resolve(_ preference: String, _ system: String) -> String {
    if ["ru", "en", "es"].contains(preference) { return preference }
    let language = system.lowercased().prefix { !"-_.@".contains($0) }
    return ["ru", "es"].contains(String(language)) ? String(language) : "en"
  }
  static var code: String { resolve(choice, Locale.preferredLanguages.first ?? "en") }
  static let catalog: [String: [String]] = {
    guard let url = Bundle.main.url(forResource: "ui", withExtension: "tsv"),
      let text = try? String(contentsOf: url, encoding: .utf8)
    else { return [:] }
    var table = [String: [String]]()
    for row in text.split(separator: "\n") {
      let cells = row.split(separator: "\t").map(String.init)
      if cells.count == 3 { table[cells[0]] = cells }
    }
    return table
  }()
  static func translate(_ key: String, _ language: String) -> String {
    guard language != "ru", let values = catalog[key] else { return key }
    return values[language == "es" ? 2 : 1]
  }
}
func tr(_ key: String) -> String { RingLanguage.translate(key, RingLanguage.code) }
