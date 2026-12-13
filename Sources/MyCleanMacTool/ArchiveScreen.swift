import SwiftUI

struct ArchiveScreen: View {
  @EnvironmentObject private var m: Monitor
  @Binding var page: Page
  var volume: ExternalVolume? = nil
  var connected = false
  @State private var query = ""
  @State private var limit = 100
  @State private var exceptions = false
  @State private var results: (filter: ArchiveFilter, indices: [Int])?

  @FocusState private var searching: Bool

  var body: some View {
    if let volume {
      Button {
        page = .external
      } label: {
        Label(volume.name, systemImage: "chevron.left").lineLimit(1).truncationMode(.middle)
      }.buttonStyle(.link).foregroundStyle(CarePalette.blue)
      if !connected {
        Label(
          "Dysk odłączony. Podłącz go ponownie, aby przygotować nowy plan.",
          systemImage: "externaldrive.badge.exclamationmark"
        )
        .font(face(13)).foregroundStyle(Color.amber)
      }
    }
    Group {
      if m.running == .archive,
        volume == nil || volume?.id.uppercased() == m.scanVolume?.uppercased()
      {
        ProgressView("Przygotowuję plan na podstawie nazw i metadanych…")
          .frame(maxWidth: .infinity, minHeight: 340)
      } else if let selection = m.archive,
        volume?.matches(selection.plan.volume, path: selection.plan.root) != false
      {
        summary(selection)
        table(selection)
        Button("Wróć do Auto Care") { page = .overview }.buttonStyle(.link).foregroundStyle(
          CarePalette.blue)
      } else if volume == nil || connected {
        ready
      }
    }
    .onChange(of: m.archive?.plan.measuredAt) {
      query = ""
      exceptions = false
      limit = 100
      results = nil
    }
  }

  private func choose(_ initial: Bool) -> some View {
    Button {
      if let volume {
        guard connected else { return }
        volume.start(.archive, monitor: m)
        return
      }
      guard let path = m.choose() else { return }
      m.scan(.archive, roots: [path])
    } label: {
      Label(initial ? "Zaproponuj porządek…" : "Nowy plan…", systemImage: "folder")
    }.buttonStyle(Action(prominent: initial))
      .disabled(m.running != nil || m.exporting || (volume != nil && !connected))
      .fixedSize()
  }

  @ViewBuilder private var ready: some View {
    VStack(spacing: 0) {
      Image(systemName: "externaldrive").font(.system(size: 34, weight: .medium))
        .foregroundStyle(CarePalette.blue).frame(width: 76, height: 76)
        .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityHidden(true)
      Text("Zaplanuj porządek w archiwum").font(face(24, .bold)).tracking(-0.6)
        .padding(.top, 20).accessibilityAddTraits(.isHeader)
      Text(
        "Wybierz folder. Zobacz, jak pogrupować pliki według typu i zachować układ podfolderów."
      )
      .font(face(14)).foregroundStyle(CarePalette.secondary).lineSpacing(3)
      .frame(maxWidth: 430).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
      choose(true).padding(.top, 24)
      Text("Tylko podgląd. Pliki pozostaną na miejscu.").small().padding(.top, 14)
      Button("Sprawdź dostęp do dysku") { page = .access }
        .buttonStyle(.link).foregroundStyle(CarePalette.blue).font(face(13)).padding(.top, 12)
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 355)
      .overlay(alignment: .bottom) { CarePalette.line.frame(height: 1) }
    DisclosureGroup("Jak powstaje plan?") {
      Text(
        "Aplikacja sprawdza nazwy i metadane do 100 000 pozycji. Pakiety, repozytoria i niejednoznaczne nazwy wymagają osobnego sprawdzenia. Plan możesz zapisać jako plik JSON."
      )
      .small().fixedSize(horizontal: false, vertical: true).padding(.top, 6)
    }.font(face(13, .medium))
  }

