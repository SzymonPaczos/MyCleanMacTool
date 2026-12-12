import AppKit
import SwiftUI

struct FolderLine: View {
  let entry: Entry
  var change: Int64? = nil
  var warning = false
  var action: () -> Void
  var body: some View {
    HStack(spacing: 12) {
      Button(action: action) {
        HStack(spacing: 12) {
          Image(systemName: warning ? "exclamationmark.triangle" : "folder")
            .foregroundStyle(warning ? Color.amber : Color.sky).frame(width: 26, height: 26)
            .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
          VStack(alignment: .leading, spacing: 2) {
            Text(entry.name).font(face(12, .semibold)).lineLimit(1).truncationMode(.middle)
            Text(short(entry.path)).font(.system(size: 10, design: .monospaced)).foregroundStyle(
              Color.sub
            ).lineLimit(1).truncationMode(.middle)
          }
          Spacer(minLength: 4)
          VStack(alignment: .trailing, spacing: 3) {
            if let change {
              Text(delta(change)).foregroundStyle(change >= 0 ? Color.gold : Color.sky)
            }
            Text(
              warning && entry.files == 0 ? "Niepełny" : (warning ? "≥ " : "") + bytes(entry.bytes)
            ).foregroundStyle(Color.sub)
          }.font(face(12, .semibold))
        }.contentShape(Rectangle())
      }.buttonStyle(.plain).help(entry.path)
      Button {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
      } label: {
        Image(systemName: "magnifyingglass").foregroundStyle(Color.sub)
      }
      .buttonStyle(.plain).help("Pokaż w Finderze")
    }.padding(.vertical, 9).overlay(alignment: .bottom) { Color.edge.frame(height: 1) }
  }
}

struct TimelineViewScreen: View {
  @EnvironmentObject var m: Monitor
  @Binding var hours: Int
  @State var limit = 50
  var body: some View {
    let series = m.period(hours)
    HStack(alignment: .bottom) {
      Heading(
        "Monitoring ciągły",
        m.recording
          ? "Co minutę podczas pracy aplikacji. Przerwy w odczycie tworzą luki."
          : "Pomiary są wstrzymane.")
      Period(hours: $hours)
    }
    Trend(points: series).frame(height: 265)
    HStack {
      Button(m.recording ? "Wstrzymaj monitoring" : "Wznów monitoring") {
        m.setRecording(!m.recording)
      }
      Button("Zmierz teraz") { m.tick() }
      Spacer()
      Text("\(countLabel(series.count)) w okresie").small()
    }
    Panel("Historia odczytów", "clock") {
      if series.isEmpty {
        Text("Brak zapisanych próbek.").foregroundStyle(Color.sub)
      } else {
        HStack {
          Text("Data i czas").frame(maxWidth: .infinity, alignment: .leading)
          ForEach(["Zajętość", "Wolne", "Ważne zapisy", "Swap", "Zmiana zajętości"], id: \.self) {
            Text($0).frame(width: 110, alignment: .trailing)
          }
        }.small()
        LazyVStack(spacing: 10) {
          ForEach(Array(series.indices.reversed().prefix(limit)), id: \.self) { i in
            let s = series[i]
            let gap = i > 0 && s.time - series[i - 1].time > 105
            HStack {
              Text(stamp(s)).frame(maxWidth: .infinity, alignment: .leading)
              Text(decimal(s.percent, 3) + "%").frame(width: 110, alignment: .trailing)
              Text(bytes(s.free)).foregroundStyle(Color.sky).frame(width: 110, alignment: .trailing)
              Text(s.important.map { bytes($0) } ?? "—").frame(width: 110, alignment: .trailing)
              Text(s.swap.map { bytes($0) } ?? "—").frame(width: 110, alignment: .trailing)
              Text(gap ? "Przerwa" : i == 0 ? "—" : delta(s.used - series[i - 1].used))
                .foregroundStyle(Color.gold).frame(width: 110, alignment: .trailing)
            }.font(.system(size: 12, design: .monospaced))
          }
        }
        if limit < series.count { Button("Pokaż kolejne 50") { limit += 50 } }
      }
    }
  }
}

