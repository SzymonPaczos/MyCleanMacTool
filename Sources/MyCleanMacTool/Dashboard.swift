import SwiftUI

struct Period: View {
  @Binding var hours: Int
  var body: some View {
    Picker("Okres", selection: $hours) {
      ForEach([1, 24, 72, 168, 336, 720], id: \.self) { h in
        Text(periodLabel(h)).tag(h)
      }
    }
    .pickerStyle(.segmented).labelsHidden().fixedSize()
  }
}

struct DiskHeadline<Actions: View>: View {
  let label: String
  let value: String
  let detail: String
  @ViewBuilder let actions: () -> Actions

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 16) {
        VStack(alignment: .leading, spacing: 4) {
          Text(label).font(face(12, .semibold)).tracking(0.5).textCase(.uppercase)
            .foregroundStyle(CarePalette.blue).lineLimit(1).truncationMode(.middle)
          Text(value).font(face(40, .bold)).tracking(-1.4).monospacedDigit()
            .foregroundStyle(CarePalette.figure).lineLimit(1).minimumScaleFactor(0.6)
            .truncationMode(.middle)
        }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        Spacer(minLength: 0)
        HStack(spacing: 10) { actions() }.fixedSize()
      }
      if !detail.isEmpty {
        Text(detail).font(face(13)).foregroundStyle(CarePalette.secondary)
          .lineLimit(2).truncationMode(.middle).help(detail)
      }
    }
  }
}

private func periodLabel(_ h: Int) -> String { h <= 24 ? "\(h) h" : "\(h / 24) dni" }

private func pp(_ points: Double, signed: Bool = false) -> String {
  let sign = points < 0 ? "−" : signed && points > 0 ? "+" : ""
  let value = abs(points)
  let number = value > 0 && value < 0.001 ? "<0,001" : decimal(value, value < 0.1 ? 3 : 2)
  return sign + number + " p.p."
}

// A scan publishes progress many times. Reuse the ordered history until a measurement,
// a completed scan or the time window changes. Hovering uses binary search on raw samples.
@MainActor private final class OverviewCache {
  struct Key: Equatable {
    let hours: Int, minute: Int, samples: Int, scans: Int
    let disk: String?, total: Int64?
    let first: Double?, last: Double?, firstScan: Double?, lastScan: Double?
  }
  var key: Key?
  var series = PlotSeries([])
  var swings: [DiskSwing] = []
  var scans: [Snapshot] = []
  var volumeName = "Dysk domowy"

  func read(_ m: Monitor, hours: Int) -> OverviewCache {
    let next = Key(
      hours: hours, minute: Int(Date().timeIntervalSince1970 / 60), samples: m.history.count,
      scans: m.snapshots.count, disk: m.live?.disk, total: m.live?.total,
      first: m.history.first?.time, last: m.history.last?.time,
      firstScan: m.snapshots.first?.sample.time, lastScan: m.snapshots.last?.sample.time)
    guard key != next else { return self }
    if !m.isPreview && (key == nil || key?.disk != next.disk) {
      let home = FileManager.default.homeDirectoryForCurrentUser
      volumeName =
        (try? home.resourceValues(forKeys: [.volumeLocalizedNameKey]).volumeLocalizedName)
        ?? "Dysk domowy"
    }
    key = next
    let start = Date().timeIntervalSince1970 - Double(hours * 3600)
    series = PlotSeries(m.period(hours))
    scans = m.snapshots.filter {
      $0.sample.time >= start && $0.sample.disk == next.disk && $0.sample.total == next.total
        && $0.reports.map(\.path) == m.paths
    }
    swings = DiskSwing.largest(in: series.samples, scans: scans)
    return self
  }
}

private struct Stripe: View {
  var amber = false
  var body: some View {
    Canvas { context, size in
      let base = Color(amber ? 0xF5DDB8 : 0xB9D0F0)
      let stroke = Color(amber ? 0xC98A2E : 0x5D8FD6)
      context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
      var marks = Path()
      for x in stride(from: -size.height, through: size.width, by: 8) {
        marks.move(to: CGPoint(x: x, y: 0))
        marks.addLine(to: CGPoint(x: x + size.height, y: size.height))
      }
      context.stroke(marks, with: .color(stroke), lineWidth: 3)
    }.clipped()
  }
}

