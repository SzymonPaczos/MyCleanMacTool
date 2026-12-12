import XCTest

@testable import MyCleanMacTool

final class ArchiveSelectionTests: XCTestCase {
  private let root = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)
  private let fm = FileManager.default

  override func setUpWithError() throws {
    try fm.createDirectory(at: root, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws {
    try fm.removeItem(at: root)
  }

  private func write(_ source: String, bytes: Int = 8192) throws {
    let url = root.appendingPathComponent(source)
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(repeating: 3, count: bytes).write(to: url)
  }

  private func archive() throws -> Archive {
    try XCTUnwrap(Scanner.scan(root.path, archive: true).1)
  }

  private func index(_ name: String, in plan: Archive) throws -> Int {
    try XCTUnwrap(plan.rows.firstIndex { $0.source == name })
  }

  func testMetadataAndAllocatedBlocks() throws {
    try write("note.pdf")
    try write("empty.txt", bytes: 0)
    try write("unknown")
    let start = Date()
    let plan = try archive()
    let selection = ArchiveSelection(plan: plan)
    let ordinary = try Scanner.scan(root.path)
    XCTAssertNil(ordinary.1)
    XCTAssertEqual(plan.volume, ordinary.0.volume)
    XCTAssertGreaterThanOrEqual(plan.measuredAt, start)
    XCTAssertLessThanOrEqual(plan.measuredAt, Date())
    XCTAssertGreaterThan(try XCTUnwrap(plan.totalBytes), 0)
    XCTAssertLessThanOrEqual(try XCTUnwrap(plan.freeBytes), try XCTUnwrap(plan.totalBytes))
    XCTAssertEqual(plan.volumeName, try root.resourceValues(forKeys: [.volumeNameKey]).volumeName)
    XCTAssertEqual(plan.rows.compactMap(\.allocated).count, 3)
    XCTAssertEqual(plan.rows.compactMap(\.allocated).reduce(0, +), ordinary.0.bytes)
    XCTAssertEqual(selection.count, 2)
    XCTAssertEqual(selection.bytes, ordinary.0.entries.first { $0.name == "note.pdf" }?.bytes)
  }

  func testHardLinksRequireReviewAndNormalScanStillCountsOnce() throws {
    try write("original.jpg")
    try fm.linkItem(
      at: root.appendingPathComponent("original.jpg"), to: root.appendingPathComponent("copy.jpg"))
    try write("original.XMP")
    let plan = try archive()
    let links = plan.rows.filter { $0.source.hasSuffix(".jpg") }
    XCTAssertEqual(links.count, 2)
    XCTAssertTrue(
      links.allSatisfy {
        $0.target == nil && $0.allocated == nil && $0.reason.contains("dowiązanie twarde")
      })
    XCTAssertEqual(plan.proposed, 0)
    let selection = ArchiveSelection(plan: plan)
    XCTAssertEqual(selection.bytes, 0)
    let regular = try Scanner.scan(root.path).0
    XCTAssertEqual(regular.files, 2)
    XCTAssertGreaterThan(regular.bytes, 0)
  }

  func testHardLinkedSidecarsHoldBackOnlyTheirOwnPhotoGroups() throws {
    for path in [
      "A/img.CR2", "A/img.jpg", "A/img.XMP", "A/img.AAE", "A/img.pdf",
      "B/img.heic", "C/img.heic", "C/img.AAE",
    ] {
      try write(path)
    }
    try fm.linkItem(
      at: root.appendingPathComponent("A/img.XMP"), to: root.appendingPathComponent("B/img.aae"))
    let plan = try archive()
    var selection = ArchiveSelection(plan: plan)
    for path in ["A/img.CR2", "A/img.jpg", "A/img.AAE", "B/img.heic"] {
      let i = try index(path, in: plan)
      XCTAssertNil(plan.rows[i].target, path)
      XCTAssertNotNil(plan.rows[i].allocated, path)
      selection.set(i, selected: true)
      XCTAssertFalse(selection.isSelected(i), path)
    }
    for path in ["A/img.XMP", "B/img.aae"] {
      let row = plan.rows[try index(path, in: plan)]
      XCTAssertTrue(row.reason.contains("dowiązanie twarde"))
      XCTAssertNil(row.allocated)
    }
    XCTAssertEqual(
      selection.export.rows.filter { $0.target != nil }.map(\.source),
      ["A/img.pdf", "C/img.AAE", "C/img.heic"])
  }

  func testPhotoAndCompanionsToggleTogetherWithinOneDirectory() throws {
    for path in [
      "A/img.CR2", "A/img.jpg", "A/img.xMp", "A/img.AAE", "A/img.pdf", "B/img.jpg", "B/img.xmp",
      "C/img.aae",
    ] {
      try write(path)
    }
    let plan = try archive()
    var selection = ArchiveSelection(plan: plan)
    let group = try ["A/img.CR2", "A/img.jpg", "A/img.xMp", "A/img.AAE"].map {
      try index($0, in: plan)
    }
    let unrelated = try ["A/img.pdf", "B/img.jpg", "B/img.xmp"].map { try index($0, in: plan) }
    let orphan = try index("C/img.aae", in: plan)
    let total = selection.bytes
    XCTAssertEqual(selection.count, 7)
    for i in group {
      selection.set(i, selected: false)
      XCTAssertTrue(group.allSatisfy { !selection.isSelected($0) })
      XCTAssertTrue(unrelated.allSatisfy { selection.isSelected($0) })
      XCTAssertEqual(selection.count, 3)
      XCTAssertEqual(
        selection.bytes, unrelated.reduce(Int64(0)) { $0 + (plan.rows[$1].allocated ?? 0) })
      selection.set(i, selected: true)
      selection.set(i, selected: true)
      XCTAssertTrue(group.allSatisfy { selection.isSelected($0) })
      XCTAssertEqual(selection.bytes, total)
    }
    selection.set(orphan, selected: true)
    XCTAssertFalse(selection.isSelected(orphan))
    XCTAssertNotNil(plan.rows[orphan].allocated)
  }

  func testExportPreservesOrderReasonsAndScanMetadata() throws {
    let rows = [
      Proposal(source: "A.pdf", target: "Docs/A.pdf", reason: "Dokument", allocated: 128),
      Proposal(source: "B.txt", target: "Docs/B.txt", reason: "Tekst", allocated: 64),
      Proposal(source: "c.pdf", target: nil, reason: "Konflikt nazw", allocated: 512),
      Proposal(source: "repo", target: nil, reason: "Chroniony zbiór"),
    ]
    let plan = Archive(
      root: "fixture", volume: "disk", rows: rows, skipped: 2, errors: ["Brak dostępu"],
      totalBytes: 8000, freeBytes: 4000, measuredAt: Date(timeIntervalSince1970: 123456),
      volumeName: "Test")
    var selection = ArchiveSelection(plan: plan)
    XCTAssertEqual(selection.bytes, 192)
    selection.set(-1, selected: true)
    selection.set(rows.count, selected: true)
    selection.set(0, selected: false)
    selection.set(0, selected: false)
    XCTAssertEqual(selection.count, 1)
    XCTAssertEqual(selection.bytes, 64)
    let exported = try JSONDecoder().decode(
      Archive.self, from: JSONEncoder().encode(selection.export))
    XCTAssertEqual(exported.rows.map(\.source), rows.map(\.source))
    XCTAssertEqual(exported.rows.map(\.allocated), rows.map(\.allocated))
    XCTAssertEqual(exported.rows.map(\.target), [nil, "Docs/B.txt", nil, nil])
    XCTAssertEqual(exported.rows[0].reason, "Pominięto przy wyborze")
    XCTAssertEqual(exported.rows.dropFirst().map(\.reason), rows.dropFirst().map(\.reason))
    XCTAssertEqual(exported.skipped, plan.skipped)
    XCTAssertEqual(exported.errors, plan.errors)
    XCTAssertEqual(exported.volumeName, plan.volumeName)
    XCTAssertEqual(exported.freeBytes, plan.freeBytes)
    XCTAssertEqual(exported.totalBytes, plan.totalBytes)
    XCTAssertEqual(exported.measuredAt, plan.measuredAt)
    selection.setAll(false)
    XCTAssertEqual(selection.count, 0)
    XCTAssertEqual(selection.bytes, 0)
    XCTAssertEqual(selection.export.proposed, 0)
    selection.setAll(true)
    XCTAssertEqual(selection.export.rows.map(\.target), rows.map(\.target))
    XCTAssertEqual(selection.bytes, 192)
    XCTAssertEqual(selection.count, plan.proposed)
  }
}
