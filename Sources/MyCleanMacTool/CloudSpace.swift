import SwiftUI

/// A report about Mobile Documents as a whole would also include other app containers.
/// Derive presentation exclusively from the last explicit scan and stored access decision.
struct CloudReading {
  let status: ReadStatus
  let report: Report?
  let previous: Bool

  init(
    home: String, status: ReadStatus, report: Report?, measuredAt: Date?, checkedAt: Date?,
    refreshing: Bool, failed: Bool
  ) {
    self.status = status
    guard let report, report.path == CloudSpace.drive(in: home), report.hasMeasurement else {
      self.report = nil
      previous = false
      return
    }
    self.report = report
    previous =
      refreshing || failed || status != .enabled || measuredAt == nil
      || (checkedAt ?? .distantPast) > (measuredAt ?? .distantPast)
  }

  var amount: String? {
    guard let report else { return nil }
    if report.skipped == 0 { return bytes(report.bytes) }
    // Nothing locally measurable in a partial scan does not prove a zero footprint.
    return report.bytes > 0 ? "≥ " + bytes(report.bytes) : "Brak pełnego odczytu"
  }
}

struct CloudSpace: View {
  @ObservedObject var access: AccessCenter
  @Binding var page: Page
  @EnvironmentObject private var m: Monitor

  nonisolated static func drive(in home: String) -> String {
    Area.icloud.path(in: home) + "/com~apple~CloudDocs"
  }

  var body: some View {
    let reading = CloudReading(
      home: access.home, status: access.states[.icloud] ?? .unknown, report: m.cloudReport,
      measuredAt: m.cloudMeasuredAt, checkedAt: access.checked[Area.icloud.rawValue],
      refreshing: m.running == .cloud, failed: m.cloudError != nil)
    if let report = reading.report, let amount = reading.amount {
      DiskHeadline(
        label: reading.previous ? "Poprzedni wynik · na tym Macu" : "Lokalne kopie iCloud Drive",
        value: amount, detail: summary(report)
      ) {
        if reading.status == .enabled { accessLink }
        primary(reading)
      }
      if let error = m.cloudError { warning(error) }
      if reading.status == .enabled {
        if report.skipped > 0 {
          warning(
            "Wynik częściowy. Pominięte pozycje mogą obejmować pliki dostępne tylko w chmurze.")
          omissions(report.skipped, report.errors)
        }
        if !report.entries.isEmpty {
          entries(report)
        } else if report.skipped == 0 {
          Text("Nie znaleziono lokalnych plików.").small()
        }
      } else {
        warning("Ostatni test dostępu · " + reading.status.rawValue)
      }
    } else {
      start(reading)
    }
    VStack(alignment: .leading, spacing: 14) {
      CarePalette.line.frame(height: 1)
      DisclosureGroup("Co obejmuje pomiar?") {
        VStack(alignment: .leading, spacing: 8) {
          Text(
            "Test dostępu dotyczy folderu Mobile Documents. Mierzymy tylko podfolder iCloud Drive, z pominięciem osobnych kontenerów aplikacji."
          )
          Text(verbatim: Self.drive(in: "~")).textSelection(.enabled)
          Text(
            "Skaner odczytuje metadane i pomija dane oznaczone jako zdalne. Lokalne kopie są już częścią zajętości dysku Maca. Ten pomiar nie określa zajętości konta iCloud."
          )
        }.small().fixedSize(horizontal: false, vertical: true).padding(.top, 8)
      }
    }
  }

  private func start(_ reading: CloudReading) -> some View {
    let ready = reading.status == .enabled
    return VStack(spacing: 0) {
      Image(systemName: "icloud").font(.system(size: 34, weight: .medium))
        .foregroundStyle(CarePalette.blue).frame(width: 76, height: 76)
        .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityHidden(true)
      Text("Ile miejsca zajmuje iCloud Drive na tym Macu?")
        .font(face(24, .bold)).tracking(-0.6).padding(.top, 20).accessibilityAddTraits(.isHeader)
      Text(
        ready
          ? "Sprawdź rozmiar lokalnych kopii bez pobierania plików z iCloud."
          : "W Dostępach sprawdź odczyt folderu Mobile Documents. Potem wróć tutaj, aby zmierzyć lokalne kopie iCloud Drive."
      )
      .font(face(14)).foregroundStyle(CarePalette.secondary).lineSpacing(3)
      .frame(maxWidth: 450).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
      primary(reading).padding(.top, 24)
      if let error = m.cloudError {
        warning(error).frame(maxWidth: 480).padding(.top, 14)
      } else if !ready {
        Text("Mobile Documents · " + reading.status.rawValue).small().padding(.top, 14)
      }
      if ready { accessLink.padding(.top, 14) }
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 355)
  }

  private var accessLink: some View {
    Button("Dostęp do iCloud Drive") { page = .access }
      .buttonStyle(.link).foregroundStyle(CarePalette.blue).font(face(13))
  }

  @ViewBuilder private func primary(_ reading: CloudReading) -> some View {
    if reading.status != .enabled {
      Button {
        page = .access
      } label: {
        Label("Przejdź do Dostępów", systemImage: "lock")
      }.buttonStyle(Action(prominent: true))
    } else if m.running == .cloud {
      Text(m.stoppingScan ? "Zatrzymywanie…" : "Pomiar lokalnych kopii…").small()
    } else {
      Button {
        guard access.states[.icloud] == .enabled, m.running == nil else { return }
        m.scan(.cloud, roots: [Self.drive(in: access.home)])
      } label: {
        Label(
          reading.report == nil ? "Zmierz lokalne kopie" : "Zmierz ponownie",
          systemImage: reading.report == nil ? "internaldrive" : "arrow.clockwise")
      }.buttonStyle(Action(prominent: true)).disabled(m.running != nil)
    }
  }

  private func summary(_ report: Report) -> String {
    let count = "Odczytane pliki · \(report.files)"
    guard let date = m.cloudMeasuredAt else { return count }
    return count + "   ·   "
      + date.formatted(
        .dateTime.day().month(.twoDigits).hour().minute().second().locale(
          Locale(identifier: "pl_PL")))
  }

  private func warning(_ text: String) -> some View {
    Label(text, systemImage: "info.circle").font(face(13)).foregroundStyle(Color.amber)
      .fixedSize(horizontal: false, vertical: true)
  }

  private func entries(_ report: Report) -> some View {
    Panel("Największe foldery i pliki", "folder") {
      LazyVStack(spacing: 0) {
        ForEach(report.entries) { entry in
          HStack(spacing: 12) {
            Text(verbatim: entry.name).lineLimit(1).truncationMode(.middle).help(entry.path)
              .textSelection(.enabled)
            Spacer()
            Text(bytes(entry.bytes)).font(face(14, .semibold)).monospacedDigit().fixedSize()
          }.padding(.vertical, 12).overlay(alignment: .bottom) { CarePalette.line.frame(height: 1) }
            .accessibilityElement(children: .combine)
        }
      }
    }
  }
}
