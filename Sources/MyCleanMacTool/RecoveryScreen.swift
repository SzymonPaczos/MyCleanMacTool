import SwiftUI

enum CarePalette {
  static let ink = Color.adaptive(0x19151A, 0xFFFFFF)
  static let figure = Color.adaptive(0x211C24, 0xF2F2F4)
  static let secondary = Color.adaptive(0x5E5965, 0xA8A7B0)
  static let line = Color.adaptive(0xE5E1E9, 0x2B282B)
  static let pill = Color.adaptive(0xFAF8FD, 0x141114)
  static let hover = Color.adaptive(0xF1ECF9, 0x19151A)
  static let violet = Color.adaptive(0x7331CE, 0x9B5CF6)
  static let glow = Color.adaptive(0x9457EB, 0x9B5CF6)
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
    VStack(alignment: .leading, spacing: 28) {
      hero(result)
      if let warning = warning(snapshot, result) {
        HStack(spacing: 12) {
          Label(warning.message, systemImage: "info.circle")
            .foregroundStyle(Color.amber).fixedSize(horizontal: false, vertical: true)
          if warning.destination == .access {
            link("Sprawdź dostępy", .access)
          } else if warning.destination == .settings {
            link("Zmień foldery", .settings)
          }
        }.font(face(13))
      }
      if !groups.isEmpty {
        VStack(spacing: 0) {
          HStack {
            Text("Do sprawdzenia").font(face(16, .semibold)).tracking(-0.2)
            Spacer()

          }.padding(.bottom, 12)
          CarePalette.line.frame(height: 1)
          ForEach(groups) { group in
            CareSource(group: group) { inspect(group.id) }
              .focused($keyFocus, equals: CareSelection(category: group.id))
              .accessibilityFocused($spokenFocus, equals: CareSelection(category: group.id))
            CarePalette.line.frame(height: 1)
          }
        }
      }
    }
    .foregroundStyle(CarePalette.ink)
    .padding(.horizontal, 32).padding(.top, 28).padding(.bottom, 32)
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
  private var busy: Bool { m.running == .archive || m.running == .browse }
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

