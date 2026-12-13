import SwiftUI

enum CarePalette {
  static let ink = Color.adaptive(0x080808, 0xFAFAFE)
  static let figure = Color.adaptive(0x111111, 0xFFFFFF)
  static let secondary = Color.adaptive(0x55555F, 0xBEC3D3)
  static let line = Color.adaptive(0xE5E7EB, 0x33394D)
  static let pill = Color.adaptive(0xFFFFFF, 0x1A1D29)
  static let hover = Color.adaptive(0xF9FAFB, 0x1B1F30)
  static let blue = Color.adaptive(0x2563EB, 0x80A9FF)
  static let tile = Color.adaptive(0xF6F3FF, 0x202335)
  static let sidebar = Color.adaptive(0xF5F2FF, 0x171924)
  static let violet = blue
  static let glow = blue
}

struct CareSelection: Hashable {
  let category: String?

  func isAvailable(in ids: [String]) -> Bool {
    category.map(ids.contains) ?? !ids.isEmpty
  }
}

struct CareNotice {
  let message: String
  let destination: Page?

  init(_ message: String, _ destination: Page? = nil) {
    self.message = message
    self.destination = destination
  }

  // Use only recorded metadata. Never inspect a skipped path or infer denial from an error string.
  static func coverage(of snapshot: Snapshot, estimate: RecoveryEstimate) -> CareNotice? {
    guard estimate.partial else { return nil }
    let reports = snapshot.reports
    if reports.contains(where: {
      $0.rootStatus == .denied || $0.denied?.isEmpty == false
        || $0.accessFailures?.values.contains(.denied) == true
    }) {
      return CareNotice("Brak dostępu do części folderów.", .access)
    }
    if reports.contains(where: { $0.hasMeasurement && $0.volume != snapshot.sample.disk }) {
      return CareNotice("Pominięto foldery z innego dysku.", .settings)
    }
    if reports.contains(where: { $0.rootStatus == .missing || $0.rootStatus == .unavailable }) {
      return CareNotice("Nie znaleziono lub nie odczytano wybranego folderu.", .settings)
    }
    var roots = [String]()
    for report in reports where report.hasMeasurement && report.recovery != nil {
      let root = AccessScope.normalized(report.path)
      if roots.contains(where: { Scanner.overlaps($0, root) }) {
        return CareNotice("Nakładające się foldery policzono raz.", .settings)
      }
      roots.append(root)
    }
    let excluded = Set(reports.flatMap { $0.excluded ?? [] })
    let areas = Area.allCases.filter { excluded.contains($0.rawValue) }
    if let first = areas.first {
      let more = areas.count > 1 ? " +\(areas.count - 1)" : ""
      return CareNotice("Poza zakresem · " + first.title + more, .access)
    }
    let skipped = reports.reduce(0) { $0 + $1.skipped }
    return skipped > 0 ? CareNotice("Pominięcia w skanie · \(skipped)") : nil
  }
}

extension CleanupCategory {
  // The scan also counts other pip and Yarn layouts. Only offer the supported root.
  func includesScanFolder(_ path: String, home: String) -> Bool {
    let target = home + "/" + root.joined(separator: "/")
    return target == path || target.hasPrefix(path + "/")
  }
}

struct RecoveryScreen: View {
  @EnvironmentObject private var m: Monitor
  @Binding var page: Page
  @Binding var selection: CareSelection?
  @FocusState private var keyFocus: CareSelection?
  @AccessibilityFocusState private var spokenFocus: CareSelection?
  private var inspectorOpen: Bool { selection != nil }

