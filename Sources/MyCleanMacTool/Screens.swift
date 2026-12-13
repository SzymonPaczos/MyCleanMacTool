import AppKit
import SwiftUI

struct FolderLine: View {
  let entry: Entry
  var change: Int64? = nil
  var warning = false
  var status: ReadStatus? = nil
  var action: () -> Void
  @State private var hovering = false

  private func reveal() {
    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
  }

  var body: some View {
    HStack(spacing: 12) {
      Button(action: action) {
        HStack(spacing: 14) {
          Image(systemName: warning ? "exclamationmark.triangle" : "folder")
            .font(.system(size: 17)).foregroundStyle(warning ? Color.amber : CarePalette.blue)
            .frame(width: 36, height: 36)
            .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 10))
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 3) {
            Text(entry.name).font(face(14, .semibold)).lineLimit(1).truncationMode(.middle)
            Text(short(entry.path)).font(face(12)).foregroundStyle(CarePalette.secondary)
              .lineLimit(1).truncationMode(.middle)
          }
          Spacer(minLength: 4)
          VStack(alignment: .trailing, spacing: 3) {
            Text(
              status?.rawValue
                ?? (warning && entry.files == 0
                  ? "Niepełny" : (warning ? "≥ " : "") + bytes(entry.bytes))
            )
            .font(face(14, .semibold)).foregroundStyle(warning ? Color.amber : CarePalette.figure)
            if let change {
              Text(delta(change)).font(face(12)).foregroundStyle(CarePalette.blue)
            }
          }.monospacedDigit().fixedSize()
        }.contentShape(Rectangle())
      }.buttonStyle(.plain).help(entry.path)
      Button(action: reveal) {
        Image(systemName: "magnifyingglass").foregroundStyle(CarePalette.secondary)
          .frame(width: 28, height: 28).contentShape(Rectangle())
      }.buttonStyle(.plain).help("Pokaż w Finderze")
        .accessibilityLabel("Pokaż w Finderze " + entry.name)
    }
    .padding(.horizontal, 6).padding(.vertical, 12)
    .background(hovering ? CarePalette.hover : Color.clear)
    .overlay(alignment: .bottom) { CarePalette.line.frame(height: 1) }
    .onHover { hovering = $0 }
    .contextMenu { Button("Pokaż w Finderze", action: reveal) }
  }
}

struct TimelineViewScreen: View {
  @EnvironmentObject var m: Monitor
  @Binding var hours: Int
  @State var limit = 50
  @State private var systemDetails = false

  var body: some View {
    let series = m.period(hours)
    DiskHeadline(
      label: "Monitoring", value: m.recording ? "Aktywny" : "Wstrzymany",
      detail: m.recording
        ? "Pomiar dysku co minutę · skan folderów co \(m.interval) min"
        : "Możesz odświeżyć odczyt bez zapisywania go w historii."
    ) {
      Button {
        m.tick()
      } label: {
        Label("Zmierz teraz", systemImage: "arrow.clockwise")
      }
      Button {
        m.setRecording(!m.recording)
      } label: {
        Label(m.recording ? "Wstrzymaj" : "Wznów", systemImage: m.recording ? "pause" : "play")
      }.buttonStyle(Action(prominent: true))
    }
    if let live = m.live {
      HStack(spacing: 10) {
        Text("Ostatni odczyt").font(face(14, .semibold))
        Text(stamp(live)).small()
        Spacer()
        Text(decimal(live.percent, 2) + "% zajęte · " + bytes(live.free) + " wolne")
          .font(face(13, .medium)).monospacedDigit()
      }
    }
    VStack(alignment: .leading, spacing: 16) {
      CarePalette.line.frame(height: 1)
      HStack {
        Text("Historia pomiarów").font(face(16, .semibold)).accessibilityAddTraits(.isHeader)
        Text(countLabel(series.count)).small()
        Spacer()
        Period(hours: $hours)
      }
      if series.isEmpty {
        Text(
          m.recording
            ? "Brak zapisanych pomiarów w tym okresie."
            : "Wznów monitoring, aby zapisywać kolejne pomiary."
        ).small()
      } else {
        Toggle("Pokaż miejsce na ważne zapisy i pamięć wymiany", isOn: $systemDetails)
          .toggleStyle(.checkbox).font(face(13))
        LazyVStack(spacing: 0) {
          reading(nil, previous: nil)
          ForEach(Array(series.indices.reversed().prefix(limit)), id: \.self) { i in
            reading(series[i], previous: i > 0 ? series[i - 1] : nil)
          }
        }
        if limit < series.count {
          Button("Pokaż kolejne \(min(50, series.count - limit))") { limit += 50 }
        }
      }
    }.onChange(of: hours) { _, _ in limit = 50 }
  }

