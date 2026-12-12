import SwiftUI

struct Period: View {
  @Binding var hours: Int
  var body: some View {
    HStack(spacing: 0) {
      ForEach([1, 24, 72, 168, 336, 720], id: \.self) { h in
        Button {
          hours = h
        } label: {
          Text(h <= 24 ? "\(h) h" : "\(h / 24) dni")
            .font(face(11, hours == h ? .semibold : .medium))
            .padding(.horizontal, 9).padding(.vertical, 5)
            .foregroundStyle(hours == h ? Color.ink : Color.sub)
            .background(
              hours == h ? Color.elevated : Color.clear, in: RoundedRectangle(cornerRadius: 4)
            )
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
      }
    }.padding(3).box(.panel, radius: 6).fixedSize()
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
    if key == nil || key?.disk != next.disk {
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
  let range: DiskRange?
  let hours: Int
  @Environment(\.colorScheme) var theme
  private var usedColor: Color { Color(theme == .dark ? 0x809BBD : 0x33465E) }
  private var freeColor: Color { Color(theme == .dark ? 0x414148 : 0xE3E3E8) }

  var body: some View {
    let estimate = CapacityEstimate(sample: point)
    Panel("Miejsce na dysku teraz", "internaldrive") {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .top, spacing: 12) {
          occupied
          available
          important(estimate)
          spread
        }.frame(minWidth: 790)
        VStack(spacing: 12) {
          HStack {
            occupied
            available
          }
          HStack {
            important(estimate)
            spread
          }
        }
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
          estimate.additional > 0 ? "Zajęte poza szacunkiem" : "Zajęte", estimate.remainingUsed,
          usedColor)
        if estimate.additional > 0 { key("macOS może zwolnić", estimate.additional, Stripe()) }
        key("Wolne teraz", point.free, freeColor)
      }
    }
  }

