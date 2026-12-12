import XCTest

@testable import MyCleanMacTool

final class RecoveryTests: XCTestCase {
  let fm = FileManager.default
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  var home: String { root.path + "/home" }

  override func setUpWithError() throws {
    try fm.createDirectory(atPath: home, withIntermediateDirectories: true)
  }
  override func tearDownWithError() throws { try fm.removeItem(at: root) }

  @discardableResult
  private func write(_ relative: String) throws -> Int64 {
    let path = home + "/" + relative
    try fm.createDirectory(
      atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
    try Data(repeating: 1, count: 16384).write(to: URL(fileURLWithPath: path))
    var info = stat()
    XCTAssertEqual(lstat(path, &info), 0)
    return Int64(info.st_blocks) * 512
  }

  private func scan(_ path: String? = nil, enabled: Set<Area> = []) throws -> Report {
    try Scanner.scan(
      path ?? home, development: true, scope: AccessScope(home: home, enabled: enabled)
    ).0
  }

  private func snapshot(_ reports: [Report]) -> Snapshot {
    Snapshot(
      sample: Sample(
        time: 1, disk: reports.first?.volume ?? "none", total: 100_000_000, free: 1, important: nil),
      reports: reports)
  }

  func testKnownCachesOnlyAndNoNestedDoubleCounting() throws {
    var expected: Int64 = 0
    for cache in [
      ".npm/_cacache/content-v2/data", ".npm/_cacache/app/.build/debug/object",
      ".cache/pip/wheels/pkg", ".cache/yarn/v6/pkg", ".gradle/caches/download",
      ".yarn/berry/cache/package", ".npm/_cacache/app/Package.swift",
    ] { expected += try write(cache) }
    for other in [
      ".npm/token", ".npm/_logs/log", ".gradle/settings", ".gradle/daemon/file",
      ".yarn/cache/tracked.zip", "some/.npm/_cacache/not-home", "Desktop/private",
      ".npm/_cacache/link/Docker.raw", ".npm/_cacache/Docker.qcow2",
      ".npm/_cacache/nested/.git/objects/index", ".npm/_cacache/nested/notes.md",
      ".npm/_cacache/node_modules/a", ".npm/_cacache/.venv/file", "Documents/secret",
    ] { try write(other) }
    let report = try scan()
    let estimate = try XCTUnwrap(snapshot([report]).recovery)
    XCTAssertEqual(estimate.bytes, expected)
    XCTAssertEqual(estimate.groups.count, 4)
    XCTAssertTrue(estimate.partial)
    XCTAssertEqual(estimate.groups.flatMap(\.largest).count, 5)
    XCTAssertTrue(estimate.groups.allSatisfy { !$0.detail.isEmpty })
    let fromParent = try scan(root.path)
    XCTAssertEqual(snapshot([fromParent]).recovery?.bytes, expected)
  }

  func testCacheAndDeveloperScopeAreExplicit() throws {
    let app = try write("Library/Caches/com.apple.Safari/data")
    let pip = try write("Library/Caches/pip/payload")
    let build = try write("Library/Developer/Xcode/DerivedData/App/Build/objects")
    let index = try write("Library/Developer/Xcode/DerivedData/ModuleCache.noindex/objects")
    try write("Library/Caches/Unknown/photos")
    try write("Library/Developer/Xcode/DerivedData/App/SourcePackages/checkouts/user.swift")
    try write("Library/Developer/Xcode/Archives/source")
    let excluded = try scan()
    XCTAssertEqual(snapshot([excluded]).recovery?.bytes, 0)
    let cachesOnly = try scan(enabled: [.caches])
    XCTAssertEqual(snapshot([cachesOnly]).recovery?.bytes, app + pip)
    let all = try scan(enabled: [.caches, .developer])
    XCTAssertEqual(snapshot([all]).recovery?.bytes, app + pip + build + index)
    XCTAssertFalse(try XCTUnwrap(snapshot([all]).recovery).partial)
  }

  func testProjectMarkersRequiredAndGeneratedOutputsOnly() throws {
    let swift = try write("source/.build/arm64-apple-macosx/debug/main.o")
    let next = try write("web/.next/cache/webpack/file")
    for path in [
      "source/Package.swift", "source/.build/checkouts/repo/local.swift",
      "source/.build/debug/notes.txt", "source/.build/release/file.swift",
      "source/.build/debug/worktree/local.o", "source/.build/debug/worktree/.git",
      "source/.build/release/project/.git/refs/main", "source/.build/release/project/file.o",
      "source/.build/repositories/repo/refs", "source/.build/user.txt",
      "web/package.json", "web/.next/server/code", "web/node_modules/file", "web/.git",
      "not-project/.build/debug/main.o", "not-project/.next/cache/webpack/file",
      "repo/.git/web/package.json", "repo/.git/web/.next/cache/data",
      "repo/node_modules/a/Package.swift", "repo/node_modules/a/.build/debug/main.o",
      "repo/.venv/a/package.json", "repo/.venv/a/.next/cache/file",
    ] { try write(path) }
    let report = try scan()
    let value = try XCTUnwrap(snapshot([report]).recovery)
    XCTAssertEqual(value.bytes, swift + next)
    XCTAssertEqual(value.groups.count, 2)
    XCTAssertEqual(
      Set(value.groups.flatMap(\.largest).map(\.path)),
      [home + "/source/.build", home + "/web/.next/cache"])
    let direct = try scan(home + "/repo/node_modules/a")
    XCTAssertEqual(snapshot([direct]).recovery?.bytes, 0)
  }

  func testGitMarkerInCacheExcludesNestedTreeEvenIfMarkerIsALink() throws {
    let keep = try write(".npm/_cacache/normal/payload")
    try write(".npm/_cacache/nested/file")
    try fm.createSymbolicLink(
      atPath: home + "/.npm/_cacache/nested/.git", withDestinationPath: "missing")
    try write(".gradle/caches/path/file")
    try write(".gradle/caches/.git")
    let estimate = try XCTUnwrap(snapshot([try scan()]).recovery)
    XCTAssertEqual(estimate.bytes, keep)
    XCTAssertEqual(estimate.groups.map(\.title), ["Pamięć podręczna npm"])
  }

  func testNoHardlinksOrSymlinksAndNoOverlapAcrossReports() throws {
    let size = try write(".npm/_cacache/single")
    try write(".npm/_cacache/hard")
    try fm.linkItem(atPath: home + "/.npm/_cacache/hard", toPath: home + "/.npm/_cacache/alias")
    try fm.createSymbolicLink(
      atPath: home + "/.npm/_cacache/soft", withDestinationPath: home + "/.npm/_cacache/single")
    let full = try scan()
    let single = try scan(home + "/.npm/_cacache")
    XCTAssertEqual(snapshot([single]).recovery?.bytes, size)
    let estimate = try XCTUnwrap(snapshot([single, full]).recovery)
    XCTAssertEqual(estimate.bytes, size)
    XCTAssertTrue(estimate.partial)
    XCTAssertEqual(estimate.groups.first?.largest.first?.files, 1)
  }

  func testLegacyUnreadableAndDifferentVolumeAreNotReportedAsZero() throws {
    try write("source/file")
    let report = try scan()
    let legacy = Report(path: home, volume: report.volume)
    let decoded = try JSONDecoder().decode(
      Snapshot.self, from: JSONEncoder().encode(snapshot([legacy])))
    XCTAssertNil(decoded.recovery)
    XCTAssertNil(snapshot([]).recovery)
    XCTAssertNil(
      snapshot([
        Report.unreadable(
          home, scope: AccessScope(home: home, enabled: []), status: .missing, reason: "missing")
      ]).recovery)
    let after = try JSONDecoder().decode(
      Snapshot.self, from: JSONEncoder().encode(snapshot([report])))
    XCTAssertEqual(after.recovery?.bytes, 0)
    XCTAssertFalse(try XCTUnwrap(after.recovery).partial)
    var other = report
    other.volume = "other"
    XCTAssertNil(Snapshot(sample: after.sample, reports: [other]).recovery)
    XCTAssertNil(try Scanner.scan(home).0.recovery)
    XCTAssertNil(try Scanner.scan(home, development: true).0.recovery)
  }

  func testGroupsMergeAndKeepThirtyLargestPaths() throws {
    var expected: Int64 = 0
    for i in 0..<75 {
      let parent = i < 70 ? "apps" : "other"
      expected += try write("\(parent)/\(i)/.next/cache/bundle")
      try write("\(parent)/\(i)/package.json")
    }
    let a = try scan(home + "/apps")
    let b = try scan(home + "/other")
    let value = try XCTUnwrap(snapshot([a, b]).recovery)
    XCTAssertEqual(value.groups.count, 1)
    XCTAssertEqual(value.groups.first?.count, 75)
    XCTAssertEqual(value.groups.first?.largest.count, 30)
    XCTAssertEqual(value.bytes, expected)
  }
}
