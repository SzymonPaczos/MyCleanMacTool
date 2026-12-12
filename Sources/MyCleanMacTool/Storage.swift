import Foundation
import SQLite3

struct Problem: LocalizedError {
  var errorDescription: String?
  init(_ text: String) { errorDescription = text }
}

struct Sample: Codable, Identifiable {
  let time: Double
  let disk: String
  let total: Int64
  let free: Int64
  let important: Int64?
  var swap: Int64? = nil
  var id: Double { time }
  var used: Int64 { total - free }
  var percent: Double { 100 * Double(used) / Double(max(total, 1)) }
  var date: Date { Date(timeIntervalSince1970: time) }

  static func measure() throws -> Sample {
    let home = FileManager.default.homeDirectoryForCurrentUser
    let r = try home.resourceValues(forKeys: [
      .volumeTotalCapacityKey, .volumeAvailableCapacityKey,
      .volumeAvailableCapacityForImportantUsageKey, .volumeUUIDStringKey,
    ])
    guard let total = r.volumeTotalCapacity, total > 0, let free = r.volumeAvailableCapacity,
      let uuid = r.volumeUUIDString
    else { throw Problem("Brakuje danych o wolumenie domowym.") }
    var mem = xsw_usage()
    var size = MemoryLayout<xsw_usage>.size
    let swap = sysctlbyname("vm.swapusage", &mem, &size, nil, 0) == 0 ? Int64(mem.xsu_used) : nil
    return Sample(
      time: Date().timeIntervalSince1970, disk: uuid, total: Int64(total),
      free: Int64(free), important: r.volumeAvailableCapacityForImportantUsage, swap: swap)
  }
}

struct Entry: Codable, Identifiable {
  let path: String
  var bytes: Int64
  var files: Int
  var id: String { path }
  var name: String { (path as NSString).lastPathComponent }
}

struct Report: Codable, Identifiable {
  var path: String
  var volume: String
  var bytes: Int64 = 0
  var files = 0
  var skipped = 0
  var errors = [String]()
  var entries = [Entry]()
  var development: [DevGroup]?
  var scopeKey: String?
  var excluded: [String]?
  var denied: [String]?
  var rootStatus: ReadStatus?
  var accessFailures: [String: ReadStatus]?
  var recovery: [RecoveryGroup]?
  var id: String { path }
  var name: String { (path as NSString).lastPathComponent }
  var hasMeasurement: Bool { rootStatus == nil && !volume.isEmpty }
  var comparable: Bool {
    hasMeasurement && accessFailures?.isEmpty != false && denied?.isEmpty != false
  }

  static func unreadable(
    _ path: String, scope: AccessScope, status: ReadStatus, reason: String, observe: Bool = true
  ) -> Report {
    var report = Report(
      path: path, volume: "", skipped: 1, errors: [reason], scopeKey: scope.key, rootStatus: status)
    if observe {
      for area in scope.affected(by: path) { report.recordFailure(status, area: area) }
    }
    return report
  }

  mutating func recordFailure(_ status: ReadStatus, area: Area) {
    if accessFailures == nil { accessFailures = [:] }
    accessFailures?[area.rawValue] = status
    if status == .denied { denied = accessFailures?.filter { $0.value == .denied }.keys.sorted() }
  }
}
struct Snapshot: Codable {
  let sample: Sample
  let reports: [Report]

  func changes(from before: Snapshot?) -> [(String, Int64)] {
    guard let before, sample.disk == before.sample.disk else { return [] }
    return reports.compactMap { new -> (String, Int64)? in
      guard new.comparable, new.skipped == 0,
        let old = before.reports.first(where: {
          $0.comparable && $0.path == new.path && $0.volume == new.volume && $0.skipped == 0
            && $0.scopeKey == new.scopeKey
        })
      else { return nil }
      return (new.path, new.bytes - old.bytes)
    }.sorted { abs($0.1) > abs($1.1) }
  }

  func visibleChange(from before: Snapshot) -> Int64? {
    guard sample.disk == before.sample.disk, sample.total == before.sample.total,
      !reports.isEmpty, reports.count == before.reports.count
    else { return nil }
    var total: Int64 = 0
    for (old, new) in zip(before.reports, reports) {
      guard new.comparable, old.comparable, new.path == old.path, old.volume == new.volume,
        new.scopeKey == old.scopeKey
      else { return nil }
      total += new.bytes - old.bytes
    }
    return total
  }

  // The difference is an estimate, never a claim about physical APFS blocks.
  func residual(from before: Snapshot) -> Int64? {
    let diff = changes(from: before)
    guard !diff.isEmpty, diff.count == reports.count, diff.count == before.reports.count,
      reports.allSatisfy({ $0.volume == sample.disk }), sample.total == before.sample.total
    else { return nil }
    return sample.used - before.sample.used - diff.reduce(0) { $0 + $1.1 }
  }
}

final class History {
  private var db: OpaquePointer?
  init(url: URL) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    guard sqlite3_open(url.path, &db) == SQLITE_OK else {
      throw Problem("Nie udało się otworzyć historii.")
    }
    sqlite3_busy_timeout(db, 1000)
    try run(
      "PRAGMA secure_delete=ON; CREATE TABLE IF NOT EXISTS records(kind TEXT, t REAL, data BLOB, PRIMARY KEY(kind,t))"
    )
  }
  deinit { sqlite3_close(db) }
  private func run(_ sql: String) throws {
    guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw failure }
  }
  private var failure: Problem { Problem("Historia • " + String(cString: sqlite3_errmsg(db))) }
  func save<T: Encodable>(_ value: T, kind: String, time: Double) throws {
    let data = try JSONEncoder().encode(value)
    var stmt: OpaquePointer?
    defer { sqlite3_finalize(stmt) }
    guard
      sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO records VALUES (?,?,?)", -1, &stmt, nil)
        == SQLITE_OK
    else { throw failure }
    let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    sqlite3_bind_text(stmt, 1, kind, -1, copy)
    sqlite3_bind_double(stmt, 2, time)
    _ = data.withUnsafeBytes { sqlite3_bind_blob(stmt, 3, $0.baseAddress, Int32($0.count), copy) }
    guard sqlite3_step(stmt) == SQLITE_DONE else { throw failure }
  }
  func load<T: Decodable>(_ type: T.Type, kind: String, since: Double, limit: Int) throws -> [T] {
    var stmt: OpaquePointer?
    defer { sqlite3_finalize(stmt) }
    guard
      sqlite3_prepare_v2(
        db, "SELECT data FROM records WHERE kind=? AND t>=? ORDER BY t DESC LIMIT ?", -1, &stmt, nil
      ) == SQLITE_OK
    else { throw failure }
    sqlite3_bind_text(stmt, 1, kind, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    sqlite3_bind_double(stmt, 2, since)
    sqlite3_bind_int64(stmt, 3, Int64(limit))
    var rows = [T]()
    while true {
      let code = sqlite3_step(stmt)
      if code == SQLITE_DONE { return rows.reversed() }
      guard code == SQLITE_ROW, let bytes = sqlite3_column_blob(stmt, 0) else { throw failure }
      rows.append(
        try JSONDecoder().decode(
          type, from: Data(bytes: bytes, count: Int(sqlite3_column_bytes(stmt, 0)))))
    }
  }
  func prune() throws {
    try run(
      "DELETE FROM records WHERE t < strftime('%s','now','-90 days') OR (kind='folders' AND t < strftime('%s','now','-8 days'))"
    )
  }
  func clear() throws { try run("DELETE FROM records") }
}
