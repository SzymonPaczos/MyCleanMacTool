import SwiftUI

struct Setup: View {
  @EnvironmentObject var m: Monitor
  @State var mac = true
  @State var external = false
  @State var record = true
  @State var chosen: [String] = []
  @State var step = false
  let finish: (Bool) -> Void
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 22) {
        HStack(spacing: 12) {
          Image(systemName: step ? "folder.badge.gearshape" : "internaldrive").font(
            .system(size: 25)
          ).foregroundStyle(Color.actionTint)
          Text(step ? "02    /    Zakres pomiarów" : "01    /    Wybór źródeł")
            .captionStyle()
        }
        if !step {
          Heading(
            "Co chcesz sprawdzić?", "Wybierz źródła. W każdej chwili możesz zmienić ten wybór.")
          VStack(spacing: 10) {
            option(
              "desktopcomputer", "Ten Mac",
              "Historia wolnego miejsca, przyrosty i diagnostyka folderów.", $mac)
            option(
              "externaldrive", "Dysk zewnętrzny",
              "Zobacz zawartość archiwum i proponowany układ plików.", $external)
            option("icloud", "Chmury", "Kopie lokalne i miejsce na koncie.", nil)
            option("envelope", "Poczta", "Załączniki i rozmiar skrzynek.", nil)
          }
        } else {
          Heading(
            "Co obserwować na Macu?",
            "Pomiar dysku co minutę. Rozmiary wybranych folderów sprawdzimy co \(m.interval) min.")
          Toggle("Zapisuj historię na tym Macu, gdy aplikacja działa", isOn: $record)
          Roots(selected: $chosen)
        }
        HStack {
          Button(step ? "Wstecz" : "Pomiń na razie") {
            if step {
              step = false
            } else {
              if !m.configured { m.configure([], record: false) }
              finish(false)
            }
          }
          Spacer()
          Button(step || !mac ? "Otwórz aplikację" : "Dalej") {
            if mac && !step {
              step = true
            } else {
              m.configure(mac ? chosen : [], record: mac && record)
              finish(external)
            }
          }.buttonStyle(Action(prominent: true)).disabled(!mac && !external).keyboardShortcut(
            .defaultAction)
        }
        Label(
          "Dane zostają na Macu. Aplikacja nie przenosi ani nie usuwa Twoich plików.",
          systemImage: "lock"
        ).small()
      }.padding(.vertical, 32).frame(width: 640).frame(maxWidth: .infinity)
    }.onAppear {
      chosen = m.configured ? m.paths : [Monitor.home]
      record = !m.configured || m.recording
    }
  }

  func option(_ icon: String, _ title: String, _ info: String, _ binding: Binding<Bool>?)
    -> some View
  {
    let active = binding?.wrappedValue == true
    return Button {
      binding?.wrappedValue.toggle()
    } label: {
      HStack(spacing: 16) {
        Image(systemName: icon).font(.system(size: 20)).frame(width: 32).foregroundStyle(
          active ? Color.actionTint : Color.sub)
        VStack(alignment: .leading, spacing: 5) {
          Text(title).font(face(15, .semibold))
          Text(info).font(face(12)).foregroundStyle(Color.sub)
        }
        Spacer()
        if binding == nil {
          Text("W planie").small()
        } else {
          Image(systemName: active ? "checkmark.square.fill" : "square").font(.system(size: 19))
            .foregroundStyle(active ? Color.actionTint : Color.sub)
        }
      }.padding(.horizontal, 20).frame(height: 76).box(active ? .elevated : .panel)
        .overlay(
          RoundedRectangle(cornerRadius: 10).stroke(
            active ? Color.actionTint.opacity(0.65) : Color.clear)
        )
    }.buttonStyle(.plain).disabled(binding == nil)
  }
}

struct Roots: View {
  @EnvironmentObject var m: Monitor
  @Binding var selected: [String]
  var body: some View {
    Panel("Obserwowane foldery", "folder") {
      Toggle(
        "Katalog domowy wraz z ukrytymi folderami • zgodnie z zakładką Dostępy",
        isOn: Binding(
          get: { selected == [Monitor.home] },
          set: { selected = $0 ? [Monitor.home] : [] }
        ))
      if selected != [Monitor.home] {
        ForEach(m.suggestions + selected.filter { !m.suggestions.contains($0) }, id: \.self) {
          path in
          Toggle(
            isOn: Binding(
              get: { selected.contains(path) },
              set: { value in
                if value { add(path) } else { selected.removeAll { $0 == path } }
              })
          ) {
            Text(short(path)).lineLimit(1).truncationMode(.middle).help(path)
          }
        }
        HStack {
          Button("Dodaj folder…") { if let path = m.choose() { add(path) } }
          Spacer()
          Text("\(selected.count) wybrano").small()
        }
      }
      Text(
        "Zapisujemy lokalnie rozmiary i ścieżki największych pozycji. Rozpoznajemy worktree po krótkim pliku .git. Chronione foldery włączysz w zakładce Dostępy."
      ).small().fixedSize(horizontal: false, vertical: true)
    }
  }
  func add(_ path: String) {
    if selected.contains(where: { Scanner.overlaps(path, $0) }) {
      m.message = "Ten zakres pokrywa się z wybranym folderem. Wybierz tylko jeden poziom."
    } else if (try? Scanner.volume(path)) != (try? Scanner.volume(Monitor.home)) {
      m.message =
        "Do obserwacji wybierz folder z dysku domowego. Inne dyski sprawdzisz w zakładce Archiwum zewnętrzne."
    } else {
      selected.append(path)
    }
  }
}

struct Preferences: View {
  @EnvironmentObject var m: Monitor
  @Binding var setup: Bool
  @State var clear = false
  var body: some View {
    Heading("Ustawienia skanu", "Zmiany zapisują się na tym Macu.")
    Panel("Historia i harmonogram", "clock") {
      Toggle(
        "Monitoruj zajętość co minutę", isOn: Binding(get: { m.recording }, set: m.setRecording))
      Picker("Odczyt folderów", selection: $m.interval) {
        ForEach([1, 5, 15, 30, 60], id: \.self) { n in Text("Co \(n) min").tag(n) }
      }.frame(width: 260).onChange(of: m.interval) { _, value in m.setInterval(value) }
      Text(
        "Historia dysku do 90 dni. Historia folderów do 8 dni, do 200 ostatnich porównań w widoku. Zamknięcie okna pozostawia aplikację na pasku menu. Zakończenie aplikacji przerywa pomiary."
      ).small()
      HStack {
        Button("Wybierz źródła ponownie") { setup = true }
        Button("Wyczyść historię…") { clear = true }
      }.disabled(m.running != nil)
        .confirmationDialog("Usunąć lokalną historię pomiarów?", isPresented: $clear) {
          Button("Usuń historię", role: .destructive) { m.clear() }
          Button("Anuluj", role: .cancel) {}
        } message: {
          Text(
            "To usunie zapisane pomiary dysku i folderów. Obserwowane pliki pozostaną bez zmian.")
        }
    }
    Roots(selected: Binding(get: { m.paths }, set: m.updateRoots)).disabled(m.running != nil)
    if m.running != nil { Button("Zatrzymaj skan, aby zmienić foldery") { m.cancel() } }
  }
}
