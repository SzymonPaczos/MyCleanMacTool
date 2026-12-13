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
        Text(step ? "KROK 2 Z 2   ·   ZAKRES POMIARÓW" : "WYBÓR ŹRÓDEŁ")
          .font(face(12, .semibold)).tracking(0.5).foregroundStyle(CarePalette.blue)
        if !step {
          Heading(
            "Co chcesz sprawdzić?", "Możesz wybrać oba źródła i zmienić je później w Ustawieniach.")
          VStack(spacing: 0) {
            option(
              "desktopcomputer", "Ten Mac", "Obserwuj zajętość dysku i zmiany w folderach.", $mac)
            option(
              "externaldrive", "Dysk zewnętrzny",
              "Otwórz Archiwum i wybierz folder do jednorazowego skanu.", $external)
          }
          if !mac && external {
            Text(
              "Wybranie tylko dysku zewnętrznego wyłączy monitoring Maca i usunie wybór folderów. Historia dysku zostanie."
            ).small()
          }
        } else {
          Heading(
            "Co obserwować na Macu?",
            "Pomiar dysku co minutę. Skan wybranych folderów co \(m.interval) min.")
          Toggle("Zapisuj historię na tym Macu, gdy aplikacja działa", isOn: $record)
          Roots(selected: $chosen)
        }
        CarePalette.line.frame(height: 1)
        HStack {
          Button(step ? "Wstecz" : m.configured ? "Anuluj" : "Pomiń na razie") {
            if step {
              step = false
            } else {
              if !m.configured { m.configure([], record: false) }
              finish(false)
            }
          }.buttonStyle(Action()).keyboardShortcut(.cancelAction)
          Spacer()
          Button(mac && !step ? "Dalej" : external ? "Otwórz Archiwum" : "Zastosuj") {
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
          "Skan działa lokalnie i nie zmienia plików. Udostępnienie statystyk asystentowi wymaga Twojej decyzji.",
          systemImage: "lock"
        ).small()
      }.padding(.vertical, 32).frame(maxWidth: 640).padding(.horizontal, 36)
        .frame(maxWidth: .infinity).foregroundStyle(CarePalette.ink)
    }.onAppear {
      chosen = m.configured ? m.paths : [Monitor.home]
      record = !m.configured || m.recording
    }
  }

  private func option(_ icon: String, _ title: String, _ info: String, _ binding: Binding<Bool>)
    -> some View
  {
    VStack(spacing: 0) {
      CarePalette.line.frame(height: 1)
      Toggle(isOn: binding) {
        HStack(spacing: 14) {
          Image(systemName: icon).font(.system(size: 19))
            .foregroundStyle(binding.wrappedValue ? CarePalette.blue : CarePalette.secondary)
            .frame(width: 38, height: 38)
            .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 10))
          VStack(alignment: .leading, spacing: 4) {
            Text(title).font(face(15, .semibold))
            Text(info).small()
          }
        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
      }.toggleStyle(.switch).tint(CarePalette.blue).padding(.vertical, 16)
    }
  }
}

