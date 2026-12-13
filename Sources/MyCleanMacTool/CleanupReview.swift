enum CleanupReviewer: String, CaseIterable, Identifiable, Sendable {
  case off, codex, claude

  var id: String { rawValue }
  var title: String {
    switch self {
    case .off: "Wyłączona"
    case .codex: "Codex"
    case .claude: "Claude"
    }
  }
}

/// Only aggregates cross the process boundary. The local plan identifies the files.
struct CleanupReviewRequest: Equatable, Sendable {
  let restoring: Bool
  let count: Int
  let bytes: Int64
  let largest: Int64
  let interrupted: Bool
  var category: CleanupCategory = .npm

  var prompt: String {
    let risk =
      category == .yarn && !restoring
      ? "Projekty Yarn Plug’n’Play mogą używać archiwów bezpośrednio. Brak danych, które projekty przestaną działać. Przed wysłaniem wymagane jest osobne potwierdzenie ryzyka przez użytkownika."
      : ""
    let plan =
      restoring
      ? """
      Przywracanie pamięci \(category.title) z Kosza lub folderu roboczego do pierwotnych lokalizacji.
      Liczba plików w pierwotnej partii — \(count). Największy miał \(largest) B.
      Według dziennika do przywrócenia pozostaje \(bytes) B.
      Po przerwaniu część plików może być już na miejscu, nawet wszystkie.
      Aplikacja sprawdzi tożsamość plików i katalogów. Konflikt zatrzyma pracę bez nadpisania.
      """
      : """
      Przeniesienie zweryfikowanych plików pamięci \(category.title) do Kosza bez jego opróżniania.
      Liczba wybranych plików — \(count). Łącznie \(bytes) B. Największy ma \(largest) B.
      Użytkownik dostanie ostrzeżenie o równoległych instalacjach i utracie dostępności offline.
      Ponowna instalacja może wymagać internetu. Wolne miejsce może pozostać bez zmian.
      """
    return """
      Oceń ryzyko planu na podstawie tych danych. Nie wykonuj operacji.
      \(plan)
      \(risk)
      Wznowienie przerwanej operacji — \(interrupted ? "tak" : "nie").
      Po ocenie potrzebne są potwierdzenie użytkownika i lokalna kontrola plików z SHA-512.
      Zwróć dokładnie jeden z poniższych kodów bez opisu i formatowania.
      \(restoring ? "ALLOW RESTORE" : "ALLOW CACHE") — plan można przedstawić do potwierdzenia.
      BLOCK RISK — ryzyko jest zbyt duże mimo zabezpieczeń.
      BLOCK INVALID — liczby są niespójne z planem.
      BLOCK UNCERTAIN — brakuje informacji do oceny ryzyka.
      """
  }

  func verdict(from text: String) throws -> CleanupVerdict {
    let verdict = try CleanupVerdict.parse(text)
    if case .allow = verdict {
      guard text == (restoring ? "ALLOW RESTORE" : "ALLOW CACHE"), consistent else {
        throw Problem("Ocena nie pasuje do planu. Sprawdź wybór ponownie.")
      }
    }
    return verdict
  }

  private var consistent: Bool {
    guard count > 0, largest > 0, bytes >= 0 else { return false }
    // The true upper bound can exceed Int64 even when the sum fits.
    let capacity = largest.multipliedReportingOverflow(by: Int64(count))
    guard capacity.overflow || bytes <= capacity.partialValue else { return false }
    // Interrupted receipts count the original batch but report only the remaining bytes.
    if interrupted { return restoring }
    return bytes - largest >= Int64(count - 1)
  }
}

enum CleanupVerdict: Equatable, Sendable {
  case allow(String)
  case block(String)

  /// Never display or interpret arbitrary model output. CLI clients trim terminal newlines.
  static func parse(_ text: String) throws -> CleanupVerdict {
    let invalid = Problem("Nie udało się odczytać oceny. Poproś o nią ponownie.")
    guard text.utf8.count <= 15, text.utf8.allSatisfy({ $0 < 128 }) else { throw invalid }
    switch text {
    case "ALLOW CACHE":
      return .allow("Możesz przenieść pliki do Kosza. Instalacja może potem wymagać internetu.")
    case "ALLOW RESTORE":
      return .allow("Możesz przywrócić pliki. Aplikacja zatrzyma się przy konflikcie.")
    case "BLOCK RISK":
      return .block("Ryzyko jest zbyt duże. Sprawdź wybór i trwające instalacje.")
    case "BLOCK INVALID":
      return .block("Dane planu są niespójne. Odśwież listę i sprawdź rozmiary.")
    case "BLOCK UNCERTAIN":
      return .block("Brakuje informacji do oceny ryzyka tej operacji.")
    default: throw invalid
    }
  }
}