private struct SpacePanel: View {
  let point: Sample
  @Environment(\.colorScheme) var theme
  private var usedColor: Color { Color(theme == .dark ? 0x809BBD : 0x33465E) }
  private var freeColor: Color { Color(theme == .dark ? 0x414148 : 0xE3E3E8) }

  var body: some View {
    let estimate = CapacityEstimate(sample: point)
    VStack(alignment: .leading, spacing: 10) {
      if let difference = estimate.difference, let important = point.important {
        equation("Dostępne dla ważnych zapisów", bytes(important))
        equation("Różnica względem wolnego miejsca", delta(difference))
        Text("To szacunek macOS. System może zwolnić mniej miejsca.").small()
      } else {
        Text("macOS nie podał szacunku dla ważnych zapisów.").small()
      }
      GeometryReader { g in
        let scale =
          max(0, g.size.width - (estimate.additional > 0 ? 4 : 2)) / CGFloat(max(point.total, 1))
        HStack(spacing: 2) {
          usedColor.frame(width: max(0, scale * CGFloat(estimate.remainingUsed)))
          if estimate.additional > 0 {
            Stripe().frame(width: scale * CGFloat(estimate.additional))
          }
          freeColor
        }.clipShape(RoundedRectangle(cornerRadius: 6))
      }.frame(height: 18).accessibilityHidden(true)
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 227), alignment: .leading)], spacing: 8) {
        key(
          estimate.additional > 0 ? "Pozostałe zajęte" : "Zajęte", estimate.remainingUsed,
          usedColor)
        if estimate.additional > 0 { key("macOS może zwolnić", estimate.additional, Stripe()) }
        key("Wolne teraz", point.free, freeColor)
      }
    }
  }

  private func key(_ name: String, _ size: Int64, _ fill: some View) -> some View {
    HStack(spacing: 6) {
      fill.frame(width: 12, height: 12).clipShape(RoundedRectangle(cornerRadius: 3))
      Text(name + " · " + bytes(size)).small()
    }
  }
}