  var body: some View {
    let snapshot = m.snapshots.last
    let result = snapshot?.recovery
    let groups = result?.groups ?? []
    let categories = groups.compactMap { group -> CleanupCategory? in
      guard let category = CleanupCategory.matching(group.id),
        group.largest.isEmpty
          || group.largest.contains(where: {
            category.includesScanFolder($0.path, home: m.access.home)
          })
      else { return nil }
      return category
    }
    let notice = warning(snapshot, result)
    Group {
      if let result, let snapshot {
        VStack(alignment: .leading, spacing: 20) {
          resultHeader(result, sample: snapshot.sample)
          if let first = categories.first {
            HStack(spacing: 16) {
              VStack(alignment: .leading, spacing: 4) {
                Text("Pamięć podręczna " + categories.map(\.title).joined(separator: " · "))
                  .font(face(15, .semibold))
                Text("Sprawdź pliki i wybierz, które przenieść do Kosza.")
                  .font(face(13)).foregroundStyle(CarePalette.secondary)
                  .fixedSize(horizontal: false, vertical: true)
              }
              Spacer(minLength: 4)
              Button {
                m.openCleanup(first)
              } label: {
                Label("Posprzątaj…", systemImage: "trash")
              }.buttonStyle(Action(prominent: true)).disabled(m.running != nil)
                .help(
                  m.running == nil
                    ? "Sprawdź pliki pamięci podręcznej" : "Zaczekaj na zakończenie skanu")
            }.padding(.horizontal, 18).padding(.vertical, 16).box(CarePalette.tile, radius: 14)
          }
          if let notice { message(notice) }
          if !groups.isEmpty {
            VStack(spacing: 0) {
              HStack {
                Text("Co zajmuje miejsce").font(face(16, .semibold)).accessibilityAddTraits(
                  .isHeader)
                Spacer()
                Text("Od największych").font(face(12)).foregroundStyle(CarePalette.secondary)
              }.padding(.bottom, 12)
              CarePalette.line.frame(height: 1)
              ForEach(groups) { group in
                CareSource(group: group) { inspect(group.id) }
                  .focused($keyFocus, equals: CareSelection(category: group.id))
                  .accessibilityFocused($spokenFocus, equals: CareSelection(category: group.id))
                if group.id != groups.last?.id { CarePalette.line.frame(height: 1) }
              }
            }
          }
        }
        .padding(.horizontal, 44).padding(.top, 32).padding(.bottom, 28)
      } else {
        ready(notice)
      }
    }
    .foregroundStyle(CarePalette.ink)
    .onChange(of: groups.map(\.id)) { _, ids in
      if selection?.isAvailable(in: ids) == false { selection = nil }
    }
    .onChange(of: selection) { old, new in
      guard page == .overview, new == nil, let old, old.isAvailable(in: groups.map(\.id)) else {
        return
      }
      keyFocus = old
      spokenFocus = old
    }
  }

  private func inspect(_ group: String?) {
    selection = CareSelection(category: group)
  }

  private func link(_ title: String, _ destination: Page) -> some View {
    Button(title) { page = destination }
      .buttonStyle(.plain).foregroundStyle(Color.actionTint).fixedSize()
  }

  private var cancelled: Bool { m.recoveryError == "Anulowano skan." }
  private var busy: Bool { m.running != nil && m.running != .watch }
  private func unreadable(_ snapshot: Snapshot?) -> Bool {
    guard let reports = snapshot?.reports, !reports.isEmpty else { return false }
    return reports.allSatisfy { !$0.hasMeasurement }
  }

  // Never surface raw errors or filesystem paths from the scanner in the main view.
  private func warning(_ snapshot: Snapshot?, _ result: RecoveryEstimate?) -> CareNotice? {
    if cancelled { return CareNotice("Anulowano skan.") }
    if busy { return CareNotice("Zaczekaj na zakończenie bieżącego skanu.") }
    if unreadable(snapshot) { return CareNotice("Nie udało się odczytać folderów.", .access) }
    if let error = m.recoveryError {
      if error.hasPrefix("Brak odczytu") || error.hasPrefix("Utracono dostęp") {
        return CareNotice("Nie udało się odczytać folderów.", .access)
      }
      if error.hasPrefix("Zakres pomiarów") { return CareNotice("Zmieniono zakres. Ponów skan.") }
      return CareNotice("Nie udało się ukończyć skanu. Spróbuj ponownie.")
    }
    if let snapshot, let result, result.partial {
      return CareNotice.coverage(of: snapshot, estimate: result)
    }
    if !m.paths.isEmpty && m.paths != [Monitor.home] {
      return CareNotice("Skan obejmuje wybrane foldery.", .settings)
    }
    return nil
  }