  private func reading(_ sample: Sample?, previous: Sample?) -> some View {
    let change: String
    if let sample, let previous {
      change =
        sample.time - previous.time > DiskSwing.maximumGap
        ? "Przerwa" : delta(sample.used - previous.used)
    } else {
      change = sample == nil ? "Zmiana" : "—"
    }
    return HStack(spacing: 8) {
      Text(sample.map(stamp) ?? "Data i czas").frame(maxWidth: .infinity, alignment: .leading)
      Text(sample.map { decimal($0.percent, 3) + "%" } ?? "Zajętość")
        .frame(width: 80, alignment: .trailing)
      Text(sample.map { bytes($0.used) } ?? "Zajęte").frame(width: 85, alignment: .trailing)
      Text(sample.map { bytes($0.free) } ?? "Wolne").frame(width: 85, alignment: .trailing)
      if systemDetails {
        Text(sample.map { $0.important.map { bytes($0) } ?? "—" } ?? "Ważne zapisy")
          .frame(width: 95, alignment: .trailing)
        Text(sample.map { $0.swap.map { bytes($0) } ?? "—" } ?? "Wymiana")
          .frame(width: 82, alignment: .trailing)
      }
      Text(change).frame(width: 96, alignment: .trailing)
        .foregroundStyle(
          sample == nil || change == "Przerwa" ? CarePalette.secondary : CarePalette.blue)
    }
    .font(face(12, sample == nil ? .semibold : .regular)).monospacedDigit()
    .foregroundStyle(sample == nil ? CarePalette.secondary : CarePalette.ink)
    .lineLimit(1).minimumScaleFactor(0.82).padding(.vertical, 10)
    .overlay(alignment: .bottom) { CarePalette.line.frame(height: 1) }
    .accessibilityElement(children: .combine)
  }
}

struct Browser: View {
  private struct Location {
    let report: Report?
    let selected: String
  }

  var volume: String? = nil
  var mount: ExternalVolume? = nil
  @EnvironmentObject var m: Monitor
  @SessionWorkspace private var workspace
  @State private var stack = [Location]()
  @FocusState private var focused: String?

  var body: some View {
    let targetVolume = volume ?? m.live?.disk
    let browsing =
      m.running == .browse
      && (m.scanVolume?.uppercased() == targetVolume?.uppercased()
        || (volume == nil && m.scanVolume == nil))
    // A background read from another place must not replace the folder being viewed.
    let candidate = m.explorer.flatMap {
      workspace.visibleReport($0, external: volume, home: m.live?.disk, mount: mount)
    }
    let fallback = browsing ? nil : workspace.recall(volume: targetVolume)
    let report =
      candidate
      ?? fallback.flatMap {
        workspace.visibleReport($0, external: volume, home: m.live?.disk, mount: mount)
      }
    Group {
      if volume != nil && report == nil && !browsing && stack.isEmpty {
        Heading(
          "Brak wyniku dla tego dysku",
          "Wybierz folder na podłączonym dysku, aby sprawdzić jego zawartość.")
      } else {
        browser(report, browsing: browsing)
      }
    }
    .onChange(of: volume) { _, _ in stack.removeAll() }
    .onChange(of: mount?.url) { _, _ in stack.removeAll() }
    .onChange(of: focused) { _, path in
      guard let path else { return }
      if let report, report.entries.contains(where: { $0.path == path }) {
        workspace[folder: report].selected = path
      }
    }
  }

