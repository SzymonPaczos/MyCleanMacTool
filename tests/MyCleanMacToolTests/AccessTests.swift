import XCTest

@testable import MyCleanMacTool

final class AccessTests: XCTestCase {
  func testSilentScanAndIndependentPermissions() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let fm = FileManager.default
    defer { try? fm.removeItem(at: dir) }
    let sample = [
      "Downloads", "Desktop", "Documents", "Pictures", "Pictures/Private.photoslibrary",
      "Projects/demo", "Library/Mail", "Library/Developer",
      "Library/Containers/com.docker.docker/Data/vms", "Library/Containers/other",
      "Library/CloudStorage", "Library/Mobile Documents", "Library/Group Containers", "Music",
      "Movies", ".Trash",
    ]
    for folder in sample {
      let url = dir.appendingPathComponent(folder)
      try fm.createDirectory(at: url, withIntermediateDirectories: true)
      try Data(repeating: 1, count: 8192).write(to: url.appendingPathComponent("file"))
    }
    var scope = AccessScope(home: dir.path, enabled: [])
    let first = try Scanner.scan(dir.path, development: true, scope: scope).0
    XCTAssertEqual(first.files, 1)
    XCTAssertTrue(first.excluded?.contains("Library") == true)
    XCTAssertNil(first.entries.first { $0.name == "Downloads" })
    let downloads = dir.appendingPathComponent("Downloads").path
    XCTAssertEqual(try Scanner.scan(downloads, scope: scope).0.files, 0)
    XCTAssertEqual(ReadStatus.check(downloads), .enabled)
    scope.enabled = [.downloads, .pictures, .docker, .developer]
    let next = try Scanner.scan(dir.path, development: true, scope: scope).0
    XCTAssertEqual(next.files, 5)
    XCTAssertEqual(next.entries.first { $0.name == "Pictures" }?.files, 1)
    XCTAssertTrue(next.excluded?.contains("Biblioteka Zdjęć") == true)
    XCTAssertNotEqual(first.scopeKey, next.scopeKey)
    XCTAssertEqual(try Scanner.scan(downloads, scope: scope).0.files, 1)
    scope.enabled.insert(.library)
    let extended = try Scanner.scan(dir.path, scope: scope).0
    XCTAssertEqual(extended.files, 8)
    XCTAssertTrue(extended.excluded?.contains("Library/CloudStorage") == true)
    XCTAssertEqual(ReadStatus.check(dir.path + "/missing"), .missing)
    XCTAssertEqual(ReadStatus.error(EPERM), .denied)
    XCTAssertEqual(ReadStatus.error(EACCES), .denied)
  }

  func testExplicitChoicePersists() async throws {
    try await MainActor.run {
      let suite = UUID().uuidString
      let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
      defer { prefs.removePersistentDomain(forName: suite) }
      let home = FileManager.default.temporaryDirectory.path
      let center = AccessCenter(prefs: prefs, home: home)
      XCTAssertTrue(center.scope.enabled.isEmpty)
      center.set(.skipped, for: .downloads)
      center.set(.enabled, for: .desktop)
      let reopened = AccessCenter(prefs: prefs, home: home)
      XCTAssertEqual(reopened.states[.downloads], .skipped)
      XCTAssertEqual(reopened.scope.enabled, [.desktop])
    }
  }

  func testScopeKeysAndBoundaries() {
    let policy = AccessScope(home: "/home", enabled: [.docker])
    XCTAssertEqual(policy.excluded("/home/Downloads/project"), .downloads)
    XCTAssertEqual(policy.excluded("/home/documents"), .documents)
    XCTAssertNil(policy.excluded("/home/Downloads-copy"))
    XCTAssertNil(policy.excluded("/home/Library/Containers/com.docker.docker/Data"))
    XCTAssertEqual(policy.excluded("/home/Library/Containers/com.docker.docker-other"), .library)
    XCTAssertEqual(policy.excluded("/home/Library/Mail"), .library)
    XCTAssertEqual(policy.excluded("/home/Library/Developer"), .developer)
    XCTAssertEqual(policy.excluded("/home/Library/Caches"), .caches)
  }
}
