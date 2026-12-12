import Foundation

struct PlotSeries {
  let samples: [Sample]
  let positions: [Int]
  let breaks: Set<Int>
  let average: Double
  let range: DiskRange?

  init(_ samples: [Sample], columns: Int = 1200) {
    self.samples = samples
    self.range = DiskRange(samples)
    self.average = samples.reduce(0.0) { $0 + $1.percent } / Double(max(1, samples.count))
    var breaks = Set<Int>()
    var positions = [Int]()
    var bucket = -1
    var low = 0
    var high = 0
    let first = samples.first?.time ?? 0
    let span = max(1, (samples.last?.time ?? 0) - first)
    func emit(_ index: Int) {
      if positions.last != index { positions.append(index) }
    }
    for (i, p) in samples.enumerated() {
      let column = Int(Double(columns) * (p.time - first) / span)
      let gap =
        i == 0 || p.time - samples[i - 1].time > DiskSwing.maximumGap
        || p.disk != samples[i - 1].disk || p.total != samples[i - 1].total
      if gap || column != bucket {
        if i > 0 {
          emit(min(low, high))
          emit(max(low, high))
          if gap { emit(i - 1) }
        }
        if gap {
          breaks.insert(i)
          emit(i)
        }
        low = i
        high = i
        bucket = column
      } else {
        if p.used < samples[low].used { low = i }
        if p.used > samples[high].used { high = i }
      }
    }
    if !samples.isEmpty {
      emit(min(low, high))
      emit(max(low, high))
      emit(samples.count - 1)
    }
    self.positions = positions
    self.breaks = breaks
  }

  func nearest(_ time: Double) -> Sample? {
    var lo = 0
    var hi = samples.count
    while lo < hi {
      let mid = (lo + hi) / 2
      if samples[mid].time < time { lo = mid + 1 } else { hi = mid }
    }
    guard lo < samples.count else { return samples.last }
    if lo > 0 && time - samples[lo - 1].time < samples[lo].time - time { return samples[lo - 1] }
    return samples[lo]
  }
}

struct CapacityEstimate {
  let sample: Sample
  var difference: Int64? {
    guard let important = sample.important, important >= 0, important <= sample.total else {
      return nil
    }
    return important - sample.free
  }
  // The estimate overlaps used space. Split the used segment instead of adding it twice.
  var additional: Int64 { max(0, difference ?? 0) }
  var remainingUsed: Int64 { sample.used - additional }
}

struct DiskRange {
  let low: Sample
  let high: Sample
  var spread: Double { high.percent - low.percent }

  init?(_ points: [Sample]) {
    guard points.count > 1, let first = points.first, first.total > 0 else { return nil }
    var low = first
    var high = first
    for point in points {
      guard point.disk == first.disk, point.total == first.total else { return nil }
      if point.free < high.free { high = point }
      if point.free > low.free { low = point }
    }
    self.low = low
    self.high = high
  }
}

struct DiskSwing: Identifiable {
  let start: Sample
  let end: Sample
  let before: Snapshot?
  let after: Snapshot?
  struct ID: Hashable {
    let start: Double
    let end: Double
  }
  var id: ID { ID(start: start.time, end: end.time) }
  var change: Int64 { end.used - start.used }
  var percentagePoints: Double { 100 * Double(change) / Double(start.total) }
  static let maximumGap: Double = 105

  /// Consecutive completed folder scans define a window. An isolated disk sample
  /// never borrows directory sizes from a different instant.
  static func largest(in points: [Sample], scans: [Snapshot]) -> [DiskSwing] {
    guard points.count > 1 else { return [] }
    let indexed = Dictionary(
      scans.map { ($0.sample.time, $0) }, uniquingKeysWith: { _, last in last })
    var top = [DiskSwing]()
    var unmatched = [DiskSwing]()
    var previous: Snapshot?
    func keep(_ swing: DiskSwing, in list: inout [DiskSwing]) {
      guard swing.change != 0 else { return }
      let index = list.firstIndex { abs($0.change) <= abs(swing.change) } ?? list.count
      if index < 3 {
        list.insert(swing, at: index)
        if list.count > 3 { list.removeLast() }
      }
    }
    func flush() {
      for swing in unmatched.reversed() { keep(swing, in: &top) }
      unmatched.removeAll(keepingCapacity: true)
    }
    for index in points.indices {
      let point = points[index]
      if index > 0 {
        let last = points[index - 1]
        if last.disk == point.disk, last.total == point.total, point.total > 0,
          point.time > last.time, point.time - last.time <= maximumGap
        {
          keep(DiskSwing(start: last, end: point, before: nil, after: nil), in: &unmatched)
        } else {
          flush()
          previous = nil
        }
      }
      guard let scan = indexed[point.time], scan.sample.disk == point.disk,
        scan.sample.total == point.total, scan.sample.used == point.used, point.total > 0
      else { continue }
      if let previous, previous.sample.used != point.used {
        let window = DiskSwing(start: previous.sample, end: point, before: previous, after: scan)
        keep(window, in: &top)
        // A reversal between scans can obscure a larger spike. Retain the short
        // intervals independently without borrowing the enclosing folder scans.
        if let peak = unmatched.first, abs(peak.change) > abs(window.change) {
          flush()
        } else {
          unmatched.removeAll(keepingCapacity: true)
        }
      } else {
        flush()
      }
      previous = scan
    }
    flush()
    return top
  }

  /// Only compare disjoint roots from the same volume and the same scope.
  var comparable: Bool {
    guard let before, let after, after.visibleChange(from: before) != nil else { return false }
    for (index, current) in after.reports.enumerated() {
      let old = before.reports[index]
      guard current.volume == end.disk, old.excluded == current.excluded,
        old.skipped == (old.excluded?.count ?? 0),
        current.skipped == (current.excluded?.count ?? 0),
        !after.reports.prefix(index).contains(where: { Scanner.overlaps($0.path, current.path) })
      else { return false }
    }
    return true
  }
  var folderChange: Int64? {
    guard comparable, let before, let after else { return nil }
    return after.visibleChange(from: before)
  }
  var residual: Int64? {
    guard comparable, let before, let after else { return nil }
    return after.residual(from: before)
  }
  var limitation: String? {
    guard let before, let after else {
      return
        "Brak skanów katalogów dokładnie na obu końcach tego przedziału. Znamy tylko zmianę na dysku."
    }
    let reports = before.reports + after.reports
    if reports.contains(where: { !$0.comparable }) {
      return
        "Brak odczytu co najmniej jednego katalogu lub utrata dostępu. Sprawdź Dostępy i ponów skan."
    }
    if !comparable {
      return
        "Nie można uzgodnić zakresów. Sprawdź pominięte ścieżki, wolumen i nakładające się katalogi w diagnostyce."
    }
    if reports.contains(where: { $0.skipped > 0 }) {
      return
        "Niepełny skan. Porównujemy widoczne pliki przy tych samych wykluczeniach. Brakuje danych do obliczenia reszty bilansu."
    }
    return nil
  }
}
