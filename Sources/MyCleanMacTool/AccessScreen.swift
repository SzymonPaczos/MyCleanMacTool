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

// Optional checks don't change progress through the monitored folders.
enum AccessGuide {
  static let groups: [(title: String, folders: [Area])] = [
    ("Twoje foldery", [.downloads, .desktop, .documents, .pictures, .movies, .music]),
    ("Narzędzia deweloperskie", [.docker, .developer]),
    ("Dane systemu i aplikacji", [.caches, .logs, .library]),
    ("Chmura i kosz", [.cloud, .icloud, .trash]),
  ]
  static let order = groups.flatMap(\.folders)
  static func step(_ area: Area) -> Int { (order.firstIndex(of: area) ?? 0) + 1 }
  static func neighbor(_ area: Area, offset: Int) -> Area? {
    let i = step(area) - 1 + offset
    return order.indices.contains(i) ? order[i] : nil
  }
  static func resolved(_ states: [Area: ReadStatus]) -> Int {
    order.filter { area in
      switch states[area] ?? .unknown {
      case .unknown, .reading: false
      case .enabled, .denied, .unavailable, .skipped, .missing: true
      }
    }.count
  }

  static func previousChoice(_ index: Int) -> Area {
    // Older builds included PhotoKit between Music and Docker, and disks at the end.
    let old = [
      Area.downloads, .desktop, .documents, .pictures, .movies, .music, .pictures,
      .docker, .developer, .caches, .logs, .cloud, .icloud, .trash, .library,
    ]
    return old.indices.contains(index) ? old[index] : .downloads
  }
}

private enum OptionalCheck: String, CaseIterable {
  case photos = "Biblioteka Zdjęć"
  case full = "Pełny dostęp do dysku"
  case external = "Test wolumenu"
  var icon: String {
    switch self {
    case .photos: "photo.on.rectangle"
    case .full: "lock.shield"
    case .external: "externaldrive"
    }
  }
}

extension ReadStatus {
  fileprivate var symbol: String {
    switch self {
    case .unknown: "questionmark.circle"
    case .reading: "clock"
    case .enabled: "checkmark.circle.fill"
    case .denied: "lock.fill"
    case .missing: "folder.badge.questionmark"
    case .unavailable: "exclamationmark.triangle"
    case .skipped: "minus.circle"
    }
  }
  fileprivate var label: String {
    switch self {
    case .unknown: "Brak testu"
    case .enabled: "Udany odczyt"
    case .denied: "Odmowa"
    case .skipped: "Pominięty"
    default: rawValue
    }
  }

  fileprivate var colors: (fg: Int, bg: Int, bar: Int) {
    switch self {
    case .enabled: (0x1E6B34, 0xE3F3E7, 0x2F8A4A)
    case .denied, .unavailable: (0xA12A12, 0xFBE7E2, 0xC4462B)
    case .missing: (0x5B3FA0, 0xEEE9F8, 0x8A72C4)
    case .skipped: (0x7A4F00, 0xFDF1D6, 0xD9A23A)
    case .unknown: (0x55555B, 0xEDEDF0, 0xB4B4BB)
    case .reading: (0x0A55B3, 0xE8F0FC, 0x0A60C8)
    }
  }
}

private struct AccessEvent: Identifiable {
  let id = UUID()
  let date: Date
  let text: String
}

struct AccessScreen: View {
  @EnvironmentObject var m: Monitor
  @ObservedObject var access: AccessCenter
  @Binding var page: Page
  @Environment(\.scenePhase) private var phase
  @Environment(\.colorScheme) private var scheme
  @AppStorage("accessGuideArea") private var selection = ""
  @AppStorage("accessGuidePaused") private var paused = false
  @State private var extra: OptionalCheck?
  @State private var counting = false
  @State private var readingExternal = false
  @State private var retry = AccessRetry.idle
  @State private var events: [AccessEvent] = []
  private var busy: Bool { counting || readingExternal || access.checking != nil }
  private var selected: Area { Area(rawValue: selection) ?? .downloads }
  private var total: Int { AccessGuide.order.count }
  private var resolved: Int { AccessGuide.resolved(access.states) }
  private var step: Int { AccessGuide.step(selected) }

