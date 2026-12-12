import SwiftUI

struct ArchiveScreen: View {
  @EnvironmentObject private var m: Monitor
  @Binding var page: Page
  @State private var query = ""
  @State private var limit = 100
  @State private var exceptions = false
  @State private var results: (filter: ArchiveFilter, indices: [Int])?

  var body: some View {
    Heading(
      "Archiwum zewnętrzne",
      "Wybierz folder i sprawdź proponowany układ. Zaznaczenie określa, które pliki dostaną nową ścieżkę w planie."
    )
    HStack(alignment: .top, spacing: 14) {
      Image(systemName: "checkmark.shield").font(.title2).foregroundStyle(Color.actionTint)
      VStack(alignment: .leading, spacing: 4) {
        Text("Tryb podglądu").font(face(14, .bold))
        Text(
          "Skan nie przenosi ani nie usuwa plików. Plan powstaje na podstawie nazw i metadanych."
        ).foregroundStyle(Color.sub)
      }
      Spacer()
      Button("Zaproponuj porządek…") {
        guard let path = m.choose() else { return }
        m.scan(.archive, roots: [path])
      }.buttonStyle(Action(prominent: true)).disabled(m.running != nil).fixedSize()
    }.padding(16).box(.notice)
      .onChange(of: m.archive?.plan.measuredAt) {
        query = ""
        exceptions = false
        limit = 100
      }
    if m.running == .archive {
      ProgressView("Trwa odczyt metadanych…").frame(maxWidth: .infinity)
    } else if let selection = m.archive {
      volume(selection.plan)
      HStack(alignment: .top, spacing: 18) {
        table(selection)
        summary(selection).frame(width: 248)
      }
    } else {
      Panel("Zanim zaczniesz", "externaldrive") {
        Text(
          "Wskaż folder na zamontowanym dysku. Jeden plan obejmuje do 100 000 pozycji. Skan możesz przerwać na pasku stanu."
        )
        Text(
          "Aplikacja zachowuje strukturę podfolderów w każdej kategorii. Pakiety, repozytoria i niejednoznaczne nazwy wymagają osobnego sprawdzenia."
        ).foregroundStyle(Color.sub)
        Button("Sprawdź dostęp do dysku") { page = .access }
      }
    }
  }

  private func volume(_ plan: Archive) -> some View {
    Panel(plan.volumeName ?? "Wybrany wolumen", "externaldrive") {
      Text(short(plan.root)).textSelection(.enabled).font(.system(size: 13, design: .monospaced))
      HStack(spacing: 12) {
        if let total = plan.totalBytes, let free = plan.freeBytes, total > 0,
          (0...total).contains(free)
        {
          metric(
            "Zajęte na wolumenie",
            bytes(total - free) + " · " + decimal(100 * Double(total - free) / Double(total), 0)
              + "%")
          metric("Wolne", bytes(free))
        }
        metric(
          "Ostatni skan",
          plan.measuredAt.formatted(
            .dateTime.day().month().hour().minute().locale(Locale(identifier: "pl_PL"))))
      }
      HStack {
        Text("Odczyt jednorazowy. Po zmianie zawartości dysku utwórz nowy plan.").small()
        Spacer()
        Button("Przejdź do dostępów") { page = .access }
      }
      omissions(plan.skipped, plan.errors)
    }
  }

  private func metric(_ name: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(name).small()
      Text(value).font(face(18, .bold)).monospacedDigit()
    }.frame(maxWidth: .infinity, alignment: .leading).padding(12).box(.canvas, radius: 10)
  }

  private func summary(_ selection: ArchiveSelection) -> some View {
    let count = selection.proposed
    return VStack(alignment: .leading, spacing: 14) {
      Text("Podsumowanie planu").font(face(17, .bold))
      Text("Zaznaczono \(selection.count) z \(count) propozycji")
      metric("Rozmiar na dysku", bytes(selection.bytes))
      Text("To alokacja wybranych plików. Samo uporządkowanie folderów nie zwalnia miejsca.")
        .small()
      Button("Zaznacz wszystko") { m.archive?.setAll(true) }.disabled(selection.count == count)
      Button("Odznacz wszystko") { m.archive?.setAll(false) }.disabled(selection.count == 0)
      Text(
        "Wybór dotyczy całego planu. Pliki XMP i AAE są zaznaczane razem z powiązanymi zdjęciami."
      ).small()
      Divider()
      Button(m.exporting ? "Eksportowanie…" : "Eksportuj plan JSON…") { m.exportPlan() }
        .buttonStyle(Action(prominent: true)).disabled(m.exporting || m.live == nil)
      Text("Eksport zawiera też ścieżki pominiętych pozycji i powody pominięcia.").small()
      Button("Wróć do przeglądu") { page = .overview }
    }.padding(16).box()
  }

  private func table(_ selection: ArchiveSelection) -> some View {
    let plan = selection.plan
    let filter = ArchiveFilter(scan: plan.measuredAt, query: query, exceptions: exceptions)
    let rows = results?.indices ?? []
    return VStack(alignment: .leading, spacing: 12) {
      Text("Proponowany układ").font(face(17, .bold))
      TextField("Szukaj w ścieżkach i kategoriach", text: $query).textFieldStyle(.roundedBorder)
        .onChange(of: query) { limit = 100 }
      Toggle("Tylko do sprawdzenia (\(plan.rows.count - selection.proposed))", isOn: $exceptions)
        .onChange(of: exceptions) { limit = 100 }
      if results?.filter != filter {
        ProgressView("Filtrowanie…").controlSize(.small)
      } else if rows.isEmpty {
        Text(plan.rows.isEmpty ? "Brak pozycji w planie." : "Brak wyników dla tego filtra.").small()
      } else {
        HStack {
          Text("Uwzględnij · plik i proponowana ścieżka")
          Spacer()
          Text("Na dysku")
        }.small().padding(10).background(Color.canvas)
        LazyVStack(alignment: .leading, spacing: 10) {
          ForEach(rows.prefix(limit), id: \.self) { i in
            row(plan.rows[i], index: i)
            Divider()
          }
        }
        if rows.count > limit { Button("Pokaż kolejne 100") { limit += 100 } }
      }
    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).box()
      .task(id: filter) {
        if results?.filter == filter { return }
        if !query.isEmpty { try? await Task.sleep(for: .milliseconds(130)) }
        guard !Task.isCancelled, let indices = try? await filter.indices(in: plan),
          !Task.isCancelled
        else { return }
        results = (filter, indices)
      }
  }

  private func row(_ proposal: Proposal, index: Int) -> some View {
    HStack(alignment: .top, spacing: 10) {
      if proposal.target != nil {
        Toggle(
          "Uwzględnij \(proposal.source)",
          isOn: Binding(
            get: { m.archive?.isSelected(index) == true },
            set: { m.archive?.set(index, selected: $0) }
          )
        ).labelsHidden().toggleStyle(.checkbox)
      } else {
        Image(systemName: "info.circle").foregroundStyle(Color.amber).frame(width: 16)
      }
      VStack(alignment: .leading, spacing: 4) {
        Text(proposal.source).font(face(13, .semibold)).textSelection(.enabled)
        Text(proposal.target.map { "→ " + $0 } ?? proposal.reason).font(face(12))
          .foregroundStyle(proposal.target == nil ? Color.sub : .actionTint).textSelection(.enabled)
      }.fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 4)
      Text(proposal.allocated.map { bytes($0) } ?? "—").monospacedDigit().fixedSize()
    }
  }
}
