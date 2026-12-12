import XCTest

@testable import MyCleanMacTool

final class ArchiveExportTests: XCTestCase {
  func testFilterPreservesIndicesAndRejectsStaleSelections() async throws {
    let plan = Archive(
      root: "/fixture", volume: "volume",
      rows: [
        Proposal(source: "A", target: nil, reason: "Chroniony"),
        Proposal(source: "B.pdf", target: "Dokumenty/B.pdf", reason: "Dokumenty"),
        Proposal(source: "B.xmp", target: nil, reason: "Brak pary"),
      ], skipped: 0, errors: [])
    let filter = ArchiveFilter(scan: plan.measuredAt, query: "b.", exceptions: true)
    let indices = try await filter.indices(in: plan)
    XCTAssertEqual(indices, [2])
    let another = ArchiveFilter(
      scan: plan.measuredAt.addingTimeInterval(1), query: "b.", exceptions: true)
    XCTAssertNotEqual(filter, another)
  }

  func testExportOutsideSourceWithoutOverwriting() throws {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      .resolvingSymlinksInPath()
    defer { try? fm.removeItem(at: root) }
    let folder = root.appendingPathComponent("source")
    try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data("test".utf8).write(to: folder.appendingPathComponent("A.pdf"))
    let plan = try XCTUnwrap(Scanner.scan(folder.path, archive: true).1)
    var selection = ArchiveSelection(plan: plan)
    let output = root.appendingPathComponent("plan.json")
    XCTAssertThrowsError(
      try selection.save(to: folder.appendingPathComponent("plan.json"), homeVolume: plan.volume))
    XCTAssertThrowsError(try selection.save(to: output, homeVolume: "other"))
    try selection.save(to: output, homeVolume: plan.volume)
    selection.setAll(false)
    XCTAssertThrowsError(try selection.save(to: output, homeVolume: plan.volume))
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    XCTAssertEqual(try decoder.decode(Archive.self, from: Data(contentsOf: output)).proposed, 1)
    XCTAssertEqual(try fm.contentsOfDirectory(atPath: folder.path), ["A.pdf"])
  }
}