  private func hero(_ result: RecoveryEstimate?) -> some View {
    let groups = result?.groups ?? []
    let previous = result != nil && (m.recoveryScanning || m.recoveryError != nil)
    let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
    return VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        Circle().fill(CarePalette.glow).frame(width: 8, height: 8)
        Text(previous ? "Poprzedni szacunek" : "Potencjalnie do odzyskania")
          .font(face(13, .medium)).foregroundStyle(CarePalette.secondary)
        if result?.partial == true {
          Text("· Wynik częściowy").font(face(13, .medium)).foregroundStyle(Color.amber)
        }
      }
      Text(result.map { bytes($0.bytes) } ?? "—")
        .font(face(84, .light)).tracking(-4.2).monospacedDigit()
        .foregroundStyle(CarePalette.figure).lineLimit(1).minimumScaleFactor(0.52)
        .frame(maxWidth: 360, alignment: .leading).padding(.vertical, 3)
      Text(subtitle(result)).font(face(15)).foregroundStyle(CarePalette.secondary)
        .fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 12) {
        scanButton
        if !groups.isEmpty {
          Button {
            inspect(nil)
          } label: {
            Label("Pokaż wszystkie", systemImage: "folder")
              .font(face(13.5, .medium)).padding(.horizontal, 18)
              .frame(height: 40).box(CarePalette.pill, radius: 20)
          }.buttonStyle(.plain).help("Pokaż foldery ze wszystkich kategorii według rozmiaru")
            .focused($keyFocus, equals: CareSelection(category: nil))
            .accessibilityFocused($spokenFocus, equals: CareSelection(category: nil))
        }
      }.padding(.top, 24)
    }
    .frame(maxWidth: 370, alignment: .leading)
    .padding(.horizontal, 36).padding(.vertical, 34)
    .frame(maxWidth: .infinity, minHeight: 268, alignment: .leading)
    .background {
      GeometryReader { geo in
        if geo.size.width >= 610 {
          AutoCareGraphic(result: result)
            .frame(width: min(geo.size.width * 0.425, geo.size.width - 392))
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
      }.allowsHitTesting(false).accessibilityHidden(true)
    }
    .background(
      LinearGradient(
        colors: [.adaptive(0xFFFFFF, 0x0C080E), .adaptive(0xF7F1FF, 0x060307)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    )
    .clipShape(shape).overlay(shape.strokeBorder(CarePalette.line).allowsHitTesting(false))
  }

  private func subtitle(_ result: RecoveryEstimate?) -> String {
    if m.recoveryScanning || (result == nil && m.running == .watch) { return "Skanuję foldery…" }
    if m.paths.isEmpty { return "Wybierz foldery do skanowania." }
    guard let result else { return "Sprawdź, ile miejsca możesz odzyskać." }
    if result.bytes == 0 { return "W sprawdzonych folderach brak propozycji." }
    let count = result.groups.reduce(0) { $0 + $1.count }
    return count == 1 ? "W jednym folderze" : "W \(count) folderach"
  }

  private func startScan() {
    if m.paths.isEmpty { page = .settings } else { m.scanForRecovery() }
  }

  private var scanButton: some View {
    Group {
      if m.recoveryScanning {
        Button {
          m.cancelRecovery()
        } label: {
          HStack(spacing: 8) {
            ProgressView().controlSize(.small).tint(.white).accessibilityHidden(true)
            Text("Anuluj")
          }
        }.accessibilityLabel("Anuluj skan").disabled(cancelled)
      } else {
        Button(action: startScan) {
          Label(
            m.paths.isEmpty ? "Wybierz foldery" : "Skanuj Maca",
            systemImage: m.paths.isEmpty ? "folder" : "arrow.clockwise")
        }
        .keyboardShortcut(inspectorOpen || m.paths.isEmpty ? nil : .defaultAction)
        .background {
          // SwiftUI assigns one keyboard shortcut per button. Keep the existing shortcut
          // as an alias while Return belongs to the scan only outside the inspector.
          Button(action: startScan) { Color.clear.frame(width: 0, height: 0) }
            .buttonStyle(.plain).keyboardShortcut("s", modifiers: [.command, .shift])
            .accessibilityHidden(true).allowsHitTesting(false)
        }
        .disabled(busy)
      }
    }
    .buttonStyle(ScanAction())
  }
}

private struct ScanAction: ButtonStyle {
  @Environment(\.isEnabled) private var enabled
  @State private var hovering = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(face(14, .semibold))
      .foregroundStyle(.white).padding(.horizontal, 22).frame(height: 40)
      .background(hovering ? Color.adaptive(0x6626B9, 0x8946E8) : CarePalette.violet, in: Capsule())
      .shadow(color: CarePalette.glow.opacity(0.32), radius: 12, y: 6)
      .contentShape(Capsule())
      .opacity(enabled ? (configuration.isPressed ? 0.82 : 1) : 0.65)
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
    if group.title.contains("aplikacji") { return "app.dashed" }
    return "shippingbox"
  }

  var body: some View {
    Button(action: open) {
      HStack(spacing: 14) {
        Image(systemName: icon).font(.system(size: 18))
          .foregroundStyle(hovering ? CarePalette.ink : CarePalette.secondary)
          .frame(width: 36, height: 36).box(CarePalette.pill, radius: 8)
        VStack(alignment: .leading, spacing: 2) {
          Text(group.title).font(face(15, .medium))
          if let first = group.largest.first {
            HStack(spacing: 6) {
              Text(short(first.path)).lineLimit(1).truncationMode(.middle)
              if group.count > 1 { Text("+\(group.count - 1)").fixedSize() }
            }.font(face(12.5)).foregroundStyle(CarePalette.secondary)
          }
        }
        Spacer(minLength: 4)
        Text(bytes(group.bytes)).font(face(15, .medium)).monospacedDigit().fixedSize()
        Image(systemName: "chevron.right").font(.system(size: 12, weight: .medium))
          .foregroundStyle(CarePalette.secondary).frame(width: 20)
      }
      .padding(.horizontal, 12).padding(.vertical, 16)
      .background(hovering ? CarePalette.hover : Color.clear).contentShape(Rectangle())
    }.buttonStyle(.plain).onHover { hovering = $0 }.accessibilityHint("Pokaż foldery")
  }
}
