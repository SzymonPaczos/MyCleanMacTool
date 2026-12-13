import SwiftUI

private struct OpenCacheAccessKey: EnvironmentKey {
  static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
  var openCacheAccess: (() -> Void)? {
    get { self[OpenCacheAccessKey.self] }
    set { self[OpenCacheAccessKey.self] = newValue }
  }
}

/// A choice belongs to exactly one verified inventory. Toggling a row never scans the list.
@Observable
final class NPMSelection {
  let files: [NPMBlob]
  let total: Int64
  private var includeAll = false
  private var exceptions = Set<Int>()
  private(set) var size: Int64 = 0

  init(_ files: [NPMBlob]) {
    self.files = files
    total = files.reduce(0) { $0 + $1.bytes }
  }

  var count: Int { includeAll ? files.count - exceptions.count : exceptions.count }

  func includes(_ i: Int) -> Bool {
    files.indices.contains(i) && (includeAll != exceptions.contains(i))
  }

  func set(_ i: Int, to value: Bool) {
    guard files.indices.contains(i), value != includes(i) else { return }
    if value == includeAll { exceptions.remove(i) } else { exceptions.insert(i) }
    size += value ? files[i].bytes : -files[i].bytes
  }

  func setAll(_ value: Bool) {
    includeAll = value
    exceptions.removeAll()
    size = value ? total : 0
  }

  var selected: [NPMBlob] {
    if count == files.count { return files }
    return files.indices.compactMap { includes($0) ? files[$0] : nil }
  }
}

