import Foundation

/// A projection of in-memory measurements. Only summary and text are for display.
/// completedScan is a local change token, never part of the text sent for review.
struct AdvisorReport: Equatable {
  let summary: String
  let text: String
  let completedScan: Double?

  // History may contain arbitrary strings. Emit literals, never a stored title or detail.
  private static let categories = [
    "Pamięć podręczna npm", "Pamięć podręczna pip", "Pamięć podręczna Yarn",
    "Pobrane pakiety Homebrew", "Pamięć podręczna pip-tools", "Pliki instalacyjne Playwright",
    "Pamięć podręczna Gradle", "Pamięć podręczna aplikacji", "Pliki kompilacji Swift",
    "Pamięć podręczna Next.js", "Pliki kompilacji Xcode",
  ]

  @MainActor init(model: Monitor, completedOnly: Bool = false) {
    var lines = ["Auto Care analizuje zajętość dysku. Skan nie usuwa plików."]
    if !completedOnly && model.running == .watch {
      lines.append(model.stoppingScan ? "Trwa zatrzymywanie skanu." : "Trwa skan folderów.")
    }
    if !completedOnly && model.recoveryError != nil {
      lines.append("Ostatnia próba skanu nie dała nowego wyniku.")
    }
    if !completedOnly && model.lastError != nil {
      lines.append("Błąd pomiaru dysku. Dane mogą być nieaktualne.")
    }

    let scope = model.access.scope
    let scan = model.snapshots.last.flatMap { snapshot -> Snapshot? in
      guard snapshot.reports.map(\.path) == model.paths,
        snapshot.reports.allSatisfy({ $0.scopeKey == scope.key }),
        model.live.map({ $0.disk == snapshot.sample.disk }) ?? true
      else { return nil }
      return snapshot
    }
    if let disk = (completedOnly ? scan?.sample : model.live ?? scan?.sample), disk.total > 0,
      (0...disk.total).contains(disk.free)
    {
      lines.append(
        "Ostatni pomiar dysku · wolne \(bytes(disk.free)) z \(bytes(disk.total)), zajęte \(decimal(disk.percent))%."
      )
    } else {
      lines.append("Brak pomiaru dysku.")
    }
    let reports = scan?.reports ?? []
    if scope.failures.values.contains(.denied)
      || reports.contains(where: {
        $0.rootStatus == .denied || $0.denied?.isEmpty == false
          || $0.accessFailures?.values.contains(.denied) == true
      })
    {
      lines.append("Odmowa dostępu do części folderów.")
    }
    let skipped = reports.reduce(0) { $0 + $1.skipped }
    if skipped > 0 { lines.append("Pominięte pozycje w skanie · \(skipped).") }

    guard let scan, let estimate = scan.recovery else {
      completedScan = nil
      summary = "Brak danych o miejscu do odzyskania"
      text = (lines + [summary + "."]).joined(separator: "\n")
      return
    }

    completedScan = scan.sample.time
    let previous = !completedOnly && (model.running == .watch || model.recoveryError != nil)
    let label = previous ? "Poprzedni skan" : "Ostatni skan"
    let coverage = estimate.partial ? " częściowy" : ""
    summary = "\(label)\(coverage) · ok. \(bytes(estimate.bytes)) do odzyskania"
    lines.append(summary + ".")
    if scan.sample.date.timeIntervalSinceNow < -3600 {
      lines.append("Skan zakończył się ponad godzinę temu.")
    }
    lines.append("Rozmiar rozpoznanych plików nie gwarantuje takiego przyrostu wolnego miejsca.")
    let groups = estimate.groups.compactMap { group -> String? in
      guard let title = Self.categories.first(where: { $0 == group.title }) else { return nil }
      return "\(title) · \(bytes(group.bytes))"
    }
    lines.append(contentsOf: groups.prefix(3))

    if let before = model.snapshots.dropLast().last, before.sample.time < scan.sample.time,
      before.recovery != nil,
      let change = DiskSwing(start: before.sample, end: scan.sample, before: before, after: scan)
        .folderChange
    {
      let diskChange = scan.sample.used - before.sample.used
      lines.append(
        "Między dwoma ostatnimi skanami zajętość dysku zmieniła się o \(delta(diskChange)), a rozmiar widocznych folderów o \(delta(change))."
      )
    } else {
      lines.append("Brak dwóch porównywalnych skanów.")
    }
    text = lines.joined(separator: "\n")
  }
}
