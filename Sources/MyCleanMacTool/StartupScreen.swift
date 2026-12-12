import SwiftUI

struct StartupScreen: View {
  @State private var names: StartupNames
  @State private var catalog: StartupCatalog?
  @State private var selectedID: String?
  @State private var query = ""
  @State private var refresh = 0
  @FocusState private var searching: Bool
  private let fixture: StartupCatalog?

  init(prefs: UserDefaults, fixture: StartupCatalog? = nil) {
    self.fixture = fixture
    _catalog = State(initialValue: fixture)
    _names = State(initialValue: StartupNames(prefs))
    _selectedID = State(initialValue: fixture?.items.first?.id)
  }

  private var matches: [StartupItem] {
    guard let items = catalog?.items else { return [] }
    return query.isEmpty ? items : items.filter { names.matches($0, query: query) }
  }

  var body: some View {
    let items = matches
    GeometryReader { geo in
      HStack(spacing: 0) {
        VStack(spacing: 0) {
          search
          Divider()
          if let catalog {
            HStack {
              Text("Wyświetlono \(items.count) z \(catalog.items.count)").font(.caption)
              Spacer()
              if catalog.skipped > 0 {
                Text("Pominięto \(catalog.skipped)").font(.caption).foregroundStyle(Color.amber)
                  .help(
                    "Część plików lub katalogów była niedostępna albo nie spełniała warunków odczytu."
                  )
              }
            }.foregroundStyle(CarePalette.secondary).padding(.horizontal, 16).padding(.vertical, 10)
            List(items, selection: $selectedID) { item in
              StartupRow(item: item, alias: names.alias(item), selected: selectedID == item.id)
                .tag(item.id)
            }.listStyle(.inset).scrollContentBackground(.hidden)
          } else {
            ProgressView("Szukam wpisów…").padding()
            Spacer()
          }
        }.frame(width: min(332, geo.size.width * 0.35))
          .background(Color.adaptive(0xFAF9FC, 0x060306))
        Divider()
        if let item = items.first(where: { $0.id == selectedID }) {
          ScrollView {
            StartupItemDetail(item: item, alias: names.alias(item)) { value in
              names.save(value, for: item)
              if !names.matches(item, query: query) { query = "" }
            }.padding(.horizontal, geo.size.width < 860 ? 20 : 30).padding(.vertical, 24)
          }.id(item.id).frame(maxWidth: .infinity)
        } else if let catalog {
          if catalog.items.isEmpty {
            ContentUnavailableView(
              "Brak wpisów do pokazania", systemImage: "clock",
              description: Text(
                "Sprawdzono definicje LaunchAgents i LaunchDaemons poza katalogiem System."))
          } else if items.isEmpty {
            ContentUnavailableView.search(text: query)
          } else {
            ContentUnavailableView("Wybierz wpis", systemImage: "sidebar.left")
          }
        } else {
          Spacer()
        }
      }
    }
    .onChange(of: query) { _, _ in selectVisible() }
    .task(id: refresh) {
      guard fixture == nil else { return }
      let task = Task.detached(priority: .userInitiated) { StartupCatalog.read() }
      let next = await withTaskCancellationHandler {
        await task.value
      } onCancel: {
        task.cancel()
      }
      guard !Task.isCancelled else { return }
      catalog = next
      selectVisible()
    }
  }

  private func selectVisible() {
    let visible = matches
    if !visible.contains(where: { $0.id == selectedID }) { selectedID = visible.first?.id }
  }

  private var search: some View {
    HStack(spacing: 10) {
      HStack(spacing: 7) {
        Button {
          searching = true
        } label: {
          Image(systemName: "magnifyingglass")
        }
        .keyboardShortcut("f").accessibilityLabel("Szukaj wpisu")
        TextField("Szukaj wpisu lub programu", text: $query).textFieldStyle(.plain)
          .focused($searching).font(.body)
          .onExitCommand {
            query = ""
            searching = false
          }
        if !query.isEmpty {
          Button {
            query = ""
          } label: {
            Image(systemName: "xmark.circle.fill")
          }
          .accessibilityLabel("Wyczyść wyszukiwanie")
        }
      }.padding(.horizontal, 10).frame(height: 34).box(CarePalette.pill, radius: 9)
        .overlay(
          RoundedRectangle(cornerRadius: 9).strokeBorder(
            searching ? CarePalette.violet : CarePalette.line))
      Button {
        refresh += 1
      } label: {
        Image(systemName: "arrow.clockwise")
      }
      .keyboardShortcut("r").help("Odśwież wpisy").accessibilityLabel("Odśwież wpisy")
    }.buttonStyle(.plain).padding(.horizontal, 14).padding(.vertical, 12)
  }
}