struct NPMCleanupPanel: View {
  @ObservedObject var cleanup: NPMCleanup
  @EnvironmentObject private var model: Monitor
  let showHistory: Bool
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openCacheAccess) private var openCacheAccess
  @State private var pane = Pane.files
  @State private var choices = NPMSelection([])
  @State private var showingPrompt = false
  @State private var confirmation: Confirmation?

  private enum Pane: Hashable {
    case files, history, decisions
  }

  private enum Confirmation {
    case move([NPMBlob], Int64)
    case restore(TrashReceipt)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text("Porządki").font(face(19, .semibold)).accessibilityAddTraits(.isHeader)
        Spacer()
        if confirmation == nil && !cleanup.busy {
          Picker("Porządki", selection: Binding(get: { pane }, set: { prepare($0) })) {
            Text("Pliki").tag(Pane.files)
            Text("Historia").tag(Pane.history)
            Text("Decyzje AI").tag(Pane.decisions)
          }.pickerStyle(.segmented).labelsHidden().frame(width: 285)
          if pane != .decisions {
            let hint = pane == .history ? "Odśwież historię" : "Sprawdź ponownie i wyzeruj wybór"
            Button {
              prepare(pane)
            } label: {
              Image(systemName: "arrow.clockwise").frame(width: 24, height: 24)
            }.buttonStyle(.plain).help(hint)
              .accessibilityLabel(hint).keyboardShortcut("r", modifiers: .command)
          } else {
            Color.clear.frame(width: 24, height: 24)
          }
          Button("Zamknij") { dismiss() }.keyboardShortcut(.cancelAction)
        }
      }
      if cleanup.busy {
        working
      } else if let confirmation {
        confirm(confirmation)
      } else if pane == .decisions {
        DecisionHistoryView(journal: cleanup.journal)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      } else {
        if pane == .files {
          HStack {
            Text("Pamięć podręczna").font(face(14, .semibold))
            Spacer()
            Picker(
              "Pamięć podręczna",
              selection: Binding(
                get: { cleanup.category }, set: { prepare(.files, category: $0) }
              )
            ) {
              ForEach(CleanupCategory.allCases) { category in
                Text(category.title).tag(category)
              }
            }.pickerStyle(.segmented).labelsHidden().frame(width: 246)
              .help("Zmiana kategorii wyzeruje wybór plików")
          }
        }
        if let error = cleanup.error, pane != .files || !needsAccess(cleanup.category) {
          Label(error, systemImage: "exclamationmark.triangle")
            .font(face(13)).foregroundStyle(Color.amber)
            .lineLimit(4).textSelection(.enabled).help(error)
        }
        if pane == .history { journal } else { fileList }
      }
    }
    .padding(24).font(face(14)).foregroundStyle(Color.ink)
    .frame(width: 668, height: 544).background(Color.canvas)
    .interactiveDismissDisabled(cleanup.busy || confirmation != nil)
    .onAppear { prepare(showHistory ? .history : .files) }
    .onReceive(cleanup.$files) { files in
      if pane == .files { choices = NPMSelection(files) }
    }
  }

  private func prepare(_ target: Pane, category: CleanupCategory? = nil) {
    guard !cleanup.busy else { return }
    confirmation = nil
    pane = target
    choices = NPMSelection([])
    if target != .decisions {
      cleanup.prepare(
        model, historyOnly: target == .history, category: category ?? cleanup.category)
    }
  }

  private var working: some View {
    VStack(spacing: 18) {
      ProgressView().controlSize(.regular)
      Text(cleanup.working ?? "Sprawdzam pliki…").font(face(16, .medium))
      if cleanup.canCancel {
        Button("Anuluj") { cleanup.cancel() }.keyboardShortcut(.cancelAction)
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func needsAccess(_ category: CleanupCategory) -> Bool {
    category == .pip && !model.access.scope.enabled.contains(.caches)
  }

  @ViewBuilder private var accessLink: some View {
    if let openCacheAccess {
      Button("Otwórz Dostępy") {
        dismiss()
        openCacheAccess()
      }.buttonStyle(.link)
        .help("Sprawdź dostęp do pamięci podręcznej pip")
    } else {
      Text("Dostępy → Pamięć podręczna").small()
    }
  }

  private var fileList: some View {
    VStack(alignment: .leading, spacing: 12) {
      if needsAccess(cleanup.category) {
        VStack(spacing: 12) {
          Text("Dostęp do pamięci podręcznej pip").font(face(17, .semibold))
          Text(cleanup.error ?? "W zakładce Dostępy wybierz „Pamięć podręczna” i sprawdź dostęp.")
            .foregroundStyle(Color.sub)
          accessLink
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if choices.files.isEmpty {
        empty(
          cleanup.error == nil ? "Brak plików do przeniesienia" : "Lista jest niedostępna",
          detail: cleanup.error == nil
            ? "Do Kosza mogą trafić tylko sprawdzone pliki pamięci \(cleanup.category.title)." : nil
        )
        HStack {
          Spacer()
          Button("Sprawdź ponownie") { prepare(.files) }
        }
      } else {
        HStack {
          Text("Znaleziono \(quantity(choices.files.count)) · \(bytes(choices.total))")
            .font(face(14, .semibold)).monospacedDigit()
            .help(
              "Lista obejmuje tylko sprawdzone pliki. Szacunek Auto Care może uwzględniać pozostałą część pamięci podręcznej."
            )
          Spacer()
          HStack(spacing: 14) {
            Button("Zaznacz wszystkie") { choices.setAll(true) }
              .disabled(choices.count == choices.files.count)
            Button("Odznacz wszystkie") { choices.setAll(false) }
              .disabled(choices.count == 0)
          }.buttonStyle(.link).font(face(13))
        }
        rows(choices.files, editable: true)
        Text(
          cleanup.category == .yarn
            ? "Projekty Plug’n’Play mogą korzystać z tych archiwów bezpośrednio. Przeniesienie ich do Kosza może zatrzymać działanie projektu."
            : "Po przeniesieniu tych plików \(cleanup.category.title) może ponownie pobierać pakiety. Instalacja bez internetu może się nie udać."
        )
        .font(face(13)).foregroundStyle(Color.sub).fixedSize(horizontal: false, vertical: true)
        Divider()
        HStack {
          Text("Wybrano \(quantity(choices.count)) · \(bytes(choices.size))")
            .font(face(15, .semibold)).monospacedDigit()
          Spacer()
          Button("Przenieś do Kosza…") {
            confirmation = .move(choices.selected, choices.size)
          }.buttonStyle(Action(prominent: true))
            .disabled(choices.count == 0 || !cleanup.allowed)
        }
      }
    }
  }

  private func rows(_ files: [NPMBlob], editable: Bool) -> some View {
    List(files.indices, id: \.self) { i in
      let file = files[i]
      HStack(spacing: 12) {
        if editable {
          Toggle(isOn: Binding(get: { choices.includes(i) }, set: { choices.set(i, to: $0) })) {
            fileLabel(file)
          }.toggleStyle(.checkbox)
        } else {
          fileLabel(file)
        }
        Spacer(minLength: 4)
        Text(bytes(file.bytes)).font(face(13, .medium)).monospacedDigit().fixedSize()
        NPMPathButton(path: model.access.home + "/" + file.relativePath)
      }.padding(.vertical, 4)
    }.listStyle(.plain).scrollContentBackground(.hidden).box(Color.panel, radius: 10)
  }

  private func fileLabel(_ file: NPMBlob) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      if let label = file.packageLabel {
        Text(verbatim: label).font(face(14, .semibold)).lineLimit(1).truncationMode(.middle)
      }
      Text(verbatim: "~/" + file.relativePath).font(face(file.packageLabel == nil ? 13 : 12))
        .foregroundStyle(file.packageLabel == nil ? Color.ink : Color.sub)
        .lineLimit(1).truncationMode(.middle)
    }.help(model.access.home + "/" + file.relativePath)
  }

  private var mayConfirm: Bool {
    if model.cleanupReviewer == .off { return true }
    if case .accepted = cleanup.reviewStatus { return true }
    return false
  }

  private var back: some View {
    Button("Anuluj") {
      cleanup.discardReview()
      confirmation = nil
    }.keyboardShortcut(.cancelAction)
  }

  @ViewBuilder private func review(_ action: NPMOperation, ready: Bool = true) -> some View {
    let name = model.cleanupReviewer.title
    if model.cleanupReviewer != .off {
      VStack(alignment: .leading, spacing: 7) {
        HStack(spacing: 10) {
          Label("Ocena planu · " + name, systemImage: "checkmark.shield")
            .font(face(14, .semibold))
          Spacer()
          Button("Pokaż dane") { showingPrompt = true }.buttonStyle(.link)
            .popover(isPresented: $showingPrompt) {
              ScrollView {
                Text(verbatim: action.request.prompt).font(face(13)).textSelection(.enabled)
                  .fixedSize(horizontal: false, vertical: true).padding(18)
              }.frame(width: 440, height: 306)
            }
          switch cleanup.reviewStatus {
          case .idle, .failed:
            Button(cleanup.reviewStatus == .idle ? "Poproś o ocenę" : "Spróbuj ponownie") {
              cleanup.askForReview(action, model: model)
            }.buttonStyle(Action(prominent: true)).disabled(!ready)
          case .waiting: ProgressView().controlSize(.small)
          case .blocked: Text("Wstrzymano").foregroundStyle(Color.amber)
          case .accepted: Text("Zaakceptowano").foregroundStyle(Color.good)
          }
        }
        Group {
          switch cleanup.reviewStatus {
          case .idle:
            Text(
              "Wyślesz opis i liczby bez nazw i ścieżek. Ocena zużywa limit konta. Wynik zapisze się na tym Macu."
            )
          case .waiting: Text("Czekam na ocenę. Pliki pozostają na miejscu.")
          case .failed(let reason), .blocked(let reason), .accepted(let reason):
            Text(verbatim: reason)
          }
        }.fixedSize(horizontal: false, vertical: true).foregroundStyle(Color.sub)
      }.font(face(13)).padding(12).box(CarePalette.tile, radius: 12)
    }
  }

  @ViewBuilder private func confirm(_ action: Confirmation) -> some View {
    switch action {
    case .move(let files, let size):
      Text("Przenieść do Kosza \(quantity(files.count)) o rozmiarze \(bytes(size))?")
        .font(face(18, .semibold)).accessibilityAddTraits(.isHeader)
      Text(
        "Zakończ instalacje \(cleanup.category.title) przed przeniesieniem. Kolejna instalacja może wymagać internetu. Miejsce na dysku może pozostać bez zmian, dopóki pliki są w Koszu."
      )
      .font(face(13)).foregroundStyle(Color.sub).fixedSize(horizontal: false, vertical: true)
      rows(files, editable: false)
      let ready = cleanup.category != .yarn || cleanup.yarnAcknowledged
      if cleanup.category == .yarn {
        VStack(alignment: .leading, spacing: 6) {
          Text(
            "Po przeniesieniu archiwów projekt może nie działać do czasu ich przywrócenia lub ponownej instalacji."
          )
          .font(face(13)).foregroundStyle(Color.amber).fixedSize(horizontal: false, vertical: true)
          Toggle(
            "Rozumiem ryzyko dla projektów Plug’n’Play",
            isOn: Binding(
              get: { cleanup.yarnAcknowledged },
              set: { cleanup.acknowledgeYarnRisk(files, accepted: $0) }
            )
          ).toggleStyle(.checkbox).disabled(cleanup.reviewStatus != .idle)
        }
      }
      review(.move(files), ready: ready)
      HStack {
        // Keep the destructive action away from the previous click target.
        Button("Przenieś do Kosza", role: .destructive) {
          submit { cleanup.move(files, model: model) }
        }.buttonStyle(.borderedProminent).tint(.red).controlSize(.large)
          .disabled(!ready || !mayConfirm || files.isEmpty || !cleanup.allowed)
        Spacer()
        back
      }
    case .restore(let receipt):
      VStack(alignment: .leading, spacing: 16) {
        Text("Przywrócić pliki \(receipt.category.title) do pierwotnych lokalizacji?").font(
          face(18, .semibold)
        )
        .accessibilityAddTraits(.isHeader)
        Text("Do przywrócenia według historii · \(bytes(receipt.remainingBytes))")
          .font(face(15, .medium))
        Text("Aplikacja sprawdzi dostępność i zawartość plików. Nie nadpisze istniejących danych.")
        Text("macOS może poprosić o dostęp do Kosza.").foregroundStyle(Color.sub)
        review(.restore(receipt))
        HStack {
          Button("Przywróć") { submit { cleanup.restore(receipt, model: model) } }
            .buttonStyle(Action(prominent: true)).disabled(!mayConfirm)
          Spacer()
          back
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
  }

  private func submit(_ operation: () -> Void) {
    guard !cleanup.busy, mayConfirm else { return }
    confirmation = nil
    choices = NPMSelection([])
    pane = .history
    operation()
  }

  private var journal: some View {
    VStack(alignment: .leading, spacing: 12) {
      if let outcome = cleanup.outcome {
        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Text(outcome.restored ? "Przywrócono" : "Przeniesiono")
            Spacer()
            Text(bytes(outcome.bytes)).font(face(16, .semibold))
          }
          HStack {
            Text("Zmiana wolnego miejsca na dysku")
            Spacer()
            Text(outcome.change.map { delta($0) } ?? "Nie ustalono")
          }.font(face(13))
          if let warning = outcome.warning {
            Text(verbatim: warning).font(face(13)).foregroundStyle(Color.amber)
              .lineLimit(4).textSelection(.enabled).help(warning)
          }
        }.monospacedDigit().padding(14).box(CarePalette.tile, radius: 12)
      }
      if cleanup.receipts.isEmpty {
        empty("Brak zapisanych operacji", detail: nil)
      } else {
        Text("Historia pokazuje stan po operacji. Pliki mogły później zniknąć z Kosza.").small()
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 12) {
            ForEach(cleanup.receipts) { receipt in
              HStack {
                VStack(alignment: .leading, spacing: 5) {
                  Text(
                    receipt.date,
                    format: .dateTime.day().month(.wide).year().hour().minute().second()
                  )
                  .font(face(14, .semibold))
                  Text(
                    "\(receipt.category.title) · \(quantity(receipt.count)) · przekazano do Kosza \(bytes(receipt.movedBytes))"
                  ).small()
                  if receipt.remainingBytes > 0 {
                    Text(
                      (receipt.inTrash ? "W Koszu po operacji" : "Do sprawdzenia") + " · "
                        + bytes(receipt.remainingBytes)
                    ).font(face(13))
                  } else if receipt.canRestore {
                    Text("Wymaga sprawdzenia po przerwaniu operacji").small()
                  } else if receipt.movedBytes > 0 {
                    Text("Przywrócono wszystkie pliki").small()
                  } else {
                    Text("Brak plików do przywrócenia").small()
                  }
                }
                Spacer()
                if receipt.canRestore && needsAccess(receipt.category) {
                  accessLink
                } else if receipt.canRestore {
                  Button("Przywróć…") { confirmation = .restore(receipt) }
                }
              }
              if receipt.canRestore {
                DisclosureGroup("Jak znaleźć w Koszu") {
                  VStack(alignment: .leading, spacing: 6) {
                    Text(
                      "Jeśli macOS nie pozwala przywrócić plików, otwórz Kosz w Finderze i poszukaj tego folderu."
                    )
                    Text(verbatim: receipt.lookupName).textSelection(.enabled).font(
                      face(13, .semibold))
                    Text(
                      "Jeśli znajdziesz ten folder, wybierz „Odłóż”. Potem wróć tutaj i ponownie wybierz „Przywróć…”, aby odtworzyć pierwotne ścieżki."
                    )
                  }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }.font(face(13)).foregroundStyle(Color.sub)
              }
              if let warning = receipt.warning, warning != cleanup.outcome?.warning {
                Text(verbatim: warning).font(face(13)).foregroundStyle(Color.amber)
                  .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
              }
              Divider()
            }
          }.padding(.trailing, 10)
        }
      }
    }
  }

  private func empty(_ title: String, detail: String?) -> some View {
    VStack(spacing: 10) {
      Text(title).font(face(17, .semibold))
      if let detail { Text(detail).foregroundStyle(Color.sub) }
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func quantity(_ count: Int) -> String {
    if count == 1 { return "1 plik" }
    let few = (2...4).contains(count % 10) && !(12...14).contains(count % 100)
    return "\(count) " + (few ? "pliki" : "plików")
  }
}

private struct NPMPathButton: View {
  let path: String
  @State private var showing = false

  var body: some View {
    Button {
      showing = true
    } label: {
      Image(systemName: "info.circle").frame(width: 24, height: 24).contentShape(Rectangle())
    }.buttonStyle(.plain).foregroundStyle(Color.actionTint)
      .accessibilityLabel("Pokaż pełną ścieżkę").help("Pokaż pełną ścieżkę")
      .popover(isPresented: $showing) {
        VStack(alignment: .leading, spacing: 12) {
          Text("Pełna ścieżka").font(face(14, .semibold))
          Text(verbatim: path).font(face(13)).textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
        }.padding(16).frame(width: 402)
      }
  }
}
