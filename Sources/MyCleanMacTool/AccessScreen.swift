import AppKit
import Photos
import SwiftUI

// A failed settings launch, a detour to another app, or leaving the guide cancels the retry.
enum AccessRetry {
  case idle
  case waiting(Area, launchBy: Date = Date().addingTimeInterval(15))
  case visited(Area)

  mutating func activated(bundleID: String?, isSelf: Bool, now: Date = Date()) {
    guard !isSelf else { return }
    guard bundleID == "com.apple.systempreferences" else {
      self = .idle
      return
    }
    // Limit only the time to launch Settings. The user can stay there as long as needed.
    if case .waiting(let area, let deadline) = self {
      self = now <= deadline ? .visited(area) : .idle
    }
  }

  mutating func consume(visible: Bool) -> Area? {
    defer { self = .idle }
    guard visible, case .visited(let area) = self else { return nil }
    return area
  }
}

private enum AccessStep: Hashable {
  case folder(Area)
  case photos
  case external

  static let folders: [Area] = [.downloads, .desktop, .documents, .pictures, .movies, .music]
  static let tools: [Area] = [
    .docker, .developer, .caches, .logs, .cloud, .icloud, .trash, .library,
  ]
  static let steps =
    folders.map(AccessStep.folder) + [.photos] + tools.map(AccessStep.folder) + [.external]

  var title: String {
    switch self {
    case .folder(let area): area.title
    case .photos: "Biblioteka Zdjęć"
    case .external: "Dyski zewnętrzne i sieciowe"
    }
  }
}

struct AccessScreen: View {
  @EnvironmentObject var m: Monitor
  @ObservedObject var access: AccessCenter
  @Binding var page: Page
  @Environment(\.scenePhase) private var phase
  @AppStorage("accessGuideIndex") private var index = 0
  @AppStorage("accessGuidePaused") private var paused = false
  @State private var counting = false
  @State private var readingExternal = false
  @State private var retry = AccessRetry.idle

  private var busy: Bool { counting || readingExternal || access.checking != nil }
  private var position: Int { min(max(index, 0), AccessStep.steps.count - 1) }
  private var current: AccessStep { AccessStep.steps[position] }
  private var last: Bool { position == AccessStep.steps.count - 1 }

  private func openSettings(_ pane: String, retrying area: Area? = nil) {
    retry = area.map { .waiting($0) } ?? .idle
    if !access.privacy(pane) {
      retry = .idle
      m.message =
        "Otwórz Ustawienia systemowe → Prywatność i ochrona. Po zmianie dostępu wróć tutaj i ponów test ręcznie."
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Heading(
        "Dostępy na tym Macu",
        "Każdy dostęp jest opcjonalny. Pomiar zajętości całego dysku działa niezależnie od wyboru folderów."
      )
      summary
      if paused {
        fullList
      } else {
        guide
      }
      HStack {
        Button("Ustawienia skanu") { page = .settings }
        Button("Zmierz w tym zakresie") { m.scan(.watch, roots: m.paths) }
          .disabled(m.running != nil || m.paths.isEmpty || busy)
        Spacer()
        Text(
          m.recording ? "Dysk co minutę • foldery co \(m.interval) min" : "Monitoring wstrzymany"
        ).small()
      }
    }
    .onAppear { access.refresh() }
    .onDisappear { retry = .idle }
    .onChange(of: page) { _, value in if value != .access { retry = .idle } }
    .onChange(of: index) { _, _ in retry = .idle }
    .onChange(of: paused) { _, _ in retry = .idle }
    .onReceive(
      NSWorkspace.shared.notificationCenter.publisher(
        for: NSWorkspace.didActivateApplicationNotification)
    ) { event in
      guard let app = event.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
      else { return }
      retry.activated(
        bundleID: app.bundleIdentifier,
        isSelf: app.processIdentifier == ProcessInfo.processInfo.processIdentifier)
    }
    .onChange(of: phase) { _, value in
      guard value == .active else { return }
      access.refresh()
      // Consume before probing. A system prompt may deactivate and reactivate the scene.
      if let area = retry.consume(visible: page == .access), paused || current == .folder(area) {
        check(area)
      }
    }
  }

