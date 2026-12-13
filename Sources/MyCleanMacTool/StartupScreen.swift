import SwiftUI

struct StartupScreen: View {
  @State private var names: StartupNames
  @State private var catalog: StartupCatalog?
  @SessionWorkspace private var workspace
  @State private var refresh = 0
  @FocusState private var searching: Bool
  private let fixture: StartupCatalog?

  init(prefs: UserDefaults, fixture: StartupCatalog? = nil) {
    self.fixture = fixture
    _catalog = State(initialValue: fixture)
    _names = State(initialValue: StartupNames(prefs))
  }

  private var matches: [StartupItem] {
    guard let items = catalog?.items else { return [] }
    let query = workspace.startupQuery
    return query.isEmpty ? items : items.filter { names.matches($0, query: query) }
  }

  var body: some View {
    @Bindable var session = workspace
    let items = matches
    let selectedID = workspace.visibleStartupID(in: items)
    GeometryReader { geo in
      HStack(spacing: 0) {
        VStack(spacing: 0) {
          search
          CarePalette.line.frame(height: 1)
          if let catalog {
            HStack {
              Text("Wpisy · \(items.count) z \(catalog.items.count)").font(face(12, .medium))
              Spacer()
              if catalog.skipped > 0 {
                Text("Pominięto \(catalog.skipped)").font(face(12)).foregroundStyle(Color.amber)
                  .help(
                    "Część plików lub katalogów była niedostępna albo nie spełniała warunków odczytu."
                  )
              }
            }.foregroundStyle(CarePalette.secondary).padding(.horizontal, 16).padding(.vertical, 10)
            List(items, selection: $session.startupID) { item in
              StartupRow(item: item, alias: names.alias(item), selected: selectedID == item.id)
                .tag(item.id)
            }.listStyle(.inset).scrollContentBackground(.hidden)
          } else {
            ProgressView("Szukam wpisów…").padding()
            Spacer()
          }
        }.frame(width: min(332, geo.size.width * 0.35))
          .background(CarePalette.hover)
        CarePalette.line.frame(width: 1)
        if let item = items.first(where: { $0.id == selectedID }) {
          ScrollView {
            StartupItemDetail(item: item, alias: names.alias(item)) { value in
              names.save(value, for: item)
              if !names.matches(item, query: workspace.startupQuery) { workspace.startupQuery = "" }
            }.padding(.horizontal, geo.size.width < 860 ? 24 : 30).padding(.vertical, 24)
          }.id(item.id).frame(maxWidth: .infinity)
        } else if let catalog {
          if catalog.items.isEmpty {
            ContentUnavailableView(
              "Brak wpisów do pokazania", systemImage: "clock",
              description: Text(
                "Sprawdzono definicje LaunchAgents i LaunchDaemons poza katalogiem System."))
          } else if items.isEmpty {
            ContentUnavailableView {
              Label("Brak pasujących wpisów", systemImage: "magnifyingglass")
            } actions: {
              Button("Wyczyść wyszukiwanie") { workspace.startupQuery = "" }
                .buttonStyle(Action())
            }
          } else {
            ContentUnavailableView("Wybierz wpis", systemImage: "sidebar.left")
          }
        } else {
          Spacer()
        }
      }
    }
    .onChange(of: workspace.startupQuery) { _, _ in selectVisible() }
    .task(id: refresh) {
      guard fixture == nil else {
        selectVisible()
        return
      }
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
    guard catalog != nil else { return }
    workspace.startupID = workspace.visibleStartupID(in: matches)
  }

  private var search: some View {
    @Bindable var session = workspace
    return HStack(spacing: 10) {
      HStack(spacing: 7) {
        Button {
          searching = true
        } label: {
          Image(systemName: "magnifyingglass")
        }
        .keyboardShortcut("f").accessibilityLabel("Szukaj wpisu")
        TextField("Szukaj wpisu lub programu", text: $session.startupQuery).textFieldStyle(.plain)
          .focused($searching).font(face(13))
          .onExitCommand {
            workspace.startupQuery = ""
            searching = false
          }
        if !workspace.startupQuery.isEmpty {
          Button {
            workspace.startupQuery = ""
          } label: {
            Image(systemName: "xmark.circle.fill")
          }
          .accessibilityLabel("Wyczyść wyszukiwanie")
        }
      }.padding(.horizontal, 10).frame(height: 34).box(CarePalette.pill, radius: 9)
        .overlay(
          RoundedRectangle(cornerRadius: 9).strokeBorder(
            searching ? CarePalette.blue : CarePalette.line))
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
        Text(verbatim: alias ?? item.suggestedName).font(face(13, .semibold))
        Spacer(minLength: 0)
        if alias != nil {
          Image(systemName: "tag.fill").font(.caption).accessibilityLabel("Własna nazwa")
        }
      }
      Text(verbatim: item.label).font(.system(.caption, design: .monospaced))
        .truncationMode(.middle).foregroundStyle(selected ? .primary : .secondary)
      Text(verbatim: item.trigger).font(face(12)).foregroundStyle(selected ? .primary : .secondary)
    }.lineLimit(1).padding(.vertical, 8).help(item.label)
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
      VStack(alignment: .leading, spacing: 7) {
        Text(item.scope).font(face(12, .semibold)).tracking(0.5).textCase(.uppercase)
          .foregroundStyle(CarePalette.blue)
        Text(verbatim: item.label).font(face(22, .semibold)).tracking(-0.4)
          .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
          .accessibilityAddTraits(.isHeader)
      }
      VStack(alignment: .leading, spacing: 10) {
        detail("Źródło", short(item.id))
        detail("Harmonogram", item.trigger)
        detail("Program", item.executable ?? "Nie ustalono")
        Text("Harmonogram pochodzi z pliku. Nie potwierdza, czy zadanie jest aktywne.")
          .font(face(12)).foregroundStyle(CarePalette.secondary)
      }
      VStack(alignment: .leading, spacing: 10) {
        CarePalette.line.frame(height: 1).padding(.bottom, 6)
        Text("Nazwa w aplikacji").font(face(16, .semibold)).accessibilityAddTraits(.isHeader)
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text("Propozycja").foregroundStyle(CarePalette.secondary)
          Text(verbatim: item.suggestedName).fontWeight(.medium)
          Spacer(minLength: 4)
          Button("Użyj propozycji") {
            draft = item.suggestedName
            editing = true
          }.buttonStyle(.link).foregroundStyle(CarePalette.blue).fixedSize()
        }.font(face(13)).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 8) {
          TextField("Wpisz własną nazwę", text: $draft).textFieldStyle(.roundedBorder)
            .controlSize(.large).focused($editing).onSubmit { commit() }.onExitCommand {
              draft = alias ?? ""
              editing = false
            }
          Button("Zapisz") { commit() }.buttonStyle(Action(prominent: true))
            .disabled(!ready).fixedSize()
          if alias != nil {
            Button("Przywróć") {
              save(nil)
              draft = ""
            }.buttonStyle(Action()).fixedSize()
              .help("Usuń własną nazwę i wróć do propozycji")
          }
        }
        let invalid = !draft.isEmpty && StartupNames.normalized(draft) == nil
        Text(
          invalid
            ? "Użyj jednej linii i maksymalnie 80 znaków."
            : "Nazwę zapisujesz tylko na tym Macu. Wpis w systemie pozostaje bez zmian."
        )
        .font(face(12)).foregroundStyle(invalid ? Color.amber : CarePalette.secondary)
      }
      VStack(spacing: 16) {
        CarePalette.line.frame(height: 1)
        HStack(spacing: 12) {
          VStack(alignment: .leading, spacing: 5) {
            Text("Co robi ten wpis?").font(face(16, .semibold)).accessibilityAddTraits(.isHeader)
            Text("Najpierw zobaczysz, jakie dane otrzyma model.")
              .font(face(12)).foregroundStyle(CarePalette.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 0)
          Button {
            showingAI = true
          } label: {
            Label("Zapytaj AI", systemImage: "sparkles")
          }.buttonStyle(Action()).fixedSize()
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

  private func detail(_ name: String, _ value: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text(name).font(face(13)).foregroundStyle(CarePalette.secondary)
        .frame(width: 98, alignment: .leading)
      Text(verbatim: value).textSelection(.enabled).font(face(13, .medium))
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}