struct Trend: View {
  let series: PlotSeries
  var heading: String
  var swings: [DiskSwing] = []
  var selected: DiskSwing.ID?
  var select: ((DiskSwing.ID) -> Void)?
  var showTable: (() -> Void)?
  var showDiagnostics: (() -> Void)?
  @State private var cursor: Double?
  init(points: [Sample]) {
    self.series = PlotSeries(points)
    self.heading = "Wahania zajętości w czasie"
  }
  init(
    series: PlotSeries, hours: Int, swings: [DiskSwing], selected: DiskSwing.ID?,
    select: @escaping (DiskSwing.ID) -> Void, showTable: @escaping () -> Void,
    showDiagnostics: (() -> Void)? = nil
  ) {
    self.series = series
    self.heading = "Historia · " + periodLabel(hours)
    self.swings = swings
    self.selected = selected
    self.select = select
    self.showTable = showTable
    self.showDiagnostics = showDiagnostics
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let first = series.samples.first, let last = series.samples.last {
        HStack(spacing: 16) {
          stat("Średnia", decimal(series.average, 2) + "%")
          stat("Zmiana netto", series.range == nil ? "—" : delta(last.used - first.used))
          if let range = series.range {
            stat(
              "Zakres", decimal(range.low.percent, 2) + "–" + decimal(range.high.percent, 2) + "%")
            stat("Rozpiętość", bytes(range.high.used - range.low.used) + " · " + pp(range.spread))
          }
          Spacer(minLength: 0)
          HStack(spacing: 14) {
            if let showTable {
              Button("Tabela pomiarów", action: showTable)
                .help("Pokaż pomiary tego okresu w Monitoringu")
            }
            if let showDiagnostics {
              Button("Diagnostyka", action: showDiagnostics)
                .help("Otwórz porównania skanów i szczegóły pomiarów macOS")
            }
          }.buttonStyle(.plain).foregroundStyle(CarePalette.blue).font(face(13)).fixedSize()
        }
        chart(first, last).accessibilityElement(children: .combine).accessibilityLabel(
          heading + " · " + countLabel(series.samples.count))
        if !swings.isEmpty {
          HStack(spacing: 10) {
            ForEach(swings.indices, id: \.self) { i in
              changeButton(swings[i], index: i, active: swings[i].id == selected)
            }
          }
        } else if showTable != nil {
          Text(
            series.samples.count < 2
              ? "Do porównania potrzeba dwóch pomiarów."
              : "Brak zmian w ciągłych odcinkach wykresu."
          ).small()
        }
      } else {
        Text("Brak pomiarów w tym okresie.")
          .foregroundStyle(Color.sub)
      }
    }
  }

  private func changeButton(_ swing: DiskSwing, index: Int, active: Bool) -> some View {
    Button {
      select?(swing.id)
    } label: {
      HStack(spacing: 8) {
        Text(letters[index]).font(face(14, .bold)).foregroundStyle(active ? Color.white : Color.ink)
          .frame(width: 26, height: 26).background(
            active ? Color(0x0A60C8) : .elevated, in: RoundedRectangle(cornerRadius: 6))
        VStack(alignment: .leading, spacing: 3) {
          Text(delta(swing.change) + " · " + pp(swing.percentagePoints, signed: true))
            .font(face(13, .semibold)).foregroundStyle(active ? Color.selectedText : .ink)
          Text(stamp(swing.start) + " → " + stamp(swing.end)).small()
            .lineLimit(1).minimumScaleFactor(0.82)
        }
      }.padding(6).frame(maxWidth: .infinity, alignment: .leading)
        .background(active ? Color.selectedRow : .clear, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
      .help(swing.before == nil ? "Tylko pomiary dysku" : "Między skanami katalogów")
  }

  private func stat(_ label: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(label).small()
      Text(value).font(face(14, .semibold)).monospacedDigit()
    }
  }

  private func chart(_ first: Sample, _ last: Sample) -> some View {
    let low = series.range?.low.used ?? first.used
    let high = series.range?.high.used ?? last.used
    let span = max(1, last.time - first.time)
    let range = max(1_000_000, Double(high - low) * 1.25)
    let center = Double(low) + Double(high - low) / 2
    let focus = cursor.flatMap(series.nearest) ?? last
    return GeometryReader { geo in
      let width = max(1, geo.size.width - 85)
      let labelInset: CGFloat = 8
      let height = max(1, geo.size.height - 28 - labelInset)
      let xy: (Sample) -> CGPoint = { p in
        CGPoint(
          x: first.time == last.time
            ? geo.size.width / 2 : 78 + width * (p.time - first.time) / span,
          y: height * (0.5 - (Double(p.used) - center) / range))
      }
      let time: (CGFloat) -> Double = { x in first.time + span * (x - 78) / width }
      Canvas { ctx, _ in
        ctx.translateBy(x: 0, y: labelInset)
        for i in 0...3 {
          var h = Path()
          let y = height * Double(i) / 3
          let percent = 100 * (center + range * (0.5 - Double(i) / 3)) / Double(max(1, first.total))
          if percent >= 0 && percent <= 100 {
            let digits = range < Double(first.total) * 0.0003 ? 5 : 2
            let label = Text(decimal(percent, digits) + "%").font(face(11)).foregroundColor(.sub)
            ctx.draw(label, at: CGPoint(x: 70, y: y), anchor: .trailing)
          }
          h.move(to: CGPoint(x: 78, y: y))
          h.addLine(to: CGPoint(x: width + 85, y: height * Double(i) / 3))
          ctx.stroke(
            h, with: .color(Color.sub.opacity(0.2)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        for swing in swings {
          let start = xy(swing.start).x
          let end = xy(swing.end).x
          let rect = CGRect(x: start, y: 0, width: max(2, end - start), height: height)
          let active = swing.id == selected
          ctx.fill(
            Path(rect),
            with: .color((active ? Color.actionTint : Color.sub).opacity(active ? 0.16 : 0.07)))
        }
        var labels = [CGFloat]()
        for i in swings.indices.sorted(by: {
          swings[$0].id == selected && swings[$1].id != selected
        }) {
          let swing = swings[i]
          let x = min(width + 74, max(87, (xy(swing.start).x + xy(swing.end).x) / 2))
          guard !labels.contains(where: { abs($0 - x) < 24 }) else { continue }
          labels.append(x)
          let active = swing.id == selected
          let badge = Path(
            roundedRect: CGRect(x: x - 10, y: 1, width: 20, height: 17), cornerRadius: 5)
          ctx.fill(badge, with: .color(active ? Color(0x0A60C8) : .elevated))
          let text = Text(letters[i]).font(face(11, .bold)).foregroundColor(active ? .white : .ink)
          ctx.draw(text, at: CGPoint(x: x, y: 9))
        }
        var curve = Path()
        var fill = Path()
        var prev: CGPoint?
        for index in series.positions {
          let pt = xy(series.samples[index])
          if series.breaks.contains(index) {
            if let prev {
              fill.addLine(to: CGPoint(x: prev.x, y: height))
              fill.closeSubpath()
            }
            fill.move(to: CGPoint(x: pt.x, y: height))
            fill.addLine(to: pt)
            curve.move(to: pt)
            ctx.fill(
              Path(ellipseIn: CGRect(x: pt.x - 2, y: pt.y - 2, width: 4, height: 4)),
              with: .color(.actionTint))
          } else {
            curve.addLine(to: pt)
            fill.addLine(to: pt)
          }
          prev = pt
        }
        fill.addLine(to: CGPoint(x: xy(last).x, y: height))
        fill.closeSubpath()
        ctx.fill(
          fill,
          with: .linearGradient(
            Gradient(colors: [.actionTint.opacity(0.16), .actionTint.opacity(0)]),
            startPoint: .zero,
            endPoint: CGPoint(x: 0, y: height)))
        ctx.stroke(
          curve, with: .color(.actionTint), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        let pt = xy(focus)
        if cursor != nil {
          var crosshair = Path()
          crosshair.move(to: CGPoint(x: pt.x, y: 0))
          crosshair.addLine(to: CGPoint(x: pt.x, y: height))
          ctx.stroke(crosshair, with: .color(.ink.opacity(0.7)), lineWidth: 1)
        }
        let dot = Path(ellipseIn: CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8))
        ctx.fill(dot, with: .color(.canvas))
        ctx.stroke(dot, with: .color(.actionTint), lineWidth: 2)
      }.contentShape(Rectangle()).onContinuousHover { phase in
        switch phase {
        case .active(let p): cursor = time(p.x)
        case .ended: cursor = nil
        }
      }.onTapGesture { location in
        let t = time(location.x)
        let matches = swings.filter { $0.start.time <= t && $0.end.time >= t }
        if let match = matches.min(by: { $0.end.time - $0.start.time < $1.end.time - $1.start.time }
        ) {
          select?(match.id)
        }
      }
      VStack {
        Spacer()
        if cursor != nil || first.time == last.time {
          Text("\(stamp(focus))  •  \(decimal(focus.percent,3))%  •  \(bytes(focus.used))")
        } else {
          HStack {
            Text(stamp(first))
            Spacer()
            Text(countLabel(series.samples.count))
            Spacer()
            Text(stamp(last))
          }
        }
      }.frame(maxWidth: .infinity).small().allowsHitTesting(false)
    }.frame(minHeight: showTable == nil ? 105 : 238)
  }
}

extension Monitor {
  func period(_ hours: Int) -> [Sample] {
    let start = Date().timeIntervalSince1970 - Double(hours * 3600)
    return history.filter { $0.time >= start && $0.disk == live?.disk && $0.total == live?.total }
  }
}

private let letters = ["A", "B", "C"]

struct Dashboard: View {
  @EnvironmentObject var m: Monitor
  @Binding var hours: Int
  @Binding var page: Page
  @State private var cache = OverviewCache()
  @SessionWorkspace private var workspace
  @State private var showBackups = false

  var body: some View {
    let data = cache.read(m, hours: hours)
    let selected = workspace.selection(in: data.swings, hours: hours)
    DiskHeadline(
      label: "Zajęte · " + data.volumeName,
      value: m.live.map { decimal($0.percent, 2) + "%" } ?? "Brak pomiaru",
      detail: m.live.map {
        bytes($0.used) + " z " + bytes($0.total) + "   ·   Wolne " + bytes($0.free) + "   ·   "
          + stamp($0)
      } ?? ""
    ) {
      if m.live == nil {
        Button {
          m.tick()
        } label: {
          Label("Zmierz teraz", systemImage: "arrow.clockwise")
        }.buttonStyle(Action(prominent: true))
      } else if !m.paths.isEmpty {
        Button {
          m.scan(.watch, roots: m.paths)
        } label: {
          Label("Zmierz foldery", systemImage: "arrow.clockwise")
        }.buttonStyle(Action(prominent: true)).disabled(m.running != nil)
      } else {
        Button("Wybierz foldery") { page = .settings }.buttonStyle(Action(prominent: true))
      }
    }
    VStack(alignment: .leading, spacing: 16) {
      CarePalette.line.frame(height: 1)
      HStack {
        Text("Zmiany zajętości").font(face(16, .semibold)).accessibilityAddTraits(.isHeader)
        Spacer()
        Period(hours: $hours)
      }
      Trend(
        series: data.series, hours: hours, swings: data.swings,
        selected: selected.map { data.swings[$0].id },
        select: { workspace.selectSwing($0, hours: hours) },
        showTable: { page = .monitor }, showDiagnostics: { page = .diagnostics }
      )
      if data.series.samples.isEmpty || !m.recording {
        HStack(spacing: 14) {
          Button("Otwórz monitoring") { page = .monitor }
          if data.series.samples.isEmpty {
            Button("Diagnostyka") { page = .diagnostics }
          }
        }.buttonStyle(.plain).foregroundStyle(CarePalette.blue)
      }
    }
    if let selected {
      SwingAnalysis(swing: data.swings[selected], letter: letters[selected], page: $page)
    }
    VStack(alignment: .leading, spacing: 14) {
      Divider()
      HStack {
        Text("Obserwowane foldery").font(face(16, .semibold))
        Spacer()
        if let latest = m.snapshots.last { Text("Skan · " + stamp(latest.sample)).small() }
      }
      latest(data.scans)
      Divider()
      if let point = m.live {
        DisclosureGroup("Ile miejsca może zwolnić macOS?") {
          SpacePanel(point: point).padding(.top, 8)
        }
      }
      DisclosureGroup(isExpanded: $showBackups) {
        if showBackups { BackupsPanel().padding(.top, 8) }
      } label: {
        Label("Migawki Time Machine", systemImage: "clock.arrow.circlepath")
      }
      DisclosureGroup("Jak odczytać wykres i bilans?") {
        VStack(alignment: .leading, spacing: 6) {
          Text(
            "Dysk mierzymy co minutę. Najedź na wykres, aby odczytać wartość. Wybierz oznaczony przedział, aby zobaczyć bilans."
          )
          Text(
            "Wykres zachowuje skrajne wartości i przerwy w pomiarach. Porównujemy kolejne skany folderów. Pokazujemy też zmiany poza skanami i krótkie skoki większe niż zmiana netto między skanami. Przedziały mogą się nakładać."
          )
          Text(
            "Niewyjaśniona część to różnica między zmianą na dysku i w folderach. Może wynikać z zapisów poza nimi, współdzielonych bloków APFS lub zmian podczas skanowania. Same daty migawek nie określają ich rozmiaru."
          )
        }.small().fixedSize(horizontal: false, vertical: true).padding(.top, 8)
      }
      DisclosureGroup("Narzędzia i ustawienia") {
        HStack {
          Button("Diagnostyka APFS") { page = .diagnostics }
          Button("Projekty") { page = .development }
          Button("Dostępy") { page = .access }
          Button("Archiwum") { page = .archive }
        }.padding(.top, 8)
      }
    }
  }

  @ViewBuilder private func latest(_ scans: [Snapshot]) -> some View {
    if let new = scans.last {
      let old = scans.count > 1 ? scans.first : nil
      let differences = Dictionary(new.changes(from: old), uniquingKeysWith: { a, _ in a })
      let times = old.map { stamp($0.sample) + " → " + stamp(new.sample) } ?? stamp(new.sample)
      DisclosureGroup {
        let reports = new.reports.sorted {
          abs(differences[$0.path] ?? 0) > abs(differences[$1.path] ?? 0)
        }
        ForEach(reports) { r in
          FolderLine(
            entry: Entry(path: r.path, bytes: r.bytes, files: r.files), change: differences[r.path],
            warning: r.skipped > 0, status: r.rootStatus
          ) {
            m.explorer = r
            page = .folders
          }
        }
      } label: {
        HStack {
          Text(old == nil ? "Rozmiary folderów" : "Zmiany w wybranym okresie")
          if old != nil || m.snapshots.last?.sample.time != new.sample.time {
            Text(times).small()
          }
          if new.reports.contains(where: { $0.skipped > 0 || !$0.hasMeasurement }) {
            Label("Niepełny skan", systemImage: "exclamationmark.triangle")
              .font(face(12)).foregroundStyle(Color.amber)
          }
        }
      }
    } else if !m.paths.isEmpty {
      Text("Brak ukończonego skanu w tym okresie.").small()
    }
  }
}

private struct SwingAnalysis: View {
  let swing: DiskSwing
  let letter: String
  @Binding var page: Page
  @EnvironmentObject private var m: Monitor

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if swing.before != nil {
        CarePalette.line.frame(height: 1)
        HStack {
          Text("Bilans zmiany " + letter).font(face(16, .semibold))
          Spacer()
          Text(stamp(swing.start) + " → " + stamp(swing.end)).small()
        }
        HStack(spacing: 12) {
          metric("Dysk", swing.change, .ink)
          metric(
            swing.residual == nil && swing.folderChange != nil
              ? "Widoczna część folderów" : "Obserwowane foldery", swing.folderChange, .actionTint)
          metric("Niewyjaśniona część", swing.residual, .amber)
        }
      }
      if let visible = swing.folderChange, let residual = swing.residual, swing.change != 0,
        (visible >= 0 && residual >= 0) || (visible <= 0 && residual <= 0)
      {
        GeometryReader { g in
          HStack(spacing: 0) {
            Color.actionTint.frame(width: g.size.width * CGFloat(visible) / CGFloat(swing.change))
            Stripe(amber: true)
          }.clipShape(RoundedRectangle(cornerRadius: 5))
        }.frame(height: 14).accessibilityHidden(true)
      }
      if let note = swing.limitation {
        Label(note, systemImage: "exclamationmark.triangle").font(face(12)).foregroundStyle(
          Color.amber
        )
        .fixedSize(horizontal: false, vertical: true)
      }
      if let before = swing.before, let after = swing.after {
        DisclosureGroup("Zmiany w folderach") {
          VStack(alignment: .leading, spacing: 8) {
            tableRow("Folder", "Przed", "Po", "Zmiana", header: true)
            ForEach(after.reports) { r in
              let old = before.reports.first { $0.path == r.path }
              let change = swing.comparable ? old.map { r.bytes - $0.bytes } : nil
              Button {
                m.explorer = m.snapshots.last?.reports.first(where: { $0.path == r.path }) ?? r
                page = .folders
              } label: {
                tableRow(short(r.path), size(old), size(r), delta(change)).contentShape(Rectangle())
              }.buttonStyle(.plain).help("Otwórz ostatni odczyt folderu w eksploratorze")
            }
            if let total = swing.folderChange {
              Divider()
              let prefix = swing.residual == nil ? "≥ " : ""
              tableRow(
                "Razem", prefix + bytes(before.reports.reduce(0) { $0 + $1.bytes }),
                prefix + bytes(after.reports.reduce(0) { $0 + $1.bytes }), delta(total)
              ).fontWeight(.semibold)
            }
            Text("≥ oznacza odczyt częściowy. Kreska oznacza brak pomiaru lub porównania.").small()
          }.padding(.top, 8)
        }
        DisclosureGroup("Docker, npm i Git") {
          diagnostics(before, after).padding(.top, 8)
          Button("Otwórz projekty") { page = .development }
        }
        DisclosureGroup("Zakres skanów i pominięcia") {
          coverage(before, after).padding(.top, 8)
        }
      }
    }
  }

  private func coverage(_ before: Snapshot, _ after: Snapshot) -> some View {
    let reports = before.reports + after.reports
    let errors = Set(reports.flatMap(\.errors)).sorted()
    let exclusions = Set(reports.flatMap { $0.excluded ?? [] }).sorted()
    let skippedBefore = before.reports.reduce(0) { $0 + $1.skipped }
    let skippedAfter = after.reports.reduce(0) { $0 + $1.skipped }
    return VStack(alignment: .leading, spacing: 8) {
      Text("Pominięcia przed zmianą · \(skippedBefore)     Po zmianie · \(skippedAfter)")
        .font(face(13))
      if !exclusions.isEmpty {
        DisclosureGroup("Wykluczone ścieżki z obu skanów") {
          ForEach(exclusions, id: \.self) { Text(short($0)).small().textSelection(.enabled) }
        }
      }
      if !errors.isEmpty {
        DisclosureGroup("Przykłady pominięć z obu skanów") {
          ForEach(errors, id: \.self) { Text($0).small().textSelection(.enabled) }
        }
      }
    }
  }

  private func metric(_ label: String, _ value: Int64?, _ color: Color) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(label).small().lineLimit(2)
      Text(delta(value)).font(face(24, .bold)).foregroundStyle(color).monospacedDigit().lineLimit(1)
        .minimumScaleFactor(0.6)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }

  private func size(_ report: Report?) -> String {
    guard let report, report.hasMeasurement else { return "—" }
    return (report.skipped > 0 ? "≥ " : "") + bytes(report.bytes)
  }

  private func tableRow(
    _ name: String, _ a: String, _ b: String, _ change: String, header: Bool = false
  ) -> some View {
    HStack(spacing: 12) {
      Text(name).lineLimit(1).truncationMode(.middle).help(name).frame(
        maxWidth: .infinity, alignment: .leading)
      Text(a).frame(width: 110, alignment: .trailing)
      Text(b).frame(width: 110, alignment: .trailing)
      Text(change).frame(width: 110, alignment: .trailing).fontWeight(.semibold)
    }.font(face(12, header ? .medium : .regular)).monospacedDigit().foregroundStyle(
      header ? Color.sub : Color.ink)
  }

  private func diagnostics(_ before: Snapshot, _ after: Snapshot) -> some View {
    let old = before.development
    let current = after.development
    let groups = [DevIndex.docker, "npm • cache", "Node • node_modules", DevIndex.trees]
    return VStack(alignment: .leading, spacing: 11) {
      tableRow("Narzędzie", "Przed", "Po", "Zmiana", header: true)
      ForEach(groups, id: \.self) { name in
        let a = old.first { $0.name == name }
        let b = current.first { $0.name == name }
        let change =
          swing.comparable ? a.flatMap { first in b.map { $0.bytes - first.bytes } } : nil
        tableRow(
          name, a.map { bytes($0.bytes) } ?? "—", b.map { bytes($0.bytes) } ?? "—", delta(change))
      }
      Text(
        "Tych wartości nie dodajemy do bilansu. Katalog roboczy Git może zawierać node_modules. Statystyki Dockera dotyczą wnętrza maszyny wirtualnej. Czas zmiany nie wskazuje, który proces zapisał dane."
      ).small().fixedSize(horizontal: false, vertical: true)
    }
  }
}
func equation(_ name: String, _ value: String, _ color: Color = .ink) -> some View {
  HStack {
    Text(name).foregroundStyle(Color.sub)
    Spacer()
    Text(value).font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(
      color)
  }.font(face(12))
}
