import XCTest

@testable import MyCleanMacTool

final class StorageTests: XCTestCase {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  override func setUpWithError() throws {
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  }
  override func tearDownWithError() throws { try FileManager.default.removeItem(at: dir) }

  func testRealVolume() throws {
    let s = try Sample.measure()
    XCTAssertGreaterThan(s.total, 0)
    XCTAssertLessThanOrEqual(s.free, s.total)
    XCTAssertFalse(s.disk.isEmpty)
  }
  func testHistory() throws {
    let url = dir.appendingPathComponent("test.sqlite")
    let s = try Sample.measure()
    do {
      let store = try History(url: url)
      try store.save(s, kind: "disk", time: s.time)
      try store.save(s, kind: "disk", time: s.time - 100 * 86400)
      try store.save(Snapshot(sample: s, reports: []), kind: "folders", time: s.time)
      try store.save(Snapshot(sample: s, reports: []), kind: "folders", time: s.time - 9 * 86400)
    }
    let reopened = try History(url: url)
    try reopened.prune()
    let rows = try reopened.load(Sample.self, kind: "disk", since: 0, limit: 10)
    XCTAssertEqual(rows.map(\.free), [s.free])
    XCTAssertEqual(rows.first?.swap, s.swap)
    XCTAssertEqual(try reopened.load(Snapshot.self, kind: "folders", since: 0, limit: 10).count, 1)
    try reopened.clear()
    XCTAssertTrue(try reopened.load(Sample.self, kind: "disk", since: 0, limit: 10).isEmpty)
  }
  func testFileGrowthHardLinksAndSymlinks() throws {
    let fm = FileManager.default
    let root = dir.appendingPathComponent("root")
    try fm.createDirectory(at: root, withIntermediateDirectories: true)
    let file = root.appendingPathComponent(".hidden")
    try Data(repeating: 1, count: 8192).write(to: file)
    try fm.createSymbolicLink(at: root.appendingPathComponent("loop"), withDestinationURL: dir)
    try fm.linkItem(at: file, to: root.appendingPathComponent("another"))
    let a = try Scanner.scan(root.path).0
    XCTAssertEqual(a.files, 1)
    try Data(repeating: 2, count: 131072).write(to: root.appendingPathComponent("second"))
    let b = try Scanner.scan(root.path).0
    XCTAssertEqual(b.files, 2)
    XCTAssertGreaterThan(b.bytes, a.bytes)
    XCTAssertEqual(b.entries.reduce(0) { $0 + $1.bytes }, b.bytes)
  }
  func testArchive() throws {
    let fm = FileManager.default
    let repo = dir.appendingPathComponent("project")
    try fm.createDirectory(
      at: repo.appendingPathComponent(".git"), withIntermediateDirectories: true)
    try Data().write(to: repo.appendingPathComponent("secret.jpg"))
    for name in ["IMG.CR2", "IMG.XMP", "file.pdf", "unknown", "alone.xmp"] {
      try Data().write(to: dir.appendingPathComponent(name))
    }
    let before = try fm.contentsOfDirectory(atPath: dir.path).sorted()
    let a = try XCTUnwrap(Scanner.scan(dir.path, archive: true).1)
    let b = try XCTUnwrap(Scanner.scan(dir.path, archive: true).1)
    XCTAssertEqual(try fm.contentsOfDirectory(atPath: dir.path).sorted(), before)
    XCTAssertEqual(a.rows.map(\.target), b.rows.map(\.target))
    XCTAssertFalse(a.rows.contains { $0.source.contains("secret") })
    XCTAssertEqual(a.rows.compactMap(\.target).count, 3)
    XCTAssertEqual(
      a.rows.first(where: { $0.source == "IMG.XMP" })?.target, "Zdjęcia i filmy/IMG.XMP")
    XCTAssertNil(a.rows.first(where: { $0.source == "alone.xmp" })?.target)
  }
  func testBalance() {
    func sample(_ free: Int64, _ size: Int64, _ omitted: Int = 0) -> Snapshot {
      Snapshot(
        sample: Sample(time: 0, disk: "a", total: 1000, free: free, important: nil),
        reports: [Report(path: "/x", volume: "a", bytes: size, skipped: omitted)])
    }
    let before = sample(500, 120)
    let after = sample(405, 184)
    XCTAssertEqual(after.residual(from: before), 31)
    XCTAssertNil(sample(405, 184, 1).residual(from: before))
    XCTAssertEqual(sample(520, 115).residual(from: before), -15)
  }
  func testNoOverlap() {
    XCTAssertTrue(Scanner.overlaps("/x/y", "/x"))
    XCTAssertFalse(Scanner.overlaps("/x/y", "/x/y2"))
  }
}