  private func openSettings(_ pane: String, retrying area: Area? = nil) {
    retry = area.map { .waiting($0) } ?? .idle
    if !access.privacy(pane) {
      retry = .idle
      m.message =
        "Otwórz Ustawienia systemowe → Prywatność i ochrona. Po zmianie dostępu wróć tutaj i ponów test ręcznie."
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 16) {
        Heading("Dostępy", "Sam wybierasz, które foldery uwzględnić. Każdy krok możesz pominąć.")
        Button("Przejdź do Auto Care") { page = .overview }.buttonStyle(.plain)
          .foregroundStyle(Color.actionTint)
        Button(m.running == .watch ? "Pokaż trwający skan" : "Skanuj Maca") {
          page = m.paths.isEmpty ? .settings : .overview
          if !m.paths.isEmpty { m.scanForRecovery() }
        }.disabled(busy || m.stoppingScan || m.running == .archive || m.running == .browse)
          .buttonStyle(Action(prominent: true))
          .fixedSize()
      }
      summary
      HStack(alignment: .top, spacing: 16) {
        directory.containerRelativeFrame(.horizontal) { width, _ in
          // Allow for the enclosing page's padding and column gap.
          min(425, max(300, (width - 72) * 0.4))
        }
        VStack(alignment: .leading, spacing: 14) {
          guideControls
          if let extra {
            optionalDetails(extra)
          } else {
            guide
          }
          recent
        }.frame(minWidth: 340, maxWidth: .infinity)
      }
      HStack {
        Button("Ustawienia skanu") { page = .settings }
        Button("Zmierz w tym zakresie") { m.scan(.watch, roots: m.paths) }
          .disabled(m.running != nil || m.paths.isEmpty || busy)
      }
    }
    .onAppear {
      if selection.isEmpty {
        selection =
          AccessGuide.previousChoice(access.prefs.integer(forKey: "accessGuideIndex")).rawValue
      }
      access.refresh()
    }
    .onDisappear { retry = .idle }
    .onChange(of: page) { _, value in if value != .access { retry = .idle } }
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
      if let area = retry.consume(visible: page == .access), extra == nil, selected == area {
        check(area)
      }
    }
  }

  private var summary: some View {
    let home = m.paths == [Monitor.home]
    let scanning = m.recording && !m.paths.isEmpty
    let disk = access.diskOK && m.lastError == nil ? m.live : nil
    let from = m.snapshots.first.map { shortDate($0.sample.date) }
    return VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text("Działa od razu, bez dodatkowych zgód").font(face(15, .bold))
        Spacer()
        if let disk { Text("Stan na \(stamp(disk))").small() }
      }
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 245), spacing: 12)], alignment: .leading, spacing: 12
      ) {
        tile(
          "gauge.with.dots.needle.67percent",
          m.recording ? "Pomiar dysku · co 1 min" : "Monitoring wstrzymany",
          disk.map { "Zajęte \(decimal($0.percent))% · wolne teraz \(bytes($0.free))." }
            ?? "Odczyt pojemności dysku niedostępny.",
          m.history.first.map { "Historia dysku od \(shortDate($0.date))." }
            ?? "Brak pomiarów w historii.")
        tile(
          "folder",
          (home ? "Skan folderów domowych" : "Skan wybranych folderów")
            + (scanning ? " · co \(m.interval) min" : " · wstrzymany"),
          (home ? "Dostępne foldery i ukryte projekty. " : "")
            + (m.snapshots.last.map { "Ostatni skan • \(shortDate($0.sample.date))." }
              ?? "Brak skanu w tym zakresie."),
          "Włączone zakresy • \(access.scope.enabled.count) z \(total).")
        tile(
          "arrow.left.arrow.right", "Porównanie folderów",
          from.map { "Początek pomiarów • \($0)." } ?? "Pierwszy skan wyznaczy punkt odniesienia.",
          "Zmiana zakresu zaczyna nowe porównanie. Historia dysku zostaje.")
      }
    }.padding(.horizontal, 20).padding(.vertical, 16).box(radius: 12)
  }

  private func tile(_ icon: String, _ title: String, _ detail: String, _ note: String) -> some View
  {
    HStack(alignment: .top, spacing: 10) {
      Image(systemName: icon).font(.system(size: 18)).foregroundStyle(Color.actionTint)
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(face(13, .semibold))
        Text(detail).font(face(12)).foregroundStyle(Color.sub)
        Text(note).small()
      }.fixedSize(horizontal: false, vertical: true)
    }.padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(Color.canvas, in: RoundedRectangle(cornerRadius: 10))
  }

  private func badge(_ state: ReadStatus, size: CGFloat = 11) -> some View {
    Label(state.label, systemImage: state.symbol).font(face(size, .semibold))
      .foregroundStyle(Color(scheme == .dark ? state.colors.bg : state.colors.fg))
      .padding(.horizontal, 8).padding(.vertical, 3)
      .background(
        scheme == .dark
          ? Color(state.colors.bar).opacity(0.32) : Color(state.colors.bg),
        in: Capsule())
  }

  private var directory: some View {
    VStack(alignment: .leading, spacing: 14) {
      VStack(alignment: .leading, spacing: 10) {
        HStack {
          Text("Zakresy (\(total))").font(face(15, .bold))
          Spacer()
          Text("Rozstrzygnięte • \(resolved) z \(total)").font(face(12)).foregroundStyle(Color.sub)
        }
        HStack(spacing: 3) {
          ForEach(AccessGuide.order) { area in
            RoundedRectangle(cornerRadius: 3).fill(Color(status(area).colors.bar)).frame(
              height: 8)
          }
        }.accessibilityHidden(true)
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 114), spacing: 4)], alignment: .leading, spacing: 5
        ) {
          ForEach([ReadStatus.enabled, .denied, .unknown, .missing, .skipped], id: \.rawValue) {
            state in
            badge(state).frame(maxWidth: .infinity, alignment: .leading)
          }
        }
        Text("Wybierz zakres. Wynik ostatniej próby może różnić się od bieżącej zgody w macOS.")
          .small()
      }.padding(14).box(radius: 12)
      ScrollViewReader { reader in
        ScrollView {
          VStack(alignment: .leading, spacing: 2) {
            ForEach(AccessGuide.groups, id: \.title) { group in
              Text(group.title).captionStyle().padding(.top, 10).padding(.bottom, 5)
              VStack(spacing: 0) {
                ForEach(group.folders) { area in
                  folderRow(area).id(area.rawValue)
                  if area != group.folders.last { Divider() }
                }
              }.box(radius: 12)
            }
          }
        }
        .frame(height: 365)
        .onAppear { reader.scrollTo(selected.rawValue, anchor: .center) }
        .onChange(of: selection) { _, key in reader.scrollTo(key, anchor: .center) }
      }
      Divider()
      Text("Opcjonalne").captionStyle()
      ForEach(OptionalCheck.allCases, id: \.self) { item in
        Button {
          retry = .idle
          extra = item
        } label: {
          HStack(spacing: 8) {
            Image(systemName: item.icon).frame(width: 17).foregroundStyle(Color.sky)
            Text(item.rawValue).font(face(12, .medium))
            Spacer()
            if item == .photos { Text(photoStatus).small() }
            Image(systemName: "chevron.right").font(face(10)).foregroundStyle(Color.sub)
          }.padding(7).background(
            extra == item ? Color.elevated : Color.clear, in: RoundedRectangle(cornerRadius: 6)
          ).contentShape(Rectangle())
        }.buttonStyle(.plain)
      }
    }.disabled(busy)
  }

  private func folderRow(_ area: Area) -> some View {
    let state = status(area)
    let active = extra == nil && area == selected
    let path = short(area.path(in: access.home))
    return Button {
      select(area)
    } label: {
      HStack(spacing: 7) {
        Image(systemName: area.icon).font(.system(size: 14)).frame(width: 18).foregroundStyle(
          active ? Color.actionTint : Color.sky)
        VStack(alignment: .leading, spacing: 4) {
          Text(area.title).font(face(14, .semibold)).lineLimit(1).minimumScaleFactor(0.9)
          Text(path).font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.sub)
            .lineLimit(1).truncationMode(.middle)
        }.frame(maxWidth: .infinity, alignment: .leading)
        VStack(alignment: .trailing, spacing: 4) {
          badge(state)
          Text(access.checked[area.rawValue].map(shortDate) ?? "—").small()
        }.fixedSize()
      }.padding(.horizontal, 10).frame(minHeight: 54)
        .background(
          active ? Color.selectedRow : Color.clear, in: RoundedRectangle(cornerRadius: 7)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 7).stroke(
            active ? Color.actionTint.opacity(0.48) : Color.clear)
        )
        .contentShape(Rectangle())
    }.buttonStyle(.plain).help(path).accessibilityAddTraits(active ? .isSelected : [])
  }

  private func select(_ area: Area) {
    retry = .idle
    extra = nil
    selection = area.rawValue
  }

  private func move(_ offset: Int) {
    if let area = AccessGuide.neighbor(selected, offset: offset) { select(area) }
  }

  private func status(_ area: Area) -> ReadStatus {
    access.checking == area ? .reading : access.states[area] ?? .unknown
  }

  private func shortDate(_ date: Date) -> String {
    date.formatted(
      .dateTime.day().month(.twoDigits).hour().minute().locale(Locale(identifier: "pl_PL")))
  }

  private var guideControls: some View {
    VStack(alignment: .leading, spacing: 10) {
      if extra != nil {
        Text("Decyzja opcjonalna • poza \(total) krokami").captionStyle()
        Button("Wróć do przewodnika • krok \(step)") { select(selected) }
      } else if paused {
        Text("Przewodnik wstrzymany").captionStyle()
        Text("Możesz wybierać zakresy z listy w dowolnej kolejności.").small()
        Button("Wznów od kroku \(step)") { paused = false }.buttonStyle(Action(prominent: true))
      } else {
        Text("Przewodnik · krok \(step) z \(total)").captionStyle()
        HStack(spacing: 8) {
          Button("← Wstecz") { move(-1) }.keyboardShortcut("[", modifiers: .command).disabled(
            step == 1)
          Button(step == total ? "Zakończ" : "Dalej →") {
            if step == total { page = .overview } else { move(1) }
          }.keyboardShortcut("]", modifiers: .command)
          Spacer(minLength: 0)
          Button("Wstrzymaj") { paused = true }.help("Wstrzymaj przewodnik")
        }
      }
    }.padding(.horizontal, 16).padding(.vertical, 14).frame(
      maxWidth: .infinity, alignment: .leading
    ).box(radius: 12).disabled(busy)
  }

  private var guide: some View {
    let area = selected
    let state = status(area)
    return VStack(alignment: .leading, spacing: 16) {
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 5) {
          Text(AccessGuide.groups.first { $0.folders.contains(area) }?.title ?? "Zakres")
            .captionStyle()
          Text(area.title).font(face(23, .bold))
        }
        Spacer()
        VStack(alignment: .trailing, spacing: 5) {
          badge(state, size: 12)
          Text(access.checked[area.rawValue].map(shortDate) ?? "Brak daty testu").small()
        }.fixedSize()
      }
      Text(short(area.probe(in: access.home))).font(.system(size: 12, design: .monospaced))
        .foregroundStyle(Color.sub).textSelection(.enabled).fixedSize(
          horizontal: false, vertical: true)
      VStack(alignment: .leading, spacing: 5) {
        Text(state.label).font(face(14, .semibold))
        resultNote(area, state: state)
      }.font(face(13)).padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Color(scheme == .dark ? state.colors.bg : state.colors.fg))
        .background(
          scheme == .dark
            ? Color(state.colors.bar).opacity(0.24) : Color(state.colors.bg),
          in: RoundedRectangle(cornerRadius: 10))
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 245), spacing: 16)], alignment: .leading, spacing: 14
      ) {
        field("Cel", area.reason)
        field("Możliwe pytanie macOS", question(area))
      }
      field("Ograniczenia", limit(area))
      if m.paths != [Monitor.home] {
        Text("Zgoda dotyczy skanów wybranych folderów. Ich listę zmienisz w ustawieniach skanu.")
          .small()
      }
      Divider()
      HStack {
        Button(state == .unknown || state == .skipped ? "Sprawdź i włącz" : "Ponów test") {
          check(area)
        }.buttonStyle(Action(prominent: true))
        Button(state == .enabled ? "Wyłącz" : state == .skipped ? "Cofnij pominięcie" : "Pomiń") {
          retry = .idle
          access.set(state == .skipped ? .unknown : .skipped, for: area)
          addEvent(
            "\(area.title) • \(state == .enabled ? "wyłączono" : state == .skipped ? "cofnięto pominięcie" : "pominięto")"
          )
          if state == .enabled { m.scopeChanged() } else if state != .skipped && !paused { move(1) }
        }
        if state == .reading { ProgressView().controlSize(.small) }
      }
      if area == .pictures || area == .trash || area == .library {
        Button(area == .pictures ? "Biblioteka Zdjęć (osobna decyzja)" : "Pełny dostęp do dysku") {
          retry = .idle
          extra = area == .pictures ? .photos : .full
        }.buttonStyle(.plain).foregroundStyle(Color.actionTint)
      }
    }.padding(20).frame(maxWidth: .infinity, alignment: .leading).box(radius: 12).disabled(busy)
  }

  private func field(_ name: String, _ text: String) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(name).captionStyle()
      Text(text).font(face(13)).fixedSize(horizontal: false, vertical: true)
    }.frame(maxWidth: .infinity, alignment: .topLeading)
  }

  private func question(_ area: Area) -> String {
    switch area {
    case .downloads, .desktop, .documents:
      "Przy pierwszym odczycie macOS może zapytać o dostęp do tego folderu."
    case .docker, .library: "macOS może poprosić o dostęp do danych innych aplikacji."
    case .icloud, .cloud: "Dostawca chmury może wymagać osobnej zgody na odczyt."
    case .trash: "Odczyt Kosza może wymagać pełnego dostępu do dysku w ustawieniach systemowych."
    default: "macOS może zapytać o dostęp lub odmówić odczytu podfolderu bez pytania."
    }
  }

  private func limit(_ area: Area) -> String {
    switch area {
    case .docker:
      "Liczymy przydzielone bloki Docker.raw. Statystyki silnika opisują zawartość tego dysku, więc nie dodajemy ich do sumy."
    case .desktop, .documents, .cloud, .icloud:
      "Pomijamy pliki oznaczone jako dostępne tylko w chmurze."
    case .library:
      "Test dotyczy katalogu Mail. Inne kontenery mogą pozostać niedostępne. Dane Docker Desktop mają osobny zakres."
    case .pictures, .movies, .music: "Skan pomija pakiety bibliotek Zdjęć, Muzyki, TV i iMovie."
    case .trash: "Ten zakres nie obejmuje Koszy na dyskach zewnętrznych."
    default: "Dostęp do folderu nadrzędnego nie gwarantuje odczytu wszystkich podfolderów."
    }
  }

  @ViewBuilder private func resultNote(_ area: Area, state: ReadStatus) -> some View {
    switch state {
    case .unknown:
      if access.checked[area.rawValue] != nil {
        Text("Wynik z wcześniejszej wersji wymaga ponownego potwierdzenia.")
      } else if access.evidence.contains(area) {
        Text("Folder był widoczny w poprzednim skanie. Bieżący dostęp wymaga testu.")
      } else {
        Text(
          "Zakres jest poza skanem. Udany test odczytu listy plików włączy go w kolejnych pomiarach."
        )
      }
    case .skipped:
      Text("Ten zakres jest pomijany. W każdej chwili możesz go sprawdzić.")
    case .missing:
      Text("Folderu nie znaleziono. Po przywróceniu lokalizacji ponów test.")
    case .denied, .unavailable:
      let full = area == .library || area == .trash
      let pane = full ? "Pełny dostęp do dysku" : "Pliki i foldery"
      Text(
        "Sprawdź MyCleanMacTool w Prywatność i ochrona → \(pane). Po bezpośrednim powrocie do tego ekranu powtórzymy tylko ten test."
      )
      Button("Ustawienia i ponowny test") {
        openSettings(full ? "AllFiles" : "FilesAndFolders", retrying: area)
      }
    case .enabled:
      Text(
        "Ostatnia próba odczytu powiodła się. Zakres można wyłączyć bez zmiany uprawnień w macOS.")
    case .reading:
      Text("Sprawdzamy, czy można odczytać listę plików.")
    }
  }

  private func optionalDetails(_ item: OptionalCheck) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Opcjonalne • poza przewodnikiem").captionStyle()
      Label(item.rawValue, systemImage: item.icon).font(face(17, .semibold))
      switch item {
      case .photos: photos
      case .full:
        Text(
          "Pełny dostęp do dysku pozwala objąć skanem więcej chronionych danych. Aplikacja nie potwierdza stanu tego uprawnienia. Sprawdź go w Ustawieniach systemowych → Prywatność i ochrona → Pełny dostęp do dysku. macOS może wymagać ponownego uruchomienia aplikacji."
        )
        Button("Otwórz ustawienia dostępu") { openSettings("AllFiles") }
      case .external: external
      }
    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).box().disabled(busy)
  }

  @ViewBuilder private var photos: some View {
    Label("Stan w macOS • \(photoStatus)", systemImage: "photo").foregroundStyle(Color.sky)
    Text(
      "Zgoda dla biblioteki jest niezależna od folderu Obrazy. PhotoKit pozwala na żądanie policzyć dostępne zdjęcia. macOS może zaproponować odczyt i zapis. Aplikacja niczego nie zmienia, a monitoring pomija pakiety .photoslibrary."
    )
    if access.photos == .denied || access.photos == .restricted {
      Button("Ustawienia Zdjęć") { openSettings("Photos") }
    } else {
      Button(
        access.photos == .notDetermined
          ? "Poproś o dostęp i policz zdjęcia" : "Policz widoczne zdjęcia"
      ) {
        retry = .idle
        counting = true
        Task {
          await access.countPhotos()
          addEvent("Zdjęcia • \(photoStatus)")
          counting = false
        }
      }.buttonStyle(Action(prominent: true))
    }
    if counting { ProgressView().controlSize(.small) }
    if let n = access.photoCount { Text("Widoczne zdjęcia • \(n)").small() }
  }

  @ViewBuilder private var external: some View {
    Text(
      "Sprawdź odczyt wybranego folderu na dysku zewnętrznym lub sieciowym. Test nie uruchamia skanu i nie włącza monitorowania. macOS może poprosić o dostęp do wolumenu."
    )
    Button("Wybierz i sprawdź…") {
      retry = .idle
      if let path = m.choose() {
        readingExternal = true
        access.external = "Sprawdzam…"
        Task {
          let status = await Task.detached { ReadStatus.check(path) }.value
          access.external = (path as NSString).lastPathComponent + " • " + status.rawValue
          addEvent("Test wolumenu • \(status.rawValue)")
          readingExternal = false
        }
      }
    }.buttonStyle(Action(prominent: true))
    if let result = access.external { Text(result).small() }
    Button("Archiwum zewnętrzne") { page = .archive }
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
      guard page == .access, phase == .active, !busy, selected == area, extra == nil else { return }
      let before = access.scope.key
      await access.check(area)
      if access.scope.key != before { m.scopeChanged() }
    }
  }

  private func addEvent(_ text: String) {
    events = Array(([AccessEvent(date: Date(), text: text)] + events).prefix(3))
  }

  private var recent: some View {
    let tests = AccessGuide.order.compactMap { area -> AccessEvent? in
      guard let date = access.checked[area.rawValue], let state = access.states[area],
        state != .unknown
      else { return nil }
      return AccessEvent(date: date, text: "\(area.title) • \(state.rawValue)")
    }
    let entries = (events + tests).sorted { $0.date > $1.date }.prefix(3)
    return VStack(alignment: .leading, spacing: 10) {
      Text("Ostatnie zdarzenia").font(face(15, .bold))
      if entries.isEmpty {
        Text("Tu zobaczysz wyniki testów i zmiany zakresu.").small()
      } else {
        ForEach(entries) { event in
          HStack {
            Text(event.text).font(face(12, .medium))
            Spacer()
            Text(shortDate(event.date)).small()
          }
        }
      }
    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).box()
  }
}
