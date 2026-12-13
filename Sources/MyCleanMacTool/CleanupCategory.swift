/// Stable internal names. Neither file paths nor model answers can add a new cache root.
enum CleanupCategory: String, Codable, CaseIterable, Identifiable, Sendable {
  case npm, pip, yarn

  var id: String { rawValue }
  var title: String {
    switch self {
    case .npm: "npm"
    case .pip: "pip"
    case .yarn: "Yarn"
    }
  }

  var root: [String] {
    switch self {
    case .npm: [".npm", "_cacache", "content-v2", "sha512"]
    case .pip: ["Library", "Caches", "pip", "http-v2"]
    case .yarn: [".yarn", "berry", "cache"]
    }
  }

  var recoveryTitle: String { "Pamięć podręczna " + title }

  static func matching(_ title: String) -> Self? {
    allCases.first { $0.recoveryTitle == title }
  }
}