struct Browser: View {
  @EnvironmentObject var m: Monitor
  @State private var stack = [Report]()
  @State private var query = ""
  var body: some View {
    Heading(
      "Eksplorator folderów",
      "Odczytaj największe pozycje, wejdź do podfolderu lub pokaż plik w Finderze.")
    HStack {
      Button("Wybierz folder…") {
        if let path = m.choose() {
          stack = []
          query = ""
          m.scan(.browse, roots: [path])
        }
      }.buttonStyle(Action(prominent: true))
      if !stack.isEmpty {
        Button("Wstecz") {
          m.explorer = stack.popLast()
          query = ""
        }
      }
      if let r = m.explorer { Button("Przeskanuj ponownie") { m.scan(.browse, roots: [r.path]) } }
    }.disabled(m.running != nil)
    if let r = m.explorer {
      Panel(r.name, "folder") {
        Text(short(r.path)).small().textSelection(.enabled)
        equation("Alokacja plików • \(r.files) pozycji", bytes(r.bytes))
        omissions(r.skipped, r.errors)
        TextField("Filtruj 100 największych pozycji", text: $query).textFieldStyle(.roundedBorder)
        let previous = m.snapshots.last { snap in
          snap.reports.contains(where: { $0.path == r.path && $0.volume == r.volume })
        }
        let base = m.snapshots.dropLast().last?.reports.first(where: {
          $0.path == r.path && $0.volume == r.volume
        })
        let entries = r.entries.filter {
          query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)
        }
        if entries.isEmpty { Text("Brak pozycji do pokazania.").small() }
        LazyVStack(spacing: 0) {
          ForEach(entries) { entry in
            let prior = base?.entries.first(where: { $0.path == entry.path })
            FolderLine(
              entry: entry, change: previous == nil ? nil : prior.map { entry.bytes - $0.bytes }
            ) {
              var folder: ObjCBool = false
              if FileManager.default.fileExists(atPath: entry.path, isDirectory: &folder),
                folder.boolValue
              {
                if m.running == nil {
                  stack.append(r)
                  query = ""
                  m.scan(.browse, roots: [entry.path])
                }
              } else {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
              }
            }
          }
        }
      }
    } else if let last = m.snapshots.last, last.reports.map(\.path) == m.paths {
      Panel("Ostatni odczyt obserwowanych folderów", "folder") {
        ForEach(last.reports) { r in
          FolderLine(
            entry: Entry(path: r.path, bytes: r.bytes, files: r.files), warning: r.skipped > 0
          ) { m.explorer = r }
        }
      }
    } else {
      Panel("Odczyt metadanych", "info.circle") {
        Text(
          "Wybierz folder na Macu lub dysku zewnętrznym. Zobaczysz 100 największych plików i folderów w tej lokalizacji. Wielkość na dysku może różnić się od możliwego odzysku."
        ).foregroundStyle(Color.sub)
      }
    }
  }
}

@ViewBuilder func omissions(_ count: Int, _ errors: [String]) -> some View {
  if count > 0 {
    DisclosureGroup("Niepełny odczyt • pominięto \(count). Pokaż przykłady") {
      ForEach(errors.indices, id: \.self) { i in
        Text(errors[i]).small().textSelection(.enabled).frame(
          maxWidth: .infinity, alignment: .leading)
      }
    }.foregroundStyle(Color.amber)
  }
}

