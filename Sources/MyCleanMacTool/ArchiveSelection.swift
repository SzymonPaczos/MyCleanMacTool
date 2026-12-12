import Foundation

/// Indices always refer to the unfiltered scan, even while the UI filters its rows.
struct ArchiveSelection {
  let plan: Archive
  let proposed: Int
  private let pairs: [Int: [Int]]
  private var selected = Set<Int>()
  private(set) var bytes: Int64 = 0
  var count: Int { selected.count }

  init(plan: Archive) {
    self.plan = plan
    self.proposed = plan.proposed
    var photos = [String: [Int]]()
    var sidecars = [String: [Int]]()
    for (index, row) in plan.rows.enumerated() {
      guard let key = row.photoKey else { continue }
      if key.sidecar {
        sidecars[key.stem, default: []].append(index)
      } else {
        photos[key.stem, default: []].append(index)
      }
    }
    var pairs = [Int: [Int]]()
    for (stem, companions) in sidecars {
      guard let originals = photos[stem] else { continue }
      let group = originals + companions
      for index in group { pairs[index] = group }
    }
    self.pairs = pairs
    setAll(true)
  }

  func isSelected(_ index: Int) -> Bool { selected.contains(index) }

  mutating func set(_ index: Int, selected value: Bool) {
    guard plan.rows.indices.contains(index), plan.rows[index].target != nil else { return }
    for i in pairs[index] ?? [index] {
      let allocation = plan.rows[i].allocated ?? 0
      if value {
        if selected.insert(i).inserted { bytes += allocation }
      } else if selected.remove(i) != nil {
        bytes -= allocation
      }
    }
  }

  mutating func setAll(_ value: Bool) {
    selected.removeAll(keepingCapacity: true)
    bytes = 0
    guard value else { return }
    for (index, row) in plan.rows.enumerated() where row.target != nil {
      selected.insert(index)
      bytes += row.allocated ?? 0
    }
  }

  var export: Archive {
    let rows = plan.rows.enumerated().map { index, row in
      guard row.target != nil, !isSelected(index) else { return row }
      return row.excluding("Pominięto przy wyborze")
    }
    return Archive(
      root: plan.root, volume: plan.volume, rows: rows,
      skipped: plan.skipped, errors: plan.errors, totalBytes: plan.totalBytes,
      freeBytes: plan.freeBytes, measuredAt: plan.measuredAt, volumeName: plan.volumeName)
  }

  func save(to url: URL, homeVolume: String) throws {
    guard !Scanner.overlaps(plan.root, url.resolvingSymlinksInPath().path),
      try Scanner.volume(url.deletingLastPathComponent().path) == homeVolume
    else {
      throw Problem("Zapisz raport poza źródłem, na dysku domowym.")
    }
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try encoder.encode(export).write(to: url, options: .withoutOverwriting)
  }
}

struct ArchiveFilter: Equatable {
  let scan: Date
  let query: String
  let exceptions: Bool

  func indices(in plan: Archive) async throws -> [Int] {
    var matches = [Int]()
    for (index, row) in plan.rows.enumerated() {
      if index % 256 == 0 { try Task.checkCancellation() }
      guard !exceptions || row.target == nil else { continue }
      if query.isEmpty || row.source.localizedCaseInsensitiveContains(query)
        || row.reason.localizedCaseInsensitiveContains(query)
      {
        matches.append(index)
      }
    }
    return matches
  }
}
