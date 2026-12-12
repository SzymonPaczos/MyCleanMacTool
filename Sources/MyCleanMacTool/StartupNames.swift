import CryptoKit
import Foundation

/// Friendly names belong to this app. A launchd label or plist is never changed.
struct StartupNames {
  private let storageKey = "startupNamesV1"
  private let prefs: UserDefaults
  private var names: [String: String]

  init(_ prefs: UserDefaults) {
    self.prefs = prefs
    names = prefs.dictionary(forKey: storageKey) as? [String: String] ?? [:]
  }

  private func key(for item: StartupItem) -> String {
    // Don't persist the path, and don't reuse a name if a plist changes identity.
    let identity = [item.id, item.label, item.executable ?? ""].joined(separator: "\u{0}")
    return Data(SHA256.hash(data: Data(identity.utf8))).base64EncodedString()
  }

  func alias(_ item: StartupItem) -> String? { names[key(for: item)] }

  static func normalized(_ input: String) -> String? {
    let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard (1...80).contains(value.count), value.utf8.count <= 512,
      !value.unicodeScalars.contains(where: {
        CharacterSet.controlCharacters.contains($0) || CharacterSet.newlines.contains($0)
      })
    else { return nil }
    return value
  }

  @discardableResult
  mutating func save(_ input: String?, for item: StartupItem) -> Bool {
    if let input {
      guard let name = Self.normalized(input) else { return false }
      names[key(for: item)] = name
    } else {
      names.removeValue(forKey: key(for: item))
    }
    prefs.set(names, forKey: storageKey)
    return true
  }

  func matches(_ item: StartupItem, query: String) -> Bool {
    let text = [
      alias(item) ?? "", item.label, item.suggestedName, item.executable ?? "",
      item.scope, item.trigger,
    ].joined(separator: " ")
    return query.split(whereSeparator: { $0.isWhitespace }).allSatisfy {
      text.localizedStandardContains(String($0))
    }
  }
}