  @ViewBuilder private func browser(_ report: Report?, browsing: Bool) -> some View {
    let watched = m.snapshots.last.flatMap {
      volume == nil && !$0.reports.isEmpty && $0.reports.map(\.path) == m.paths ? $0 : nil
    }
    if report == nil && !browsing && watched == nil && stack.isEmpty {
      VStack(spacing: 0) {
        Image(systemName: "folder").font(.system(size: 34, weight: .medium))
          .foregroundStyle(CarePalette.blue).frame(width: 76, height: 76)
          .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
          .accessibilityHidden(true)
        Text("Sprawdź, co zajmuje miejsce").font(face(24, .bold)).tracking(-0.6)
          .padding(.top, 20).accessibilityAddTraits(.isHeader)
        Text(
          "Zobacz do 100 największych plików i podfolderów w wybranym folderze na Macu lub dysku zewnętrznym."
        )
        .font(face(14)).foregroundStyle(CarePalette.secondary).lineSpacing(3)
        .frame(maxWidth: 430).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
        choose.padding(.top, 24)
      }.multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 355)
    } else {
      DiskHeadline(
        label: report?.name ?? "Eksplorator folderów",
        value: report.map(size) ?? (browsing ? "Odczyt folderu…" : "Wybierz folder"),
        detail: report.map { short($0.path) }
          ?? (browsing
            ? "Trwa odczyt rozmiarów."
            : "Sprawdź do 100 największych plików i folderów na Macu lub dysku zewnętrznym.")
      ) {
        if !stack.isEmpty {
          Button(action: back) { Label("Wstecz", systemImage: "chevron.left") }
            .keyboardShortcut("[", modifiers: .command).disabled(browsing)
        }
        if let report {
          Button {
            m.scan(.browse, roots: [report.path], expectedVolume: report.volume)
          } label: {
            Label("Odśwież", systemImage: "arrow.clockwise")
          }.disabled(m.running != nil || !report.hasMeasurement)
        }
        if volume == nil { choose }
      }
    }
    if let report {
      contents(report)
    } else if !browsing, let last = watched {
      Panel("Obserwowane foldery", "folder") {
        Text("Ostatni skan · " + stamp(last.sample)).small()
        VStack(spacing: 0) {
          ForEach(last.reports) { r in
            FolderLine(
              entry: Entry(path: r.path, bytes: r.bytes, files: r.files),
              warning: r.skipped > 0 || !r.hasMeasurement, status: r.rootStatus
            ) {
              stack.append(Location(report: nil, selected: r.path))
              workspace.watchedSelection = r.path
              m.explorer = r
            }.focused($focused, equals: r.path).background(
              highlight(r.path, workspace.watchedSelection))
          }
        }
      }
    }
  }

  private var choose: some View {
    Button {
      if let path = m.choose() {
        stack.removeAll()
        m.scan(.browse, roots: [path])
      }
    } label: {
      Label("Wybierz folder…", systemImage: "folder")
    }.buttonStyle(Action(prominent: true)).disabled(m.running != nil).keyboardShortcut("o")
  }

  private func back() {
    guard let location = stack.popLast() else { return }
    m.explorer = location.report
    if location.report == nil { workspace.forget(volume: m.live?.disk) }
    focused = location.selected
  }

  private func highlight(_ path: String, _ selected: String?) -> Color {
    selected == path ? CarePalette.tile : .clear
  }

  private func size(_ report: Report) -> String {
    if let status = report.rootStatus { return status.rawValue }
    if !report.hasMeasurement { return "Brak odczytu" }
    return (report.skipped > 0 ? "≥ " : "") + bytes(report.bytes)
  }

  @ViewBuilder private func contents(_ report: Report) -> some View {
    let state = workspace[folder: report]
    let query = state.query
    let entries = report.entries.filter {
      query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)
    }
    let base = m.snapshots.dropLast().last?.reports.first {
      report.comparable && $0.comparable && $0.scopeKey == report.scopeKey
        && $0.path == report.path && $0.volume == report.volume
    }
    VStack(alignment: .leading, spacing: 14) {
      CarePalette.line.frame(height: 1)
      if !report.hasMeasurement {
        Text("Sprawdź zakres w Dostępach. Ręczne otwarcie folderu może wywołać pytanie macOS.")
          .font(face(13)).foregroundStyle(Color.amber)
      } else {
        HStack {
          Text("Największe pozycje").font(face(16, .semibold))
          if !report.entries.isEmpty { Text("Na liście · \(report.entries.count)").small() }
          Spacer()
          TextField(
            "Filtruj 100 największych pozycji",
            text: Binding(
              get: { workspace[folder: report].query },
              set: { workspace[folder: report].query = $0 }
            )
          )
          .textFieldStyle(.roundedBorder).frame(width: 250)
          .accessibilityLabel("Filtruj 100 największych pozycji")
        }
        Text("Plików w skanie · \(report.files)").small()
      }
      omissions(report.skipped, report.errors)
      if report.hasMeasurement {
        if entries.isEmpty {
          if !query.isEmpty {
            HStack {
              Text("Brak wyników na tej liście.").small()
              Button("Wyczyść filtr") { workspace[folder: report].query = "" }
            }
          } else {
            Text(report.skipped > 0 ? "Brak odczytanych pozycji." : "Brak plików w tym folderze.")
              .small()
          }
        } else {
          LazyVStack(spacing: 0) {
            ForEach(entries) { entry in
              let prior = base?.entries.first(where: { $0.path == entry.path })
              FolderLine(entry: entry, change: prior.map { entry.bytes - $0.bytes }) {
                open(entry, in: report)
              }.focused($focused, equals: entry.path).background(
                highlight(entry.path, state.selected))
            }
          }
        }
      }
    }
  }

  private func open(_ entry: Entry, in report: Report) {
    guard report.hasMeasurement else { return }
    workspace[folder: report].selected = entry.path
    var folder: ObjCBool = false
    if FileManager.default.fileExists(atPath: entry.path, isDirectory: &folder), folder.boolValue {
      guard m.running == nil else {
        m.message = "Zaczekaj na ukończenie bieżącego skanu lub go anuluj."
        return
      }
      stack.append(Location(report: report, selected: entry.path))
      m.scan(.browse, roots: [entry.path], expectedVolume: report.volume)
    } else {
      NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
    }
  }
}

