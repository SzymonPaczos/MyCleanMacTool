import SwiftUI

struct DevScreen: View {
  @EnvironmentObject var m: Monitor
  @Binding var page: Page
  @State private var dockerRows: [DockerRow]?
  @State private var reading = true
  @State private var refresh = 0

  var body: some View {
    let groups = m.snapshots.last?.development ?? []
    if let latest = m.snapshots.last, let largest = groups.first {
      let baseline = m.snapshots.dropLast().last
      let comparable = baseline.flatMap { latest.visibleChange(from: $0) } != nil
      let previous = comparable ? (baseline?.development ?? []) : []
      let partial = latest.reports.contains { $0.skipped > 0 }
      let partialBefore = baseline?.reports.contains { $0.skipped > 0 } == true
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          VStack(alignment: .leading, spacing: 4) {
            Text("Największa kategoria").font(face(12, .semibold)).tracking(0.5)
              .textCase(.uppercase).foregroundStyle(CarePalette.blue)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
              Text(bytes(largest.bytes)).font(face(36, .bold)).tracking(-1.1).monospacedDigit()
                .foregroundStyle(CarePalette.figure)
              Text(largest.name).font(face(16, .semibold))
            }
          }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
          Spacer()
          scan
        }
        HStack(spacing: 8) {
          if partial {
            Text("Wynik częściowy").fontWeight(.semibold).foregroundStyle(Color.amber)
          }
          Text((m.running == .watch ? "Poprzedni skan · " : "Skan · ") + stamp(latest.sample))
          if let baseline, comparable {
            Text("·  Zmiany od " + stamp(baseline.sample))
          }
        }.font(face(13)).foregroundStyle(CarePalette.secondary)
        if baseline != nil && !comparable {
          Text("Brak porównania. Sprawdź zakres i dostęp do obserwowanych folderów.")
            .font(face(13)).foregroundStyle(Color.amber)
        } else if comparable && (partial || partialBefore) {
          Text("Zmiany obejmują tylko odczytane dane. Zakres mógł się zmienić.").small()
        }
      }
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          Text("Narzędzia i zależności").font(face(16, .semibold)).accessibilityAddTraits(.isHeader)
          Spacer()
          if comparable { Text("Zmiana").small() }
          Text("Na dysku").small().frame(width: 112, alignment: .trailing)
        }.padding(.bottom, 12)
        ForEach(groups) { group in
          CarePalette.line.frame(height: 1)
          category(group, old: previous.first { $0.name == group.name }, comparable: comparable)
        }
        Text("Kategorie mogą się pokrywać. Git worktree obejmuje też zależności projektu.")
          .small().padding(.top, 8)
        Button("Diagnostyka zmian i Time Machine") { page = .diagnostics }
          .buttonStyle(.link).foregroundStyle(CarePalette.blue).font(face(13)).padding(.top, 10)
      }
    } else {
      HStack(spacing: 16) {
        Heading("Projekty i zależności", emptyMessage)
        scan
      }
      HStack(spacing: 18) {
        Button("Sprawdź dostępy") { page = .access }
        Button("Diagnostyka zmian i Time Machine") { page = .diagnostics }
      }.buttonStyle(.link).foregroundStyle(CarePalette.blue).font(face(13))
    }
    docker
  }

  private var emptyMessage: String {
    if m.paths.isEmpty { return "Wybierz foldery z projektami w ustawieniach skanu." }
    if m.running == .watch { return "Trwa odczyt obserwowanych folderów." }
    guard let latest = m.snapshots.last else {
      return "Sprawdź, ile miejsca zajmują narzędzia i zależności w obserwowanych folderach."
    }
    if !latest.reports.contains(where: { $0.hasMeasurement }) {
      return "Nie udało się odczytać folderów. Sprawdź dostępy i ponów pomiar."
    }
    return "Skan · " + stamp(latest.sample) + " · Brak rozpoznanych danych w odczytanych folderach."
  }

  private var scan: some View {
    Button {
      if m.paths.isEmpty { page = .settings } else { m.scan(.watch, roots: m.paths) }
    } label: {
      if m.paths.isEmpty {
        Label("Wybierz foldery", systemImage: "folder.badge.plus")
      } else {
        Label(m.snapshots.isEmpty ? "Zmierz teraz" : "Zmierz ponownie", systemImage: "play")
      }
    }.buttonStyle(Action(prominent: true)).disabled(m.running != nil).fixedSize()
  }

  private func category(_ group: DevGroup, old: DevGroup?, comparable: Bool) -> some View {
    DisclosureGroup {
      ForEach(group.largest) { entry in
        let prior = old?.largest.first { $0.path == entry.path }
        FolderLine(entry: entry, change: prior.map { entry.bytes - $0.bytes }) {
          NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
        }
      }
      if group.count > group.largest.count {
        Text("Widać 30 największych ścieżek w tej kategorii.").small()
          .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 8)
      }
    } label: {
      HStack(spacing: 8) {
        Image(
          systemName: group.name == DevIndex.docker
            ? "internaldrive"
            : group.name == DevIndex.trees ? "arrow.triangle.branch" : "shippingbox"
        )
        .font(.system(size: 16)).foregroundStyle(CarePalette.blue)
        .frame(width: 34, height: 34)
        .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 9))
        .accessibilityHidden(true)
        Text(group.name).font(face(14, .medium))
        Text("× \(group.count)").small().accessibilityLabel("Liczba pozycji \(group.count)")
        Spacer()
        if comparable {
          Text(delta(old.map { group.bytes - $0.bytes })).font(face(13))
            .foregroundStyle(CarePalette.secondary)
        }
        Text(bytes(group.bytes)).font(face(14, .semibold)).frame(width: 112, alignment: .trailing)
      }.monospacedDigit().padding(.vertical, 10)
    }
  }

  private var docker: some View {
    Panel("Silnik Docker Desktop", "shippingbox") {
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
            Text(row.size).frame(width: 120, alignment: .trailing)
            Text(row.potential).frame(width: 180, alignment: .trailing)
          }.font(face(13)).monospacedDigit()
        }
        Text("Dane silnika mieszczą się na dysku maszyny. Wolumeny mogą zawierać bazy danych.")
          .small()
      } else {
        Text("Silnik jest niedostępny. Plik dysku maszyny może być widoczny w wynikach skanu.")
          .small()
      }
      Button("Odśwież statystyki Dockera") { refresh += 1 }
        .buttonStyle(.link).foregroundStyle(CarePalette.blue).font(face(13)).disabled(reading).help(
          "Odczytaj docker system df")
    }.task(id: refresh) {
      guard !m.isPreview else {
        reading = false
        return
      }
      reading = true
      let result = await Task.detached(priority: .utility) { LocalTools.docker() }.value
      guard !Task.isCancelled else { return }
      dockerRows = result
      reading = false
    }
  }
}

struct BackupsPanel: View {
  @EnvironmentObject private var m: Monitor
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
      guard !m.isPreview else {
        reading = false
        return
      }
      reading = true
      let result = await Task.detached(priority: .utility) { LocalTools.backups() }.value
      guard !Task.isCancelled else { return }
      backups = result
      reading = false
    }
  }
}