  private var occupied: some View {
    metric(
      "Zajęte", decimal(point.percent, 2) + "%", bytes(point.used) + " z " + bytes(point.total))
  }
  private var available: some View {
    metric("Wolne teraz", bytes(point.free), "Bez zwalniania miejsca przez macOS.")
  }
  private func important(_ estimate: CapacityEstimate) -> some View {
    let value = estimate.difference == nil ? "—" : point.important.map { bytes($0) } ?? "—"
    return metric(
      "Dostępne dla ważnych zapisów", value,
      estimate.difference.map {
        "Szacunek macOS, " + delta($0) + " względem wolnego miejsca."
      } ?? "Brak szacunku macOS."
    )
    .help("System nie gwarantuje odzyskania tej przestrzeni.")
  }
  private var spread: some View {
    let limits = range.map { decimal($0.low.percent, 2) + "–" + decimal($0.high.percent, 2) + "%" }
    return metric(
      "Rozpiętość w \(periodLabel(hours))", limits ?? "—",
      range.map {
        pp($0.spread) + " · " + bytes($0.high.used - $0.low.used)
      } ?? "Potrzebne dwa odczyty.")
  }
  private func metric(_ name: String, _ value: String, _ detail: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(name).font(face(12, .semibold)).foregroundStyle(Color.sub).lineLimit(1)
        .minimumScaleFactor(0.82)
      Text(value).font(face(28, .bold)).monospacedDigit().foregroundStyle(Color.ink).lineLimit(1)
        .minimumScaleFactor(0.60)
      Text(detail).font(face(13)).foregroundStyle(Color.sub).fixedSize(
        horizontal: false, vertical: true)
    }.frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
      .padding(.horizontal, 14).padding(.vertical, 12).background(
        Color.elevated, in: RoundedRectangle(cornerRadius: 10))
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
  @State private var cursor: Double?
  @State private var tableOpen = false
  init(points: [Sample]) {
    self.series = PlotSeries(points)
    self.heading = "Wahania zajętości w czasie"
  }
  init(
    series: PlotSeries, hours: Int, swings: [DiskSwing], selected: DiskSwing.ID?,
    select: @escaping (DiskSwing.ID) -> Void, showTable: @escaping () -> Void
  ) {
    self.series = series
    self.heading = "Zajętość dysku · ostatnie " + periodLabel(hours)
    self.swings = swings
    self.selected = selected
    self.select = select
    self.showTable = showTable
  }
  var body: some View {
    Panel(heading, "chart.xyaxis.line") {
      if let first = series.samples.first, let last = series.samples.last {
        HStack(spacing: 14) {
          stat("Średnia", decimal(series.average, 2) + "%")
          stat("Przyrost netto", series.range == nil ? "—" : delta(last.used - first.used))
          stat("Maks. − min.", series.range.map { bytes($0.high.used - $0.low.used) } ?? "—")
          Spacer(minLength: 0)
          if showTable != nil {
            Button(tableOpen ? "Ukryj tabelę danych" : "Pokaż tabelę danych") { tableOpen.toggle() }
              .buttonStyle(Action())
          }
        }
        if showTable != nil {
          Text(
            "Pomiar co minutę. Wykres zachowuje skrajne wartości i przerwy w danych. Najedź, aby odczytać pomiar."
          ).small()
          if !swings.isEmpty {
            Text("Wahania do zbadania").font(face(13, .semibold))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 10)], spacing: 10) {
              ForEach(swings.indices, id: \.self) { i in
                changeButton(swings[i], index: i, active: swings[i].id == selected)
              }
            }
          }
        }
        chart(first, last)
        if tableOpen, let showTable {
          rawTable
          Button("Monitoring ciągły", action: showTable)
        }
      } else {
        Text("Brak pomiarów w tym okresie. Włącz monitoring, aby rozpocząć historię.")
          .foregroundStyle(Color.sub)
      }
    }
  }

  private func changeButton(_ swing: DiskSwing, index: Int, active: Bool) -> some View {
    Button {
      select?(swing.id)
    } label: {
      HStack(spacing: 12) {
        Text(letters[index]).font(face(14, .bold)).foregroundStyle(active ? Color.white : Color.ink)
          .frame(width: 28, height: 28).background(
            active ? Color(0x0A60C8) : .elevated, in: RoundedRectangle(cornerRadius: 7))
        VStack(alignment: .leading, spacing: 3) {
          Text(stamp(swing.start) + " → " + stamp(swing.end)).font(face(13, .bold)).lineLimit(2)
          Text(pp(swing.percentagePoints, signed: true) + " · " + delta(swing.change)).small()
        }
      }.padding(.horizontal, 12).padding(.vertical, 8).frame(
        maxWidth: .infinity, minHeight: 52, alignment: .leading
      )
      .box(active ? Color.notice : .panel, radius: 10)
      .overlay(
        RoundedRectangle(cornerRadius: 10).stroke(
          active ? Color.actionTint : Color.clear, lineWidth: 1.5)
      ).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
      .help(swing.before == nil ? "Tylko pomiary dysku" : "Między skanami katalogów")
  }

  private var rawTable: some View {
    VStack(alignment: .leading, spacing: 8) {
      row("Czas", "Zajętość", "Zajęte", "Od poprzedniego pomiaru").fontWeight(.semibold)
      Divider()
      ScrollView {
        LazyVStack(spacing: 9) {
          ForEach(series.samples.indices.reversed(), id: \.self) { i in
            let sample = series.samples[i]
            let previous = i > 0 && !series.breaks.contains(i) ? series.samples[i - 1] : nil
            row(
              stamp(sample), decimal(sample.percent, 3) + "%", bytes(sample.used),
              delta(previous.map { sample.used - $0.used }))
          }
        }
      }.frame(height: min(250, CGFloat(series.samples.count) * 28))
    }.font(face(12)).monospacedDigit().padding(12).box(.elevated, radius: 10)
  }
  private func row(_ time: String, _ used: String, _ size: String, _ change: String) -> some View {
    HStack {
      Text(time).frame(maxWidth: .infinity, alignment: .leading)
      Text(used).frame(width: 80, alignment: .trailing)
      Text(size).frame(width: 92, alignment: .trailing)
      Text(change).frame(width: 170, alignment: .trailing)
    }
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
      let height = max(1, geo.size.height - 28)
      let xy: (Sample) -> CGPoint = { p in
        CGPoint(
          x: first.time == last.time
            ? geo.size.width / 2 : 78 + width * (p.time - first.time) / span,
          y: height * (0.5 - (Double(p.used) - center) / range))
      }
      let time: (CGFloat) -> Double = { x in first.time + span * (x - 78) / width }
      Canvas { ctx, _ in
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
    }.frame(minHeight: showTable == nil ? 105 : 285)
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
  @State private var selectedID: DiskSwing.ID?
  @State private var showBackups = false

  var body: some View {
    let data = cache.read(m, hours: hours)
    let selected = selection(in: data.swings)
    overviewHeading(data.volumeName)
    if let point = m.live { SpacePanel(point: point, range: data.series.range, hours: hours) }
    historyPanel(data, selected: selected)
    if let selected {
      SwingAnalysis(swing: data.swings[selected], letter: letters[selected], page: $page)
    }
    latest(data.scans)
  }

  private func selection(in swings: [DiskSwing]) -> Int? {
    guard let selectedID else { return swings.indices.first }
    return swings.firstIndex { $0.id == selectedID } ?? swings.indices.first
  }

  private func overviewHeading(_ volumeName: String) -> some View {
    let diskTime = m.live.map(stamp) ?? "—"
    let folderTime = m.snapshots.last.map { stamp($0.sample) } ?? "—"
    return HStack(alignment: .top) {
      Heading(
        "Przegląd · " + volumeName,
        "Wybierz wahanie, aby sprawdzić, które katalogi się zmieniły, czego skan nie objął i jaka część bilansu pozostaje niewyjaśniona."
      )
      VStack(alignment: .trailing, spacing: 6) {
        Text("Pomiar • \(diskTime)\nSkan • \(folderTime)").small().multilineTextAlignment(.trailing)
        Period(hours: $hours)
      }
    }
  }

  private func historyPanel(_ data: OverviewCache, selected: Int?) -> some View {
    let activeID: DiskSwing.ID? = selected.map { data.swings[$0].id }
    return VStack(alignment: .leading, spacing: 12) {
      Trend(
        series: data.series, hours: hours, swings: data.swings,
        selected: activeID, select: { selectedID = $0 },
        showTable: { page = .monitor }
      )
      if selected != nil {
        Text(
          "Porównujemy kolejne skany katalogów. Pokazujemy też krótkie skoki większe niż zmiana netto między skanami oraz zmiany poza skanami. Takie odczyty dotyczą tylko dysku. Przedziały mogą się nakładać. Pomijamy luki w pomiarach."
        ).small()
      } else {
        Text(
          data.series.samples.count < 2
            ? "Kolejny pomiar pozwoli wykryć zmianę zajętości."
            : "Brak zmian między ciągłymi pomiarami w tym okresie."
        ).small()
      }
      DisclosureGroup(isExpanded: $showBackups) {
        if showBackups { BackupsPanel().padding(.top, 8) }
      } label: {
        Label("Time Machine • osobne zdarzenia migawek", systemImage: "clock.arrow.circlepath")
          .font(face(12, .medium))
      }
    }
  }

  private func latest(_ scans: [Snapshot]) -> some View {
    Panel("Obserwowane foldery", "folder") {
      if let new = scans.last {
        let old = scans.count > 1 ? scans.first : nil
        let differences = Dictionary(new.changes(from: old), uniquingKeysWith: { a, _ in a })
        Text(
          old.map { "\(stamp($0.sample))  →  \(stamp(new.sample))" }
            ?? "Ostatni odczyt • \(stamp(new.sample))"
        ).small()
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
      } else {
        Text(
          m.paths.isEmpty
            ? "Dodaj foldery w ustawieniach skanu."
            : "Brak ukończonego skanu w tym okresie. Każdy skan tworzy punkt odniesienia do kolejnych porównań."
        ).small()
      }
      HStack {
        if !m.paths.isEmpty {
          Button("Zmierz ponownie") { m.scan(.watch, roots: m.paths) }.disabled(m.running != nil)
        } else {
          Button("Wybierz foldery") { page = .settings }
        }
        Button("Projekty i narzędzia") { page = .development }
        Button("Diagnostyka APFS") { page = .diagnostics }
        Button("Dostępy") { page = .access }
        Spacer(minLength: 0)
        Button("Archiwum") { page = .archive }
      }
    }
  }
}

private struct SwingAnalysis: View {
  let swing: DiskSwing
  let letter: String
  @Binding var page: Page

  var body: some View {
    Panel("Analiza wahania " + letter, "arrow.left.arrow.right") {
      Text(
        stamp(swing.start) + " → " + stamp(swing.end) + "     •     "
          + pp(swing.percentagePoints, signed: true)
      ).font(face(22, .bold)).lineLimit(2)
      Text("1. Bilans").font(face(14, .bold))
      HStack(spacing: 12) {
        metric("Zmiana zajętości dysku", swing.change, .ink)
        metric(
          swing.residual == nil && swing.folderChange != nil
            ? "Widoczna część katalogów" : "Zmiana katalogów", swing.folderChange, .actionTint)
        metric("Niewyjaśniona część", swing.residual, .amber)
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
        let rows = after.reports
        Divider()
        Text("2. Zmiany rozmiarów katalogów").font(face(14, .bold))
        tableRow("Katalog", "Przed", "Po", "Zmiana", header: true)
        ForEach(rows) { r in
          let old = before.reports.first { $0.path == r.path }
          let change = swing.comparable ? old.map { r.bytes - $0.bytes } : nil
          tableRow(short(r.path), size(old), size(r), delta(change))
        }
        if let total = swing.folderChange {
          Divider()
          let prefix = swing.residual == nil ? "≥ " : ""
          tableRow(
            "Suma bez nakładania", prefix + bytes(before.reports.reduce(0) { $0 + $1.bytes }),
            prefix + bytes(after.reports.reduce(0) { $0 + $1.bytes }), delta(total)
          ).fontWeight(.semibold)
        }
        Text("≥ oznacza odczyt częściowy. Kreska oznacza brak pomiaru lub porównania.").small()
        Divider()
        diagnostics(before, after)
        Divider()
        coverage(before, after)
      }
      VStack(alignment: .leading, spacing: 6) {
        Text(
          (swing.before == nil ? "2. " : "5. ") + "Niewyjaśniona część · " + delta(swing.residual)
        ).font(face(14, .bold)).foregroundStyle(Color.amber)
        Text(
          "Różnica między zmianą zajętości dysku a zmianą rozmiarów katalogów może wynikać z zapisów poza nimi, współdzielonych bloków APFS lub zmian podczas skanowania. Daty migawek nie mówią, ile miejsca zajmują."
        ).font(face(13)).fixedSize(horizontal: false, vertical: true)
      }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(
        Color.amber.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
      Text("Co dalej").font(face(14, .bold))
      HStack {
        Button("Diagnostyka APFS") { page = .diagnostics }
        Button("Projekty i narzędzia") { page = .development }
        Button("Dostępy") { page = .access }
        Button("Archiwum zewnętrzne") { page = .archive }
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
      Text("4. Zakres skanowania").font(face(14, .bold))
      Text("Pominięte pozycje przed zmianą · \(skippedBefore)     Po zmianie · \(skippedAfter)")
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
    }.frame(maxWidth: .infinity, alignment: .leading).padding(12).box(.panel, radius: 10)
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
      Text("3. Szczegóły narzędzi, bez sumowania").font(face(14, .bold))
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
        "To szczegóły widocznych danych, poza sumą bilansu. Worktree może zawierać node_modules. Statystyki silnika Dockera opisują wnętrze obrazu maszyny. Zbieżność czasowa nie wskazuje procesu odpowiedzialnego za zapis."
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
