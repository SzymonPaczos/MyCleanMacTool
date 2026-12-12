import XCTest

@testable import MyCleanMacTool

final class DevTests: XCTestCase {
  func testDeveloperTree() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let fm = FileManager.default
    defer { try? fm.removeItem(at: dir) }
    func make(_ relative: String, _ content: Data = Data(repeating: 1, count: 16384)) throws {
      let file = dir.appendingPathComponent(relative)
      try fm.createDirectory(
        at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try content.write(to: file)
    }
    try make("project/node_modules/a/node_modules/b/file")
    try make("project/.git", Data("gitdir: ../main/.git/worktrees/project\n".utf8))
    try make("project/.build/compiled")
    try make("project/sub/.git", Data("gitdir: ../../.git/modules/sub\n".utf8))
    try make("other/node_modules/a/file")
    try make("other/.git/objects/pack")
    try make(".npm/_cacache/pkg")
    try make("vm/Docker.raw")
    let report = try Scanner.scan(dir.path, development: true).0
    let dev = try XCTUnwrap(report.development)
    XCTAssertEqual(dev.first { $0.name.contains("node_modules") }?.count, 2)
    XCTAssertEqual(dev.first { $0.name.contains("npm") }?.count, 1)
    XCTAssertEqual(dev.first { $0.name.contains("Swift") }?.count, 1)
    XCTAssertEqual(dev.first { $0.name == DevIndex.docker }?.count, 1)
    let worktree = try XCTUnwrap(dev.first { $0.name == DevIndex.trees })
    XCTAssertEqual(worktree.count, 1)
    XCTAssertEqual(worktree.largest.first?.name, "project")
    XCTAssertEqual(worktree.bytes, report.entries.first { $0.name == "project" }?.bytes)
    XCTAssertEqual(report.bytes, try Scanner.scan(dir.path).0.bytes)
    let roundtrip = try JSONDecoder().decode(Report.self, from: JSONEncoder().encode(report))
    XCTAssertEqual(roundtrip.development?.count, dev.count)
  }

  func testOldReportStillLoads() throws {
    let report = try JSONDecoder().decode(
      Report.self,
      from: Data(
        #"{"path":"/","volume":"v","bytes":3,"files":1,"skipped":0,"errors":[],"entries":[]}"#.utf8)
    )
    XCTAssertNil(report.development)
  }

  func testTimeMachineEvents() {
    let source = BackupSource(
      name: "Test",
      names: [
        "com.apple.TimeMachine.2025-11-01-213948.backup",
        "com.apple.TimeMachine.2025-11-05-000001.backup",
        "com.apple.TimeMachine.2025-11-06-213948.local",
        "com.apple.TimeMachine.2025-13-41-213948.backup", "other",
      ], suffix: "backup")
    XCTAssertEqual(source.dates, ["2025-11-05   00:00:01", "2025-11-01   21:39:48"])
    XCTAssertNil(BackupSource(name: "offline", names: nil, suffix: "backup").dates)
  }

  func testDockerStats() {
    XCTAssertEqual(DockerRow("Local Volumes|8|3|10.5GB|1.5GB (14%)")?.size, "10.5GB")
    XCTAssertNil(DockerRow("unavailable"))
  }
}