private struct StartupRow: View {
  let item: StartupItem
  let alias: String?
  let selected: Bool
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        Text(verbatim: alias ?? item.suggestedName).font(.body.weight(.medium))
        Spacer(minLength: 0)
        if alias != nil {
          Image(systemName: "tag.fill").font(.caption).accessibilityLabel("Własna nazwa")
        }
      }
      Text(verbatim: item.label).font(.system(.caption, design: .monospaced))
        .truncationMode(.middle).foregroundStyle(selected ? .primary : .secondary)
      Text(verbatim: item.trigger).font(.caption).foregroundStyle(selected ? .primary : .secondary)
    }.lineLimit(1).padding(.vertical, 7).help(item.label)
      .accessibilityElement(children: .combine)
  }
}

struct StartupItemDetail: View {
  let item: StartupItem
  let alias: String?
  let save: (String?) -> Void
  @State private var draft = ""
  @State private var showingAI = false
  @FocusState private var editing: Bool
  private var ready: Bool {
    guard let valid = StartupNames.normalized(draft) else { return false }
    return valid != alias
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      VStack(alignment: .leading, spacing: 6) {
        Label(item.scope, systemImage: "clock").font(.subheadline)
          .foregroundStyle(CarePalette.secondary)
        Text(verbatim: alias ?? item.suggestedName).font(.title.weight(.semibold))
          .fixedSize(horizontal: false, vertical: true)
        Text(verbatim: item.label).font(.system(.body, design: .monospaced))
          .foregroundStyle(CarePalette.secondary).textSelection(.enabled)
          .fixedSize(horizontal: false, vertical: true)
      }
      section("Nazwa w aplikacji", note: alias == nil ? "Tylko lokalnie" : "Własna nazwa") {
        HStack {
          if alias == nil {
            Text("Tytuł to propozycja na podstawie wpisu.").foregroundStyle(CarePalette.secondary)
          } else {
            Text("Propozycja").foregroundStyle(CarePalette.secondary)
            Text(verbatim: item.suggestedName).fontWeight(.medium)
          }
          Spacer(minLength: 4)
          Button("Użyj propozycji") {
            draft = item.suggestedName
            editing = true
          }
          .buttonStyle(.link)
        }.font(.callout).fixedSize(horizontal: false, vertical: true)
        HStack {
          TextField("Wpisz własną nazwę", text: $draft).textFieldStyle(.roundedBorder)
            .focused($editing).onSubmit { commit() }.onExitCommand {
              draft = alias ?? ""
              editing = false
            }
          Button("Zapisz") { commit() }.buttonStyle(.borderedProminent).disabled(!ready)
          if alias != nil {
            Button("Przywróć") {
              save(nil)
              draft = ""
            }.buttonStyle(.bordered)
              .help("Usuń własną nazwę i wróć do propozycji")
          }
        }.controlSize(.large)
        Text(
          !draft.isEmpty && StartupNames.normalized(draft) == nil
            ? "Użyj jednej linii i maksymalnie 80 znaków."
            : "Zmiana nazwy dotyczy tylko MyCleanMacTool."
        ).font(.caption)
          .foregroundStyle(CarePalette.secondary)
      }
      section("Szczegóły wpisu", note: "Tylko odczyt") {
        detail("Źródło", short(item.id))
        Divider()
        detail("Program", item.executable ?? "Nie ustalono")
        Divider()
        detail("Harmonogram", item.trigger)
        Text("Harmonogram pochodzi z pliku. Nie potwierdza, czy zadanie jest aktywne.")
          .font(.caption).foregroundStyle(CarePalette.secondary)
      }
      section("Wyjaśnienie AI", note: "Opcjonalne") {
        HStack(spacing: 16) {
          Text("Przed użyciem modelu zobaczysz, jakie dane otrzyma.")
            .font(.callout).fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
          Button {
            showingAI = true
          } label: {
            Label("Zapytaj AI", systemImage: "sparkles")
          }
          .buttonStyle(.bordered).controlSize(.large).fixedSize()
        }
      }
    }.onAppear { draft = alias ?? "" }
      .sheet(isPresented: $showingAI) { StartupAskSheet(item: item) }
  }

  private func commit() {
    guard ready, let name = StartupNames.normalized(draft) else { return }
    save(name)
    draft = name
    editing = false
  }

  private func section<Content: View>(
    _ title: String, note: String, @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(title).font(.headline)
        Spacer()
        Text(note).font(.caption).foregroundStyle(CarePalette.secondary)
      }
      content()
    }.padding(.horizontal, 20).padding(.vertical, 16)
      .background(Color.adaptive(0xFAF9FC, 0x0B080B), in: RoundedRectangle(cornerRadius: 16))
      .overlay(
        RoundedRectangle(cornerRadius: 16).strokeBorder(CarePalette.line).allowsHitTesting(false))
  }

  private func detail(_ name: String, _ value: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text(name).font(.callout).foregroundStyle(CarePalette.secondary)
        .frame(width: 98, alignment: .leading)
      Text(verbatim: value).textSelection(.enabled).font(.body)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}