  private var summary: some View {
    let states = Area.allCases.map { access.states[$0] ?? .unknown }
    let enabled = states.filter { $0 == .enabled }.count
    let failures = states.filter { $0 == .denied || $0 == .missing || $0 == .unavailable }.count
    let skipped = states.filter { $0 == .skipped }.count
    let tested = enabled + failures
    return Panel("Zakres monitoringu", "internaldrive") {
      HStack {
        Label(
          access.diskOK ? "Pojemność dysku dostępna" : "Odczyt dysku niedostępny",
          systemImage: access.diskOK ? "checkmark.circle.fill" : "exclamationmark.triangle"
        ).foregroundStyle(access.diskOK ? Color.good : Color.amber)
        Spacer()
        Button("Przejdź do przeglądu") { page = .overview }.buttonStyle(Action(prominent: true))
      }
      HStack(spacing: 18) {
        statistic("Sprawdzone", "\(tested) z \(states.count)", .ink)
        statistic("Włączone", "\(enabled)", .good)
        statistic("Brak odczytu", "\(failures)", failures > 0 ? .amber : .sub)
        statistic("Pominięte", "\(skipped)", .sub)
        statistic("Do sprawdzenia", "\(states.count - tested - skipped)", .sky)
      }
      Text(
        "Liczby dotyczą folderów. Pokazujemy ostatni wynik testu, bo zgoda w macOS mogła się zmienić. Zdjęcia i dyski zewnętrzne sprawdzisz osobno."
      ).small()
      if m.paths != [Monitor.home] {
        Text(
          "Obserwujesz wybrane katalogi. Zgoda na odczyt nie rozszerza listy folderów z ustawień skanu."
        ).small()
      }
    }
  }