@ViewBuilder func omissions(_ count: Int, _ errors: [String]) -> some View {
  if count > 0 {
    DisclosureGroup("Pominięte pozycje · \(count)") {
      ForEach(errors.indices, id: \.self) { i in
        Text(errors[i]).small().textSelection(.enabled).frame(
          maxWidth: .infinity, alignment: .leading)
      }
    }.foregroundStyle(Color.amber)
  }
}

struct Diagnostics: View {
  @Binding var page: Page
  @EnvironmentObject var m: Monitor
  @State private var showBackups = false

  var body: some View {
    ScanHistory(page: $page)
    VStack(alignment: .leading, spacing: 14) {
      CarePalette.line.frame(height: 1)
      HStack {
        Text("Bieżący pomiar macOS").font(face(16, .semibold)).accessibilityAddTraits(.isHeader)
        if let point = m.live { Text(stamp(point)).small() }
        Spacer()
        Button("Odśwież pomiar") { m.tick() }
      }
      if let point = m.live {
        equation("Wolne teraz · \(decimal(point.percent, 2))% zajęte", bytes(point.free))
        DisclosureGroup("Miejsce na ważne zapisy i pamięć wymiany") {
          VStack(alignment: .leading, spacing: 10) {
            if let available = point.important,
              let difference = CapacityEstimate(sample: point).difference
            {
              let occupied = 100 * (1 - Double(available) / Double(max(1, point.total)))
              equation(
                "Dostępne dla ważnych zapisów · \(decimal(occupied,2))% zajęte",
                bytes(available), CarePalette.blue)
              equation("Różnica względem wolnego miejsca", delta(difference))
              Text(
                "To szacunek macOS. Różnica nie określa rozmiaru migawek ani gwarantowanego odzysku."
              ).small()
            } else {
              Text("macOS nie podał szacunku dla ważnych zapisów.").small()
            }
            equation("Pamięć wymiany", point.swap.map { bytes($0) } ?? "—")
          }.padding(.top, 10)
        }
      }
      DisclosureGroup("Migawki Time Machine", isExpanded: $showBackups) {
        if showBackups { BackupsPanel().padding(.top, 8) }
      }
    }
  }
}

