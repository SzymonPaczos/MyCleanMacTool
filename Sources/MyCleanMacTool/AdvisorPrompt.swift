/// Automatic reviews receive only the frozen, aggregate text produced by AdvisorReport.
enum AdvisorPrompt {
  static let question = "Co się zmieniło i co warto teraz sprawdzić?"

  static func analysis(report: String) -> String {
    """
    Odpowiedz po polsku w trzech krótkich zdaniach, tylko na podstawie raportu.
    1. Podaj zmianę zajętości dysku i widocznych folderów lub zaznacz brak porównania.
    2. Wyjaśnij, czego nie wiadomo. Nie zgaduj przyczyny ani nie obiecuj odzysku miejsca.
    3. Zaproponuj jedno konkretne sprawdzenie w aplikacji. Bez komend, linków i usuwania plików.
    Na końcu dodaj osobny wiersz z jednym znacznikiem odpowiedniego widoku.
    [[dysk]] Zajętość dysku, [[auto]] Auto Care, [[projekty]] Projekty, [[monitoring]] Monitoring.

    \(report)

    \(question)
    """
  }
}
