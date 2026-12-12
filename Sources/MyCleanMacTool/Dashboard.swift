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

struct Gauge: View {
  let point: Sample
  var body: some View {
    Panel("Dysk domowy · " + bytes(point.total), "internaldrive") {
      HStack(spacing: 18) {
        ZStack {
          Circle().stroke(Color.elevated, lineWidth: 11)
          Circle().trim(from: 0, to: point.percent / 100)
            .stroke(Color.gold, style: StrokeStyle(lineWidth: 11, lineCap: .round))
            .rotationEffect(.degrees(-90))
          VStack(spacing: 3) {
            Text(decimal(point.percent) + "%").font(face(27, .bold)).tracking(-1)
              .minimumScaleFactor(0.7)
            Text("Zajęte").captionStyle()
          }.frame(width: 98)
        }.frame(width: 110, height: 110).padding(6)
        VStack(alignment: .leading, spacing: 9) {
          metric("Zajęte", point.used, .gold)
          metric("Wolne", point.free, .sky)
          GeometryReader { g in
            Capsule().fill(Color.elevated)
            Capsule().fill(Color.gold).frame(width: g.size.width * point.percent / 100)
          }.frame(height: 6)
          if let avail = point.important {
            Text("Dla ważnych zapisów").small()
            Text(bytes(avail)).font(face(13, .semibold)).foregroundStyle(Color.sky)
            Text("\(decimal(100*(1-Double(avail)/Double(point.total)),2))% zajęte wg tej miary")
              .small()
              .help(
                "macOS może udostępnić dodatkowe miejsce na ważne zapisy. Obie miary porównasz w diagnostyce."
              )
          }
        }
      }.frame(maxHeight: .infinity)
    }
  }
  func metric(_ label: String, _ value: Int64, _ color: Color) -> some View {
    HStack(spacing: 5) {
      RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 7, height: 7)
      Text(label).foregroundStyle(Color.sub)
      Spacer(minLength: 2)
      Text(bytes(value)).fontWeight(.semibold)
    }.font(face(12)).lineLimit(1).minimumScaleFactor(0.8)
  }
}