struct Diagnostics: View {
  @EnvironmentObject var m: Monitor
  @State var details = "Trwa odczyt…"
  @State var pick = 0
  var body: some View {
    Heading("Diagnostyka zmian", "Porównaj miary macOS i sprawdź, które foldery zmieniły rozmiar.")
    if let s = m.live {
      Panel("Dostępność miejsca", "internaldrive") {
        equation("Wolne teraz • \(decimal(s.percent,2))% zajęte", bytes(s.free), .sky)
        if let a = s.important {
          equation(
            "Dostępne dla ważnych zapisów • \(decimal(100*(1-Double(a)/Double(s.total)),2))% zajęte",
            bytes(a), .gold)
          equation("Różnica oszacowań", bytes(a - s.free))
        }
        Text(
          "Na wykresie używamy pojemności pomniejszonej o bieżące wolne miejsce. System może udostępnić więcej na ważny zapis. Różnica nie jest obietnicą odzysku ani miarą samych migawek."
        ).small()
        Divider()
        Text(details).font(face(12)).textSelection(.enabled)
        Text(
          "Migawki mogą utrzymywać usunięte bloki. Rozmiar pamięci wymiany dotyczy całego systemu. Samo ich występowanie nie dowodzi przyczyny zmiany."
        ).small()
        Button("Odśwież diagnostykę") {
          m.tick()
          pick += 1
        }
      }.task(id: pick) {
        let task = Task.detached(priority: .utility) { () -> String in
          let p = Process()
          let pipe = Pipe()
          p.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
          p.arguments = ["listlocalsnapshots", "/"]
          p.standardOutput = pipe
          p.standardError = FileHandle.nullDevice
          var text = "Migawki lokalne • odczyt niedostępny"
          if (try? p.run()) != nil {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            if p.terminationStatus == 0 {
              let list = String(decoding: data, as: UTF8.self).split(separator: "\n").filter {
                $0.hasPrefix("com.apple.TimeMachine.")
              }
              text = "Lokalne migawki Time Machine • \(list.count)"
              if let last = list.sorted().last { text += "\n\(last)" }
            }
          }
          var mem = xsw_usage()
          var size = MemoryLayout<xsw_usage>.size
          if sysctlbyname("vm.swapusage", &mem, &size, nil, 0) == 0 {
            text += "\nW użyciu w pamięci wymiany • \(bytes(Int64(mem.xsu_used)))"
          }
          return text
        }
        details = await task.value
      }
    }
    Panel("Ostatni skan folderów", "folder") {
      if let snap = m.snapshots.last, snap.reports.map(\.path) == m.paths {
        let base = m.snapshots.dropLast().last
        let diffs = Dictionary(uniqueKeysWithValues: snap.changes(from: base))
        Text((base.map { stamp($0.sample) + "  →  " } ?? "") + stamp(snap.sample)).small()
        ForEach(snap.reports) { r in
          VStack(alignment: .leading, spacing: 6) {
            equation(
              short(r.path),
              r.volume.isEmpty ? "Brak dostępu" : bytes(r.bytes) + "    " + delta(diffs[r.path]))
            omissions(r.skipped, r.errors)
            if let old = base?.reports.first(where: { $0.path == r.path && $0.volume == r.volume })
            {
              let changes = r.entries.compactMap { e -> (String, Int64)? in
                guard let o = old.entries.first(where: { $0.path == e.path }), e.bytes != o.bytes
                else { return nil }
                return (e.name, e.bytes - o.bytes)
              }.sorted { abs($0.1) > abs($1.1) }
              ForEach(Array(changes.prefix(5)), id: \.0) { c in
                equation("    " + c.0, delta(c.1), .gold)
              }
            }
          }
        }
        Text(
          "Pod folderem pokazujemy do pięciu największych zmian pozycji obecnych w obu zestawieniach. Nowe lub brakujące wpisy nie mają wiarygodnej wartości początkowej."
        ).small()
      } else {
        Text("Wybierz foldery w ustawieniach i wykonaj dwa odczyty.").foregroundStyle(Color.sub)
      }
      Button("Zmierz foldery teraz") { m.scan(.watch, roots: m.paths) }.disabled(
        m.paths.isEmpty || m.running != nil)
    }
    ScanHistory()
  }
}

