import SwiftUI

struct DevScreen: View {
  @EnvironmentObject var m: Monitor
  @Binding var page: Page
  @State private var dockerRows: [DockerRow]?
  @State private var reading = true
  @State private var refresh = 0

  var body: some View {
    Heading(
      "Projekty i narzędzia",
      "Rozwiń kategorię, aby znaleźć największe katalogi i sprawdzić, co urosło.")
    Panel("Dane z obserwowanych folderów", "chevron.left.forwardslash.chevron.right") {
      HStack {
        if let latest = m.snapshots.last {
          Text(stamp(latest.sample)).small()
        }
        Spacer()
        Button("Zmierz ponownie") { m.scan(.watch, roots: m.paths) }
          .disabled(m.running != nil || m.paths.isEmpty)
      }
      if let latest = m.snapshots.last {
        let baseline = m.snapshots.dropLast().last
        let comparable = baseline.flatMap { latest.visibleChange(from: $0) } != nil
        let previous = comparable ? (baseline?.development ?? []) : []
        let partial =
          latest.reports.contains { $0.skipped > 0 }
          || baseline?.reports.contains { $0.skipped > 0 } == true
        if baseline != nil && !comparable {
          Text("Brak porównania. Sprawdź dostęp do obserwowanych folderów i ponów pomiar.")
            .font(face(12)).foregroundStyle(Color.amber)
        } else if let baseline {
          Text(
            "Zmiany od \(stamp(baseline.sample)) • \(partial ? "tylko widoczne dane, zakres może się różnić" : "kolejne skany")"
          ).small()
        }
        if latest.development.isEmpty {
          Text(
            "Brak rozpoznanych danych w tym zakresie. Sprawdź ustawienia skanu i dostęp do katalogów."
          ).small()
        }
        ForEach(latest.development) { group in
          let old = previous.first { $0.name == group.name }
          DisclosureGroup {
            ForEach(group.largest) { entry in
              let prior = old?.largest.first { $0.path == entry.path }
              FolderLine(entry: entry, change: prior.map { entry.bytes - $0.bytes }) {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
              }
            }
          } label: {
            HStack {
              Text(group.name).font(face(13, .semibold))
              Text("× \(group.count)").small()
              Spacer()
              if let old { Text(delta(group.bytes - old.bytes)).foregroundStyle(Color.actionTint) }
              Text(bytes(group.bytes)).font(face(13, .semibold)).frame(
                width: 105, alignment: .trailing)
            }.padding(.vertical, 4)
          }
          Divider()
        }
        Text(
          "Do 30 największych ścieżek w grupie. Worktree obejmuje cały katalog roboczy razem z zależnościami. Kategorie mogą się pokrywać. Pominięte dane zobaczysz w diagnostyce."
        ).small()
      } else {
        Text(
          m.running == .watch
            ? "Trwa pierwszy skan. Możesz dalej pracować."
            : "Poczekaj na pierwszy pomiar lub wybierz zakres w ustawieniach."
        ).small()
      }
    }
    Panel("Docker Desktop • lokalny silnik", "shippingbox") {
      if reading {
        Text("Pobieram statystyki lokalnego silnika…").small()
      } else if let rows = dockerRows {
        HStack {
          Text("Rodzaj").frame(maxWidth: .infinity, alignment: .leading)
          Text("Aktywne / razem").frame(width: 130, alignment: .trailing)
          Text("Rozmiar").frame(width: 120, alignment: .trailing)
          Text("Do odzyskania wg Dockera").frame(width: 180, alignment: .trailing)
        }.small()
        ForEach(rows) { row in
          HStack {
            Text(row.title).frame(maxWidth: .infinity, alignment: .leading)
            Text(row.active + " / " + row.count).frame(width: 130, alignment: .trailing)
            Text(row.size).foregroundStyle(Color.sky).frame(width: 120, alignment: .trailing)
            Text(row.potential).frame(width: 180, alignment: .trailing)
          }
        }
      } else {
        Text(
          "Lokalny silnik Docker Desktop jest niedostępny. Plik dysku nadal może być widoczny w skanie."
        ).small()
      }
      Text(
        "Bieżący odczyt docker system df. Te dane mieszczą się w dysku maszyny. Nie dodawaj ich do Docker.raw. Wolumeny mogą zawierać bazy danych."
      ).small()
      Button("Odśwież statystyki Dockera") { refresh += 1 }.disabled(reading)
    }.task(id: refresh) {
      reading = true
      let result = await Task.detached(priority: .utility) { LocalTools.docker() }.value
      guard !Task.isCancelled else { return }
      dockerRows = result
      reading = false
    }
    Button("Diagnostyka zmian i Time Machine") { page = .diagnostics }
  }
}

struct BackupsPanel: View {
  @State private var backups = [BackupSource]()
  @State private var refresh = 0
  @State private var reading = true
  var body: some View {
    Panel("Time Machine • daty migawek APFS", "clock.arrow.circlepath") {
      if reading { Text("Sprawdzam dostępne migawki…").small() }
      ForEach(backups.indices, id: \.self) { i in
        let source = backups[i]
        if let dates = source.dates, let last = dates.first {
          DisclosureGroup {
            ForEach(dates, id: \.self) { date in
              Text(date).font(.system(size: 12, design: .monospaced)).frame(
                maxWidth: .infinity, alignment: .leading)
            }
          } label: {
            equation(source.name + " • " + String(dates.count), last, .sky)
          }
        } else {
          equation(source.name, source.dates == nil ? "Brak dostępu lub dysku" : "Brak migawek")
        }
      }
      Text(
        "Daty pochodzą z nazw migawek na tym Macu i podłączonych dyskach kopii. Same daty nie określają dawnej zajętości. Wykres dysku zawiera wyłącznie pomiary aplikacji."
      ).small()
      Button("Sprawdź migawki") { refresh += 1 }.disabled(reading)
    }.task(id: refresh) {
      reading = true
      let result = await Task.detached(priority: .utility) { LocalTools.backups() }.value
      guard !Task.isCancelled else { return }
      backups = result
      reading = false
    }
  }
}