struct Trend: View {
  var points: [Sample]
  @State private var cursor: Double?
  var body: some View {
    Panel("Wahania zajętości w czasie", "chart.xyaxis.line") {
      if let first = points.first, let last = points.last {
        let average = points.reduce(0.0) { $0 + $1.percent } / Double(points.count)
        let low = points.map(\.used).min() ?? 0
        let high = points.map(\.used).max() ?? 0
        HStack(spacing: 12) {
          pill("Średnia", decimal(average, 2) + "%")
          pill("Przyrost netto", points.count > 1 ? delta(last.used - first.used) : "—", .gold)
          pill("Maks. − min.", points.count > 1 ? bytes(high - low) : "—")
        }
        let span = max(1, last.time - first.time)
        let range = max(1_000_000, Double(high - low) * 1.25)
        let center = Double(low) + Double(high - low) / 2
        GeometryReader { geo in
          let width = max(1, geo.size.width - 10)
          let height = geo.size.height - 20
          let xy: (Sample) -> CGPoint = { p in
            CGPoint(
              x: points.count == 1 ? width / 2 : 5 + width * (p.time - first.time) / span,
              y: height * (0.5 - (Double(p.used) - center) / range))
          }
          Canvas { ctx, _ in
            for i in 0...3 {
              var h = Path()
              h.move(to: CGPoint(x: 0, y: height * Double(i) / 3))
              h.addLine(to: CGPoint(x: width + 10, y: height * Double(i) / 3))
              ctx.stroke(
                h, with: .color(.white.opacity(0.07)),
                style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            var curve = Path()
            var fill = Path()
            var prev: Sample?
            for p in points {
              let pt = xy(p)
              if let prev, p.time - prev.time <= 105 && p.disk == prev.disk && p.total == prev.total
              {
                curve.addLine(to: pt)
                fill.addLine(to: pt)
              } else {
                if let prev {
                  fill.addLine(to: CGPoint(x: xy(prev).x, y: height))
                  fill.closeSubpath()
                }
                fill.move(to: CGPoint(x: pt.x, y: height))
                fill.addLine(to: pt)
                curve.move(to: pt)
                ctx.fill(
                  Path(ellipseIn: CGRect(x: pt.x - 2, y: pt.y - 2, width: 4, height: 4)),
                  with: .color(.gold))
              }
              prev = p
            }
            fill.addLine(to: CGPoint(x: xy(last).x, y: height))
            fill.closeSubpath()
            ctx.fill(
              fill,
              with: .linearGradient(
                Gradient(colors: [.gold.opacity(0.22), .gold.opacity(0)]), startPoint: .zero,
                endPoint: CGPoint(x: 0, y: height)))
            ctx.stroke(
              curve, with: .color(.gold), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))
            let focus =
              cursor.map { t in points.min { abs($0.time - t) < abs($1.time - t) } ?? last } ?? last
            let pt = xy(focus)
            let dot = Path(ellipseIn: CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8))
            ctx.fill(dot, with: .color(.canvas))
            ctx.stroke(dot, with: .color(.gold), lineWidth: 2)
          }.contentShape(Rectangle()).onContinuousHover { phase in
            switch phase {
            case .active(let p): cursor = first.time + span * (p.x - 5) / width
            case .ended: cursor = nil
            }
          }
          VStack {
            Spacer()
            if let cursor,
              let point = points.min(by: { abs($0.time - cursor) < abs($1.time - cursor) })
            {
              Text("\(stamp(point))   •   \(decimal(point.percent,3))%   •   \(bytes(point.used))")
                .foregroundStyle(Color.gold)
            } else if points.count == 1 {
              Text("Pierwszy pomiar • \(stamp(first))")
            } else {
              HStack {
                Text(stamp(first))
                Spacer()
                Text(stamp(last))
              }
            }
          }.frame(maxWidth: .infinity).small().allowsHitTesting(false)
        }.frame(minHeight: 106)
      } else {
        Text("Brak pomiarów w tym okresie. Włącz monitoring, aby rozpocząć historię.")
          .foregroundStyle(Color.sub)
      }
    }
  }
  func pill(_ name: String, _ text: String, _ color: Color = .ink) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(name).captionStyle()
      Text(text).font(face(15, .bold)).foregroundStyle(color)
    }.padding(.horizontal, 12).padding(.vertical, 6).box(.white.opacity(0.03), radius: 6)
  }
}

extension Monitor {
  func period(_ hours: Int) -> [Sample] {
    let start = Date().timeIntervalSince1970 - Double(hours * 3600)
    return history.filter { $0.time >= start && $0.disk == live?.disk && $0.total == live?.total }
  }
  func pair(hours: Int) -> (Snapshot?, Snapshot?) {
    let inRange = snapshots.filter {
      $0.sample.time >= Date().timeIntervalSince1970 - Double(hours * 3600)
        && $0.reports.map(\.path) == paths
    }
    return (inRange.count > 1 ? inRange.first : nil, inRange.last)
  }
}