  private func message(_ notice: CareNotice) -> some View {
    HStack(spacing: 10) {
      Label(notice.message, systemImage: "info.circle")
        .foregroundStyle(
          notice.destination == .settings || notice.destination == .access
            ? Color.amber : CarePalette.secondary
        )
        .fixedSize(horizontal: false, vertical: true)
      if notice.destination == .access {
        link("Sprawdź dostępy", .access)
      } else if notice.destination == .settings {
        link("Zmień foldery", .settings)
      }
    }.font(face(13))
  }

  private func ready(_ notice: CareNotice?) -> some View {
    VStack(spacing: 0) {
      Image(systemName: "sparkles").font(.system(size: 36, weight: .medium))
        .foregroundStyle(CarePalette.blue)
        .frame(width: 80, height: 80)
        .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityHidden(true)
      Text("Zadbaj o swojego Maca")
        .font(face(24, .bold)).tracking(-0.6)
        .padding(.top, 22).accessibilityAddTraits(.isHeader)
      Text(
        m.paths.isEmpty
          ? "Wybierz foldery, w których chcesz szukać pamięci podręcznych i plików kompilacji."
          : "Sprawdź, ile miejsca zajmują pamięci podręczne, pobrane pakiety i pliki kompilacji."
      )
      .font(face(14)).foregroundStyle(CarePalette.secondary).lineSpacing(4)
      .frame(maxWidth: 400).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
      scanButton.padding(.top, 28)
      if let notice {
        message(notice).padding(.top, 16)
      } else {
        Text("Skan nie zmienia ani nie usuwa plików.")
          .font(face(12)).foregroundStyle(CarePalette.secondary).padding(.top, 16)
      }
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: 480).padding(.horizontal, 24)
    .frame(maxWidth: .infinity, minHeight: 500)
  }

  private func resultHeader(_ result: RecoveryEstimate, sample: Sample) -> some View {
    let count = result.groups.reduce(0) { $0 + $1.count }
    let previous = m.running == .watch || m.recoveryError != nil
    return VStack(alignment: .leading, spacing: 8) {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .center, spacing: 18) {
          total(result).fixedSize()
          Spacer(minLength: 0)
          actions(result).fixedSize()
        }
        VStack(alignment: .leading, spacing: 16) {
          total(result)
          actions(result)
        }
      }
      HStack(spacing: 8) {
        if result.partial {
          Text("Wynik częściowy").fontWeight(.semibold).foregroundStyle(Color.amber)
          Text("·").accessibilityHidden(true)
        }
        Text(count == 0 ? "Brak propozycji w sprawdzonych folderach." : folderCount(count))
        if previous {
          Text("·").accessibilityHidden(true)
          Text("Poprzedni szacunek · " + stamp(sample))
        }
      }
      .font(face(13)).foregroundStyle(CarePalette.secondary)
      .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.bottom, 22)
    .overlay(alignment: .bottom) { CarePalette.line.frame(height: 1) }
  }

  private func total(_ result: RecoveryEstimate) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("Potencjalnie do odzyskania").font(face(12, .semibold))
        .tracking(0.5).textCase(.uppercase).foregroundStyle(CarePalette.blue)
      Text(bytes(result.bytes)).font(face(40, .bold)).tracking(-1.4)
        .monospacedDigit().foregroundStyle(CarePalette.figure)
        .lineLimit(1).minimumScaleFactor(0.80)
    }
    .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    .help("Szacunek obejmuje rozpoznane dane. Faktycznie zwolnione miejsce może być mniejsze.")
  }

  private func actions(_ result: RecoveryEstimate) -> some View {
    HStack(spacing: 10) {
      if !result.groups.isEmpty {
        Button {
          inspect(nil)
        } label: {
          Label("Największe foldery", systemImage: "folder")
        }.buttonStyle(ScanAction(primary: false))
          .help("Pokaż największe foldery ze wszystkich kategorii według rozmiaru")
          .focused($keyFocus, equals: CareSelection(category: nil))
          .accessibilityFocused($spokenFocus, equals: CareSelection(category: nil))
      }
      scanButton
    }
  }

  private func startScan() {
    guard !m.stoppingScan else { return }
    if m.paths.isEmpty { page = .settings } else { m.scanForRecovery() }
  }

  private var scanButton: some View {
    let active = m.running == .watch
    let title = m.paths.isEmpty ? "Wybierz foldery" : active ? "Pokaż skan" : "Skanuj Maca"
    let symbol = m.paths.isEmpty ? "folder.badge.plus" : active ? "magnifyingglass" : "play"
    return Button(action: startScan) { Label(title, systemImage: symbol) }
      .buttonStyle(ScanAction(primary: true))
      .keyboardShortcut(inspectorOpen || m.paths.isEmpty ? nil : .defaultAction)
      .background {
        // SwiftUI assigns one keyboard shortcut per button. Keep the existing alias.
        Button(action: startScan) { Color.clear.frame(width: 0, height: 0) }
          .buttonStyle(.plain).keyboardShortcut("s", modifiers: [.command, .shift])
          .accessibilityHidden(true).allowsHitTesting(false)
      }
      .disabled(busy || m.stoppingScan || inspectorOpen)
  }
}