struct ScanHistory: View {
  @EnvironmentObject var m: Monitor
  var body: some View {
    let scans = m.snapshots.filter {
      $0.reports.map(\.path) == m.paths && $0.sample.disk == m.live?.disk
    }
    if scans.count > 1 {
      Panel("Co zmieniało się między skanami?", "clock.arrow.circlepath") {
        Text(
          "Rozwiń przedział, aby zobaczyć zmiany. Pamięć wymiany może rosnąć równocześnie z plikami. Jej zmiany nie są dodawane do bilansu."
        ).small()
        ForEach(Array(scans.indices.dropFirst().reversed().prefix(40)), id: \.self) { i in
          let a = scans[i - 1]
          let b = scans[i]
          DisclosureGroup {
            VStack(spacing: 8) {
              ForEach(b.changes(from: a), id: \.0) { change in
                equation(short(change.0), delta(change.1))
              }
              equation("Niewyjaśnione", delta(b.residual(from: a)), .amber)
              if let old = a.sample.swap, let new = b.sample.swap {
                equation("Zmiana pamięci wymiany", delta(new - old), .sky)
              }
              if let old = a.sample.important, let new = b.sample.important {
                equation("Zmiana miejsca na ważne zapisy", delta(new - old), .sky)
              }
            }.padding(12).box(.canvas)
          } label: {
            equation(
              stamp(a.sample) + " → " + stamp(b.sample), delta(b.sample.used - a.sample.used), .gold
            )
          }
        }
      }
    }
  }
}

struct ArchiveScreen: View {
  @EnvironmentObject var m: Monitor
  @State var query = ""
  @State var limit = 100
  var body: some View {
    Heading(
      "Zewnętrzne archiwum",
      "Plan według rozszerzeń. Oryginalne ścieżki pozostają wewnątrz proponowanych kategorii.")
    HStack {
      Button("Zaproponuj porządek…") {
        if let path = m.choose() {
          query = ""
          limit = 100
          m.scan(.archive, roots: [path])
        }
      }.buttonStyle(Action(prominent: true)).disabled(m.running != nil)
      if m.archive != nil { Button("Eksportuj plan JSON…") { m.exportPlan() } }
    }
    if let a = m.archive {
      Panel("Podgląd planu", "externaldrive") {
        Text(short(a.root)).small()
        equation("Propozycje", String(a.proposed), .gold)
        equation("Pozostaw lub sprawdź", String(a.rows.count - a.proposed))
        omissions(a.skipped, a.errors)
        TextField("Szukaj w ścieżkach i kategoriach", text: $query).textFieldStyle(.roundedBorder)
        let rows = a.rows.filter {
          query.isEmpty || $0.source.localizedCaseInsensitiveContains(query)
            || $0.reason.localizedCaseInsensitiveContains(query)
        }
        LazyVStack(alignment: .leading, spacing: 10) {
          ForEach(Array(rows.prefix(limit).enumerated()), id: \.offset) { _, r in
            VStack(alignment: .leading, spacing: 3) {
              Text(r.source).textSelection(.enabled)
              Text(r.target.map { "→ " + $0 } ?? r.reason).font(face(11)).foregroundStyle(
                r.target == nil ? Color.sub : Color.sky)
            }
            Divider()
          }
        }
        if limit < rows.count { Button("Pokaż kolejne 100") { limit += 100 } }
      }
    } else {
      Panel("Zanim zaczniesz", "info.circle") {
        Text(
          "Wskaż folder na zamontowanym dysku. Sprawdzimy nazwy i metadane do 100 000 pozycji bez otwierania treści dokumentów. Możesz przerwać skan na pasku stanu."
        )
        Text(
          "To wstępna propozycja. Nie wszystkie zależności między plikami można wykryć po nazwie. Żadna operacja przenoszenia ani usuwania nie zostanie wykonana."
        ).foregroundStyle(Color.sub)
      }
    }
  }
}