struct Dashboard: View {
  @EnvironmentObject var m: Monitor
  @Binding var hours: Int
  @Binding var page: Page
  var body: some View {
    let points = m.period(hours)
    let (old, new) = m.pair(hours: hours)
    HStack(alignment: .bottom) {
      Heading(
        "Stan wolnego miejsca i przyczyny zajętości",
        points.isEmpty
          ? "Brak historii w wybranym okresie"
          : "Dysk domowy  •  \(countLabel(points.count))  •  najedź na wykres, aby odczytać wartości"
      )
      Period(hours: $hours)
    }
    HStack(spacing: 18) {
      if let s = m.live { Gauge(point: s).frame(minWidth: 333, idealWidth: 367, maxWidth: 395) }
      Trend(points: points).frame(minWidth: 382)
    }.frame(height: 245)
    HStack(alignment: .top, spacing: 18) {
      Panel("Obserwowane foldery", "folder") {
        if let new {
          let diffs = Dictionary(uniqueKeysWithValues: new.changes(from: old))
          Text(
            old.map { "\(stamp($0.sample))  →  \(stamp(new.sample))" }
              ?? "Pierwszy odczyt • \(stamp(new.sample))"
          ).small()
          VStack(spacing: 0) {
            ForEach(
              new.reports.sorted { abs(diffs[$0.path] ?? 0) > abs(diffs[$1.path] ?? 0) }.prefix(7)
            ) { r in
              FolderLine(
                entry: Entry(path: r.path, bytes: r.bytes, files: r.files), change: diffs[r.path],
                warning: r.skipped > 0
              ) {
                m.explorer = r
                page = .folders
              }
            }
          }
        } else {
          Text(
            m.paths.isEmpty
              ? "Dodaj foldery, aby powiązać zmiany na dysku z konkretnymi danymi."
              : "Pierwszy odczyt utworzy punkt odniesienia do kolejnych porównań."
          ).foregroundStyle(Color.sub)
        }
        Spacer(minLength: 0)
        HStack {
          Button("Projekty i narzędzia") { page = .development }
          if !m.paths.isEmpty {
            Button("Zmierz ponownie") { m.scan(.watch, roots: m.paths) }.disabled(m.running != nil)
          }
        }
      }
      Panel("Niewyjaśniona część zmian", "questionmark.circle") {
        let remainder = old.flatMap { before in new?.residual(from: before) }
        let growth = old.flatMap { before in new.map { $0.sample.used - before.sample.used } }
        let partial =
          new?.reports.contains { $0.skipped > 0 } == true
          || old?.reports.contains { $0.skipped > 0 } == true
        let visible = old.flatMap { a in
          new.map { b in
            b.reports.reduce(Int64(0)) { $0 + $1.bytes }
              - a.reports.reduce(Int64(0)) { $0 + $1.bytes }
          }
        }
        Text(
          partial
            ? "Niepełny zakres • widoczne pliki"
            : remainder == nil
              ? "Czekamy na porównywalne odczyty" : "Bilans między skanami folderów"
        )
        .font(face(11, .semibold)).foregroundStyle(Color.amber).padding(.horizontal, 8).padding(
          .vertical, 4
        ).box(.amber.opacity(0.1), radius: 4)
        VStack(spacing: 9) {
          equation("Zmiana zajętości", delta(growth))
          equation(
            partial ? "Widoczna część" : "W folderach",
            delta(partial ? visible : remainder.flatMap { r in growth.map { $0 - r } }), .gold)
          Divider()
          equation("Niewyjaśnione", delta(remainder), .amber)
        }.padding(12).box(.black.opacity(0.24), radius: 6)
        Text(
          partial
            ? "Część ścieżek była niedostępna. Zmiana widocznej części może wynikać z różnego zakresu skanów. Sprawdź diagnostykę."
            : remainder == nil
              ? "Potrzebne są dwa pełne skany tych samych folderów. Pominięte dane sprawdzisz w diagnostyce."
              : "Różnica może wynikać z zapisów poza obserwowanymi folderami lub współdzielonych bloków APFS."
        ).small().lineSpacing(3)
          .padding(10).box(.white.opacity(0.02), radius: 6).overlay(alignment: .leading) {
            Color.amber.frame(width: 2)
          }
        Spacer(minLength: 0)
        HStack {
          Button("Diagnostyka APFS") { page = .diagnostics }
          Button("Dostępy") { page = .access }
        }
      }.frame(minWidth: 327, idealWidth: 390, maxWidth: 420)
    }.fixedSize(horizontal: false, vertical: true)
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