struct Roots: View {
  @EnvironmentObject var m: Monitor
  @Binding var selected: [String]
  var body: some View {
    Panel("Obserwowane foldery", "folder") {
      Text(
        "Po zmianie zakresu porównania folderów zaczną się od nowa. Historia zajętości dysku zostanie."
      ).small()
      Toggle(
        isOn: Binding(
          get: { selected == [Monitor.home] },
          set: { selected = $0 ? [Monitor.home] : [] }
        )
      ) {
        VStack(alignment: .leading, spacing: 4) {
          Text("Cały katalog domowy").font(face(14, .semibold))
          Text("Także ukryte foldery. Chronione miejsca włączysz osobno w zakładce Dostępy.")
            .small()
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.toggleStyle(.switch).tint(CarePalette.blue)
      if selected != [Monitor.home] {
        let suggested = m.isPreview ? [] : m.suggestions
        VStack(alignment: .leading, spacing: 10) {
          ForEach(suggested + selected.filter { !suggested.contains($0) }, id: \.self) { path in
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
        }
        HStack {
          Button("Dodaj folder…") { if let path = m.choose() { add(path) } }
          Spacer()
          Text(
            selected.isEmpty
              ? "Bez folderów mierzymy tylko zajętość dysku."
              : "Wybrane foldery · \(selected.count)"
          ).small()
        }
      }
      DisclosureGroup("Jakie dane zapisuje skan?") {
        Text(
          "Zapisujemy lokalnie rozmiary i ścieżki największych pozycji. Do rozpoznania worktree odczytujemy krótki plik .git."
        ).small()
          .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
      }.font(face(13, .medium))
    }
  }
  func add(_ path: String) {
    if selected.contains(where: { Scanner.overlaps(path, $0) }) {
      m.message = "Ten zakres pokrywa się z wybranym folderem. Wybierz tylko jeden poziom."
    } else if (try? Scanner.volume(path)) != (try? Scanner.volume(Monitor.home)) {
      m.message =
        "Do obserwacji wybierz folder z dysku domowego. Inne dyski sprawdzisz w zakładce Archiwum."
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
    HStack(spacing: 16) {
      Heading(
        "Ustawienia",
        m.running == nil
          ? "Zmiany zapisują się na tym Macu."
          : "Foldery i źródła możesz zmienić po zakończeniu skanu.")
      Button("Wybierz źródła ponownie") { setup = true }
        .buttonStyle(Action(prominent: true)).fixedSize().disabled(m.running != nil)
    }
    Roots(selected: Binding(get: { m.paths }, set: m.updateRoots)).disabled(m.running != nil)
    Panel("Tryb deweloperski", "checkmark.shield") {
      HStack(spacing: 16) {
        Text("Ocena przed zmianą plików").font(face(14, .semibold))
        Spacer()
        Picker(
          "Ocena przed zmianą plików",
          selection: Binding(get: { m.cleanupReviewer }, set: m.setCleanupReviewer)
        ) {
          ForEach(CleanupReviewer.allCases) { provider in
            Text(provider.title).tag(provider)
          }
        }.pickerStyle(.segmented).labelsHidden().frame(width: 290)
          .disabled(m.cleanupSheet != nil || m.cleanup.busy)
      }
      Text(
        m.cleanupReviewer == .off
          ? "Wybierz asystenta, aby wymagać jego oceny przed przeniesieniem plików npm do Kosza i przywracaniem."
          : "Przed przeniesieniem do Kosza lub przywróceniem plików npm poprosisz o ocenę planu. Bez zgody modelu operacja się zatrzyma. Ostatnie słowo należy do Ciebie."
      ).small()
    }
    Panel("Harmonogram", "clock") {
      Toggle(isOn: Binding(get: { m.recording }, set: m.setRecording)) {
        Text("Monitoruj zajętość dysku co minutę").font(face(14, .semibold))
          .frame(maxWidth: .infinity, alignment: .leading)
      }.toggleStyle(.switch).tint(CarePalette.blue)
      HStack {
        Text("Skan folderów").font(face(14))
        Spacer()
        Picker("Skan folderów", selection: $m.interval) {
          ForEach([1, 5, 15, 30, 60], id: \.self) { n in Text("Co \(n) min").tag(n) }
        }.labelsHidden().frame(width: 124).onChange(of: m.interval) { _, value in
          m.setInterval(value)
        }
      }
      Text(
        m.recording
          ? "Po zamknięciu okna pomiary trwają w tle. Zakończenie aplikacji je zatrzymuje."
          : "Automatyczne pomiary są wyłączone. W Auto Care nadal możesz uruchomić skan ręcznie."
      ).small()
    }
    Panel("Historia pomiarów", "clock.arrow.circlepath") {
      HStack(spacing: 18) {
        Text(
          "Pomiary dysku przechowujemy do 90 dni, a folderów do 8 dni. Widać do 200 ostatnich porównań."
        ).small()
          .frame(maxWidth: .infinity, alignment: .leading)
        Button("Wyczyść historię…") { clear = true }.disabled(m.running != nil)
          .confirmationDialog("Usunąć lokalną historię pomiarów?", isPresented: $clear) {
            Button("Usuń historię", role: .destructive) { m.clear() }
            Button("Anuluj", role: .cancel) {}
          } message: {
            Text(
              "Usuniesz lokalne pomiary, zapisane analizy oraz rozmowę z asystentem. Automatyczne analizy zostaną wyłączone. Pliki pozostaną bez zmian."
            )
          }
      }
    }
  }
}