struct ScanHistory: View {
  @Binding var page: Page
  @EnvironmentObject var m: Monitor
  @SessionWorkspace private var workspace

  var body: some View {
    // Pair adjacent scans before applying filters so a changed scope never bridges a gap.
    let pairs = m.snapshots.indices.dropFirst().reversed().filter { i in
      matches(m.snapshots[i]) && matches(m.snapshots[i - 1])
    }.prefix(40)
    let latest = m.snapshots.last.flatMap { matches($0) ? $0 : nil }
    let current = pairs.first.flatMap { $0 == m.snapshots.count - 1 ? $0 : nil }
    let index =
      workspace.diagnosticEnd.flatMap { time in
        pairs.first { m.snapshots[$0].sample.time == time }
      } ?? current
    let before = index.map { m.snapshots[$0 - 1] }
    let after = index.map { m.snapshots[$0] } ?? latest
    let swing = before.flatMap { a in
      after.map { b in DiskSwing(start: a.sample, end: b.sample, before: a, after: b) }
    }
    DiskHeadline(
      label: "Niewyjaśniona zmiana",
      value: swing?.residual.map { delta($0) }
        ?? (swing == nil ? "Brak porównania" : "Brak bilansu"),
      detail: description(before, after)
    ) {
      if pairs.count > 1 || (!pairs.isEmpty && current == nil) {
        Menu {
          Button("Najnowszy skan") { workspace.diagnosticEnd = nil }
          Divider()
          ForEach(pairs, id: \.self) { i in
            let a = m.snapshots[i - 1].sample
            let b = m.snapshots[i].sample
            Button {
              workspace.diagnosticEnd = b.time
            } label: {
              let title = stamp(a) + " → " + stamp(b) + "   " + delta(b.used - a.used)
              if i == index { Label(title, systemImage: "checkmark") } else { Text(title) }
            }
          }
        } label: {
          Label("Wybierz okres", systemImage: "clock")
        }.fixedSize()
      }
      if m.paths.isEmpty {
        Button("Wybierz foldery") { page = .settings }.buttonStyle(Action(prominent: true))
      } else {
        Button {
          workspace.diagnosticEnd = nil
          m.scan(.watch, roots: m.paths)
        } label: {
          Label("Zmierz foldery", systemImage: "arrow.clockwise")
        }.buttonStyle(Action(prominent: true)).disabled(m.running != nil)
      }
    }

    if let after {
      VStack(alignment: .leading, spacing: 12) {
        CarePalette.line.frame(height: 1)
        if let swing {
          HStack(spacing: 18) {
            metric("Zmiana na dysku", delta(swing.change))
            metric("Odczytane foldery", delta(swing.folderChange))
            let earlier = before?.reports.reduce(0) { $0 + $1.skipped } ?? 0
            let later = after.reports.reduce(0) { $0 + $1.skipped }
            metric("Pominięcia przed i po", "\(earlier) → \(later)")
          }
          if let note = swing.limitation {
            Label(note, systemImage: "info.circle").font(face(13)).foregroundStyle(Color.amber)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        let changes = Dictionary(
          after.changes(from: before), uniquingKeysWith: { first, _ in first })
        ForEach(after.reports) { report in
          reportRow(report, previous: before, change: changes[report.path])
        }
        if let before {
          DisclosureGroup("Jak czytać bilans?") {
            VStack(alignment: .leading, spacing: 8) {
              Text(
                "Od zmiany na dysku odejmujemy zmianę w obserwowanych folderach. Porównanie wymaga zgodnych zakresów i kompletnych skanów."
              ).small()
              Text("Pamięć wymiany i miejsce na ważne zapisy pokazujemy osobno.").small()
              if let old = before.sample.swap, let new = after.sample.swap {
                equation("Zmiana pamięci wymiany", delta(new - old))
              }
              if let old = before.sample.important, let new = after.sample.important {
                equation("Zmiana miejsca na ważne zapisy", delta(new - old))
              }
            }.padding(.top, 10)
          }
        }
      }
    }
  }

  private func matches(_ snapshot: Snapshot) -> Bool {
    snapshot.reports.map(\.path) == m.paths && snapshot.sample.disk == m.live?.disk
  }

  private func description(_ before: Snapshot?, _ after: Snapshot?) -> String {
    if m.paths.isEmpty { return "Wybierz obserwowane foldery w Ustawieniach." }
    guard let after else { return "Do porównania potrzeba dwóch skanów tych samych folderów." }
    guard let before else {
      return "Pierwszy skan · " + stamp(after.sample) + "   ·   Potrzebny jeszcze jeden skan."
    }
    return stamp(before.sample) + " → " + stamp(after.sample)
  }

  private func metric(_ name: String, _ amount: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(name).small()
      Text(amount).font(face(20, .semibold)).monospacedDigit()
    }.frame(maxWidth: .infinity, alignment: .leading)
  }

  private func reportRow(_ report: Report, previous: Snapshot?, change: Int64?) -> some View {
    let old = previous?.reports.first { $0.path == report.path }
    return VStack(alignment: .leading, spacing: 10) {
      CarePalette.line.frame(height: 1)
      HStack(spacing: 12) {
        Image(systemName: "folder").foregroundStyle(CarePalette.blue)
          .frame(width: 36, height: 36).background(
            CarePalette.tile, in: RoundedRectangle(cornerRadius: 10))
        VStack(alignment: .leading, spacing: 3) {
          Text(report.name).font(face(14, .semibold)).lineLimit(1).truncationMode(.middle)
          Text(short(report.path)).small().lineLimit(1).truncationMode(.middle).textSelection(
            .enabled)
        }
        Spacer()
        VStack(alignment: .trailing, spacing: 3) {
          Text(
            report.rootStatus?.rawValue
              ?? (report.hasMeasurement
                ? (report.skipped > 0 ? "≥ " : "") + bytes(report.bytes) : "Brak pomiaru")
          )
          .font(face(14, .semibold))
          if let change { Text(delta(change)).font(face(12)).foregroundStyle(CarePalette.blue) }
        }.fixedSize().monospacedDigit()
      }
      if let old, old.skipped > 0 || report.skipped > 0 {
        DisclosureGroup("Pominięcia w obu skanach") {
          VStack(alignment: .leading, spacing: 6) {
            errorExamples("Przed", old)
            errorExamples("Po", report)
          }.padding(.top, 8)
        }
      } else {
        omissions(report.skipped, report.errors)
      }
      if let old, old.comparable, report.comparable,
        old.scopeKey == report.scopeKey, old.volume == report.volume
      {
        let changes = report.entries.compactMap { entry -> (String, Int64)? in
          guard let earlier = old.entries.first(where: { $0.path == entry.path }),
            entry.bytes != earlier.bytes
          else { return nil }
          return (entry.name, entry.bytes - earlier.bytes)
        }.sorted { abs($0.1) > abs($1.1) }
        if !changes.isEmpty {
          DisclosureGroup("Największe zmiany w folderze") {
            VStack(alignment: .leading, spacing: 8) {
              ForEach(Array(changes.prefix(5)), id: \.0) { item in
                equation(item.0, delta(item.1), CarePalette.blue)
              }
              Text("Do pięciu pozycji odczytanych w obu skanach.").small()
            }.padding(.top, 8)
          }
        }
      }
    }
  }

  private func errorExamples(_ title: String, _ report: Report) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("\(title) · \(report.skipped)").font(face(13, .medium))
      ForEach(report.errors.indices, id: \.self) { index in
        Text(report.errors[index]).small().textSelection(.enabled)
      }
    }
  }
}