  private func statistic(_ label: String, _ value: String, _ tint: Color) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(label).small()
      Text(value).font(face(16, .semibold)).foregroundStyle(tint)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }

  private var guide: some View {
    Panel("Przewodnik • krok \(position + 1) z \(AccessStep.steps.count)", "hand.raised") {
      HStack {
        Picker("Przejdź do kroku", selection: $index) {
          ForEach(AccessStep.steps.indices, id: \.self) { i in
            Text("\(i + 1). \(AccessStep.steps[i].title)").tag(i)
          }
        }.frame(maxWidth: 410, alignment: .leading)
        Spacer()
        Button("Wstrzymaj i pokaż listę") { paused = true }
      }.disabled(busy)
      switch current {
      case .folder(let area):
        folderNotice
        row(area, guided: true)
        if area == .library || area == .trash { fullDiskHelp }
      case .photos:
        photos
      case .external:
        external
      }
      Divider()
      HStack {
        Button("Wstecz") { index = position - 1 }.disabled(position == 0)
        Spacer()
        Button(last ? "Zakończ i pokaż listę" : "Dalej • \(AccessStep.steps[position + 1].title)") {
          advance()
        }
      }.disabled(busy)
    }
  }

  private func advance() {
    if last { paused = true } else { index = position + 1 }
  }

  @ViewBuilder private var fullList: some View {
    HStack {
      Text("Wszystkie dostępy • przewodnik na kroku \(position + 1)").foregroundStyle(Color.sub)
      Spacer()
      Button("Wznów przewodnik") { paused = false }.disabled(busy)
    }
    Panel("Pliki i foldery", "folder.badge.questionmark") {
      folderNotice
      ForEach(AccessStep.folders) { area in row(area) }
    }
    Panel("Biblioteka Zdjęć", "photo.on.rectangle") { photos }
    Panel("Narzędzia, chmury i inne aplikacje", "externaldrive.badge.checkmark") {
      fullDiskHelp
      ForEach(AccessStep.tools) { area in row(area) }
    }
    Panel("Dyski zewnętrzne i sieciowe", "externaldrive") { external }
  }

  private var folderNotice: some View {
    Text(
      "Test odczytu listy plików może wywołać pytanie macOS. Udany test włącza ten zakres w skanie. Podfoldery mogą mieć własne ograniczenia."
    ).small()
  }

  @ViewBuilder private var fullDiskHelp: some View {
    Text(
      "Pełny dostęp do dysku jest opcjonalny. Jeśli potrzebujesz szerszego skanu, dodaj MyCleanMacTool w Ustawieniach systemowych → Prywatność i ochrona → Pełny dostęp do dysku. macOS może wymagać ponownego uruchomienia aplikacji."
    ).small()
    Button("Otwórz Pełny dostęp do dysku") {
      openSettings("AllFiles")
    }.disabled(busy)
  }

  @ViewBuilder private var photos: some View {
    HStack {
      Text("Biblioteka Zdjęć • opcjonalne").font(face(14, .semibold))
      Spacer()
      Text("Stan w macOS • \(photoStatus)").foregroundStyle(Color.sky)
    }
    Text(
      "Dostęp do biblioteki jest niezależny od folderu Obrazy. Na życzenie policzymy dostępne zdjęcia przez PhotoKit. macOS może zaproponować odczyt i zapis. Aplikacja niczego nie zmienia, a monitoring pomija pakiety .photoslibrary."
    ).small()
    HStack {
      if access.photos == .denied || access.photos == .restricted {
        Button("Ustawienia Zdjęć") {
          openSettings("Photos")
        }
      } else {
        Button(
          access.photos == .notDetermined
            ? "Poproś o dostęp i policz zdjęcia" : "Policz widoczne zdjęcia"
        ) {
          retry = .idle
          counting = true
          Task {
            await access.countPhotos()
            counting = false
          }
        }
      }
      if counting { ProgressView().controlSize(.small) }
      if let n = access.photoCount { Text("Widoczne zdjęcia • \(n)").small() }
    }.disabled(busy)
  }

  @ViewBuilder private var external: some View {
    Text(
      "Wskaż konkretny folder do sprawdzenia. Test nie uruchamia skanu i nie włącza monitorowania zewnętrznego dysku."
    ).small()
    HStack {
      Button("Wybierz i sprawdź…") {
        retry = .idle
        if let path = m.choose() {
          readingExternal = true
          access.external = "Sprawdzam…"
          Task {
            let status = await Task.detached { ReadStatus.check(path) }.value
            access.external = (path as NSString).lastPathComponent + " • " + status.rawValue
            readingExternal = false
          }
        }
      }
      Button("Zewnętrzne archiwum") { page = .archive }
      if let result = access.external { Text(result).small() }
    }.disabled(busy)
  }

  private var photoStatus: String {
    switch access.photos {
    case .notDetermined: "Nie pytano"
    case .authorized: "Pełny dostęp"
    case .limited: "Wybrane zdjęcia"
    case .denied: "Odmowa"
    case .restricted: "Ograniczenia systemowe"
    @unknown default: "Nieznany"
    }
  }

  private func check(_ area: Area) {
    retry = .idle
    Task {
      guard page == .access, phase == .active, !busy else { return }
      let before = access.scope.key
      await access.check(area)
      if access.scope.key != before { m.scopeChanged() }
    }
  }

  private func row(_ area: Area, guided: Bool = false) -> some View {
    let state: ReadStatus = access.checking == area ? .reading : access.states[area] ?? .unknown
    let success = state == .enabled
    let ready = state == .unknown || state == .skipped
    return VStack(alignment: .leading, spacing: 9) {
      Divider()
      HStack(spacing: 10) {
        Image(systemName: area.icon).frame(width: 22).foregroundStyle(Color.sky)
        Text(area.title).font(face(14, .semibold))
        Spacer()
        Text(ready || state == .reading ? state.rawValue : "Ostatnio • \(state.rawValue)")
          .font(face(12, .medium)).foregroundStyle(
            success ? Color.good : ready ? Color.sub : Color.amber)
        Button(ready ? "Sprawdź i włącz" : "Ponów test") { check(area) }
          .buttonStyle(Action(prominent: guided && !success))
        Button(
          success ? "Wyłącz" : state == .skipped ? "Cofnij" : guided ? "Pomiń i dalej" : "Pomiń"
        ) {
          retry = .idle
          access.set(state == .skipped ? .unknown : .skipped, for: area)
          if success { m.scopeChanged() } else if guided && state != .skipped { advance() }
        }
      }.disabled(busy)
      Text(area.reason).small()
      HStack {
        Text(short(area.probe(in: access.home))).font(.system(size: 11, design: .monospaced))
          .foregroundStyle(Color.sub).textSelection(.enabled)
        Spacer()
        if let date = access.checked[area.rawValue] {
          Text("Ostatni test • \(date.formatted(date: .abbreviated, time: .shortened))").small()
        }
      }
      if state == .unknown && access.checked[area.rawValue] != nil {
        Text(
          "Wynik dotyczy poprzedniej wersji aplikacji. Sprawdź odczyt ponownie, żeby włączyć zakres."
        ).small()
      } else if state == .unknown && access.evidence.contains(area) {
        Text("Widoczny w poprzednim skanie. Bieżący dostęp wymaga testu.").small()
      }
      if state == .denied || state == .unavailable {
        let full = area == .library || area == .trash
        Text(
          full
            ? "Sprawdź Pełny dostęp do dysku."
            : "Sprawdź MyCleanMacTool w Prywatność i ochrona → Pliki i foldery."
        ).small()
        HStack {
          Button("Ustawienia i ponowny test") {
            openSettings(full ? "AllFiles" : "FilesAndFolders", retrying: area)
          }.disabled(busy)
          Text("Po powrocie prosto do tej zakładki ponowimy tylko ten test.").small()
        }
      }
    }
  }
}