private func folderCount(_ count: Int) -> String {
  if count == 1 { return "1 folder" }
  let few = (2...4).contains(count % 10) && !(12...14).contains(count % 100)
  return "\(count) " + (few ? "foldery" : "folderów")
}

private struct ScanAction: ButtonStyle {
  let primary: Bool
  @Environment(\.isEnabled) private var enabled
  @State private var hovering = false

  func makeBody(configuration: Configuration) -> some View {
    let tint = hovering && enabled ? Color.adaptive(0x1D4ED8, 0xA1C1FF) : CarePalette.blue
    let fill = primary ? tint : hovering ? CarePalette.hover : Color.clear
    let text = primary ? Color.adaptive(0xFFFFFF, 0x0C1731) : CarePalette.figure
    configuration.label.font(face(14, .medium)).foregroundStyle(text)
      .padding(.horizontal, primary ? 26 : 22).frame(height: 42)
      .background(fill, in: Capsule())
      .overlay(Capsule(style: .circular).strokeBorder(primary ? Color.clear : CarePalette.line))
      .contentShape(Capsule())
      .opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.55)
      .onHover { hovering = $0 }
  }
}

private struct CareSource: View {
  let group: RecoveryGroup
  let open: () -> Void
  @State private var hovering = false

  private var icon: String {
    if group.title.contains("Swift") { return "swift" }
    if group.title.contains("Xcode") { return "hammer" }
    if group.title.contains("Next.js") { return "square.stack.3d.up" }
    if group.title.contains("aplikacji") { return "square.grid.2x2" }
    if group.title.contains("Playwright") { return "globe" }
    if group.title.contains("Homebrew") { return "arrow.down.circle" }
    if group.title.contains("Gradle") { return "wrench.and.screwdriver" }
    return "shippingbox"
  }

  var body: some View {
    Button(action: open) {
      HStack(spacing: 14) {
        Image(systemName: icon).font(.system(size: 18))
          .foregroundStyle(CarePalette.blue)
          .frame(width: 38, height: 38)
          .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 10))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text(group.title).font(face(14, .semibold))
          Text(group.detail).font(face(12)).foregroundStyle(CarePalette.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }.multilineTextAlignment(.leading)
        Spacer(minLength: 4)
        VStack(alignment: .trailing, spacing: 3) {
          Text(bytes(group.bytes)).font(face(14, .semibold))
          Text(folderCount(group.count)).font(face(12)).foregroundStyle(CarePalette.secondary)
        }.monospacedDigit().fixedSize()
        Image(systemName: "chevron.right").font(.system(size: 12, weight: .medium))
          .foregroundStyle(CarePalette.secondary).accessibilityHidden(true)
      }
      .padding(.horizontal, 6).padding(.vertical, 15)
      .background(hovering ? CarePalette.hover : Color.clear).contentShape(Rectangle())
    }.buttonStyle(.plain).onHover { hovering = $0 }.accessibilityHint("Pokaż foldery")
  }
}
