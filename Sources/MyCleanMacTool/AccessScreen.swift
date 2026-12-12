import Photos
import SwiftUI

struct AccessScreen: View {
  @EnvironmentObject var m: Monitor
  @ObservedObject var access: AccessCenter
  @Binding var page: Page
  @Environment(\.scenePhase) private var phase
  @State private var counting = false

  var body: some View {
    Heading(
      "Dostępy na tym Macu",
      "Wybierz, co aplikacja może uwzględnić. Każdy krok możesz pominąć i wrócić do niego później.")
    Panel("1  •  Stan pomiarów", "internaldrive") {
      HStack {
        Label(
          access.diskOK ? "Pojemność dysku dostępna" : "Odczyt dysku niedostępny",
          systemImage: access.diskOK ? "checkmark.circle.fill" : "exclamationmark.triangle"
        )
        .foregroundStyle(access.diskOK ? Color.good : Color.amber)
        Spacer()
        Button("Przejdź do przeglądu") { page = .overview }.buttonStyle(Action(prominent: true))
      }
      Text(
        m.recording
          ? "Monitoring działa w tle. Odczyt zajętości co minutę, skan folderów co \(m.interval) min."
          : "Monitoring jest wstrzymany. Włącz go w ustawieniach skanu.")
      Text(
        m.paths == [Monitor.home]
          ? "Domyślnie skanujemy dostępne foldery domowe i projekty, w tym ukryte katalogi. Chronione miejsca poniżej włączysz osobno."
          : "Obserwujesz wybrane katalogi. Zgoda na odczyt nie rozszerza listy folderów z ustawień skanu."
      ).small()
      HStack {
        Button("Ustawienia skanu") { page = .settings }
        Button("Zmierz w tym zakresie") { m.scan(.watch, roots: m.paths) }
          .disabled(m.running != nil || m.paths.isEmpty || access.checking != nil)
        Spacer()
        Text("\(access.scope.enabled.count) z \(Area.allCases.count) zakresów włączonych").small()
      }
    }
    Panel("2  •  Pliki i foldery", "folder.badge.questionmark") {
      Text(
        "„Sprawdź i włącz” próbuje odczytać listę plików. macOS może zapytać o zgodę. Udany test włącza ten zakres w kolejnych skanach. Wynik dotyczy sprawdzonego folderu, podfoldery mogą mieć inne ograniczenia."
      ).small()
      ForEach([Area.downloads, .desktop, .documents, .pictures, .movies, .music]) { area in
        row(area)
      }
    }
    Panel("3  •  Biblioteka Zdjęć", "photo.on.rectangle") {
      HStack {
        Text("Zdjęcia • opcjonalne").font(face(14, .semibold))
        Spacer()
        Text(photoStatus).foregroundStyle(Color.sky)
      }
      Text(
        "Do pomiarów dysku nie potrzebujemy biblioteki. Na życzenie policzymy dostępne zdjęcia przez PhotoKit. macOS może zaproponować dostęp do odczytu i zapisu. Aplikacja niczego nie zmienia. Pakiety .photoslibrary są pomijane przez monitoring."
      ).small()
      HStack {
        if access.photos == .denied || access.photos == .restricted {
          Button("Ustawienia Zdjęć") { access.privacy("Photos") }
        } else {
          Button(
            access.photos == .notDetermined
              ? "Poproś o dostęp i policz zdjęcia" : "Policz widoczne zdjęcia"
          ) {
            counting = true
            Task {
              await access.countPhotos()
              counting = false
            }
          }.disabled(counting)
        }
        if counting { ProgressView().controlSize(.small) }
        if let n = access.photoCount { Text("Widoczne zdjęcia • \(n)").small() }
      }
    }
    Panel("4  •  Narzędzia, chmury i inne aplikacje", "externaldrive.badge.checkmark") {
      Text(
        "Dla szerszej diagnostyki możesz dodać MyCleanMacTool w Ustawieniach systemowych → Prywatność i ochrona → Pełny dostęp do dysku. To szerokie uprawnienie jest opcjonalne. System może wymagać ponownego uruchomienia aplikacji."
      ).small()
      ForEach([Area.docker, .developer, .caches, .logs, .cloud, .icloud, .trash, .library]) {
        area in row(area)
      }
      Button("Otwórz Pełny dostęp do dysku") { access.privacy("AllFiles") }
    }
    Panel("5  •  Dyski zewnętrzne i sieciowe", "externaldrive") {
      Text(
        "Wskaż konkretny folder do sprawdzenia. Test nie uruchamia skanu i nie włącza monitorowania zewnętrznego dysku."
      ).small()
      HStack {
        Button("Wybierz i sprawdź…") {
          if let path = m.choose() {
            access.external = "Sprawdzam…"
            Task {
              let status = await Task.detached { ReadStatus.check(path) }.value
              access.external = (path as NSString).lastPathComponent + " • " + status.rawValue
            }
          }
        }
        Button("Zewnętrzne archiwum") { page = .archive }
        if let result = access.external { Text(result).small() }
      }
    }
    Button("Gotowe • pokaż przegląd dysku") { page = .overview }.buttonStyle(
      Action(prominent: true))
    Color.clear.frame(height: 1)
      .onAppear { access.refresh() }
      .onChange(of: phase) { _, value in
        if value == .active {
          access.refresh()
          if let area = access.pending {
            access.pending = nil
            check(area)
          }
        }
      }
  }