  private func summary(_ selection: ArchiveSelection) -> some View {
    let plan = selection.plan
    let time = plan.measuredAt.formatted(
      .dateTime.day().month().hour().minute().locale(Locale(identifier: "pl_PL")))
    return VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 10) {
        VStack(alignment: .leading, spacing: 4) {
          Text("Plan archiwum · \(time)").font(face(12, .semibold)).tracking(0.5)
            .textCase(.uppercase).foregroundStyle(CarePalette.blue)
          Text(verbatim: short(plan.root)).font(face(20, .semibold))
            .lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(plan.root)
        }.accessibilityAddTraits(.isHeader)
        Spacer(minLength: 4)
        choose(false)
        Button {
          m.exportPlan()
        } label: {
          Label(
            m.exporting ? "Eksportowanie…" : "Eksportuj plan JSON…",
            systemImage: "square.and.arrow.up")
        }.buttonStyle(Action(prominent: true)).disabled(m.exporting || m.live == nil).fixedSize()
      }
      HStack {
        DisclosureGroup {
          VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: short(plan.root)).textSelection(.enabled)
            if let total = plan.totalBytes, let free = plan.freeBytes, total > 0,
              (0...total).contains(free)
            {
              Text(
                "Zajęte \(bytes(total - free)) (\(decimal(100 * Double(total - free) / Double(total), 0))%) · Wolne \(bytes(free))"
              )
              .monospacedDigit()
            }
            Text("Po zmianie zawartości dysku utwórz nowy plan.")
          }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
        } label: {
          Label(plan.volumeName ?? "Wybrany dysk", systemImage: "externaldrive")
        }.foregroundStyle(CarePalette.secondary)
        Spacer()
        Button("Sprawdź dostępy") { page = .access }.buttonStyle(.link).foregroundStyle(
          CarePalette.blue
        ).fixedSize()
      }.font(face(13))
      omissions(plan.skipped, plan.errors)
      Label(
        "Pliki pozostaną na miejscu. JSON zawiera prywatne ścieżki wszystkich pozycji i powody pominięć.",
        systemImage: "lock"
      ).small().fixedSize(horizontal: false, vertical: true)
    }
  }

  private func table(_ selection: ArchiveSelection) -> some View {
    let plan = selection.plan
    let filter = ArchiveFilter(scan: plan.measuredAt, query: query, exceptions: exceptions)
    let unfiltered = query.isEmpty && !exceptions
    let rows = unfiltered ? Array(plan.rows.indices.prefix(limit)) : results?.indices ?? []
    let count = selection.proposed
    return VStack(alignment: .leading, spacing: 12) {
      CarePalette.line.frame(height: 1)
      HStack {
        Text("Cały plan").font(face(16, .semibold)).accessibilityAddTraits(.isHeader)
        Text(
          "Wybrano \(selection.count) z \(count) propozycji · \(bytes(selection.bytes)) na dysku"
        )
        .font(face(13)).foregroundStyle(CarePalette.secondary).monospacedDigit()
        Spacer()
        HStack(spacing: 14) {
          Button("Zaznacz wszystko") { m.archive?.setAll(true) }
            .disabled(selection.count == count).opacity(selection.count == count ? 0.5 : 1)
          Button("Odznacz wszystko") { m.archive?.setAll(false) }
            .disabled(selection.count == 0).opacity(selection.count == 0 ? 0.5 : 1)
        }.buttonStyle(.link).foregroundStyle(CarePalette.blue).font(face(13))
      }
      Text(
        "Obie akcje obejmują też wyniki ukryte przez filtr. Zdjęcia i powiązane pliki XMP lub AAE wybierasz razem."
      ).small()
      HStack(spacing: 18) {
        TextField("Szukaj w ścieżkach i kategoriach", text: $query).textFieldStyle(.roundedBorder)
          .focused($searching).onChange(of: query) { limit = 100 }
          .onExitCommand {
            query = ""
            searching = false
          }
        Toggle("Tylko do sprawdzenia (\(plan.rows.count - count))", isOn: $exceptions)
          .onChange(of: exceptions) { limit = 100 }.fixedSize()
      }.font(face(13))
      if !unfiltered && results?.filter != filter {
        ProgressView("Filtrowanie…").controlSize(.small)
      } else if rows.isEmpty {
        Text(plan.rows.isEmpty ? "Brak pozycji w planie." : "Brak wyników dla tego filtra.").small()
      } else {
        HStack {
          Text("Plik i proponowana ścieżka")
          Spacer()
          Text("Na dysku")
        }.small()
        LazyVStack(alignment: .leading, spacing: 10) {
          ForEach(rows.prefix(limit), id: \.self) { i in
            CarePalette.line.frame(height: 1)
            row(plan.rows[i], index: i)
          }
        }
        if (unfiltered ? plan.rows.count : rows.count) > limit {
          Button("Pokaż kolejne 100") { limit += 100 }
        }
      }
    }.task(id: filter) {
      guard !unfiltered, results?.filter != filter else { return }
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