  var photoStatus: String {
    switch access.photos {
    case .notDetermined: "Nie pytano"
    case .authorized: "Pełny dostęp"
    case .limited: "Wybrane zdjęcia"
    case .denied: "Odmowa"
    case .restricted: "Ograniczenia systemowe"
    @unknown default: "Nieznany"
    }
  }

  func check(_ area: Area) {
    Task {
      let before = access.scope.key
      await access.check(area)
      if access.scope.key != before { m.scopeChanged() }
    }
  }
  func row(_ area: Area) -> some View {
    let state: ReadStatus = access.checking == area ? .reading : access.states[area] ?? .unknown
    let success = state == .enabled
    return VStack(alignment: .leading, spacing: 9) {
      Divider()
      HStack(spacing: 10) {
        Image(systemName: area.icon).frame(width: 22).foregroundStyle(Color.sky)
        Text(area.title).font(face(14, .semibold))
        Spacer()
        Text(state.rawValue).font(face(12, .medium)).foregroundStyle(
          success ? Color.good : state == .denied ? Color.amber : Color.sub)
        Button(state == .unknown || state == .skipped ? "Sprawdź i włącz" : "Ponów test") {
          check(area)
        }
        Button(success ? "Wyłącz" : state == .skipped ? "Cofnij" : "Pomiń") {
          access.set(state == .skipped ? .unknown : .skipped, for: area)
          if success { m.scopeChanged() }
        }
      }.disabled(access.checking != nil)
      Text(area.reason).small()
      HStack {
        Text(short(area.probe(in: access.home))).font(.system(size: 11, design: .monospaced))
          .foregroundStyle(Color.sub).textSelection(.enabled)
        Spacer()
        if let date = access.checked[area.rawValue] {
          Text("Ostatni test • \(date.formatted(date:.abbreviated,time:.shortened))").small()
        }
      }
      if state == .unknown && access.evidence.contains(area) {
        Text("Widoczny w poprzednim skanie. Bieżący dostęp wymaga testu.").small()
      }
      if state == .denied || state == .unavailable {
        let full = area == .library || area == .trash
        Text(
          full
            ? "Sprawdź Pełny dostęp do dysku. Po powrocie powtórzymy ten test."
            : "Sprawdź MyCleanMacTool w Prywatność i ochrona → Pliki i foldery. Po powrocie powtórzymy ten test."
        ).small()
        Button("Ustawienia i ponowny test") {
          access.privacy(full ? "AllFiles" : "FilesAndFolders", retry: area)
        }
      }
    }
  }
}
