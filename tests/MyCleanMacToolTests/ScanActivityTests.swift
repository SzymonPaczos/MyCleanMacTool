import Combine
import XCTest

@testable import MyCleanMacTool

final class ScanActivityTests: XCTestCase {
  private let home = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)
  private let suite = UUID().uuidString
  private var prefs: UserDefaults { UserDefaults(suiteName: suite)! }

  override func setUpWithError() throws {
    for name in ["Projects/Example", "Downloads/Hidden", "Test.photoslibrary/Private"] {
      let directory = home.appendingPathComponent(name)
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try Data("test".utf8).write(to: directory.appendingPathComponent("document.txt"))
    }
    try FileManager.default.createSymbolicLink(
      at: home.appendingPathComponent("Shortcut"),
      withDestinationURL: home.appendingPathComponent("Downloads"))
  }

  override func tearDownWithError() throws {
    prefs.removePersistentDomain(forName: suite)
    try FileManager.default.removeItem(at: home)
  }

  func testReportsOnlyEnteredFoldersAndReturnsToParentWithoutChangingScan() throws {
    let scope = AccessScope(home: home.path, enabled: [])
    var names = [String]()
    let report = try Scanner.scan(
      home.path, development: true, scope: scope, folder: { names.append($0) }
    ).0
    XCTAssertEqual(names, ["Katalog domowy", "Projects", "Example", "Projects", "Katalog domowy"])
    XCTAssertEqual(report.files, 1)
    let baseline = try Scanner.scan(home.path, development: true, scope: scope).0
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    XCTAssertEqual(try encoder.encode(report), try encoder.encode(baseline))
    names.removeAll()
    _ = try Scanner.scan(
      home.appendingPathComponent("Downloads").path, scope: scope, folder: { names.append($0) })
    XCTAssertTrue(names.isEmpty)
  }

  func testSingleLineLabelsOnly() {
    XCTAssertEqual(ScanActivity.label("/"), "Katalog główny")
    XCTAssertEqual(ScanActivity.label("/parent/  Dane\n\tprojektu "), "Dane projektu")
    XCTAssertEqual(ScanActivity.label("\n\r"), "Folder")
    XCTAssertEqual(ScanActivity.label(String(repeating: "ż", count: 100)).count, 60)
  }

  @MainActor func testBurstsKeepNewestAndStableFolderDoesNotRefresh() async {
    let activity = ScanActivity()
    var labels = [String]()
    var times = [ContinuousClock.Instant]()
    activity.visit("First")
    await activity.display { name in
      labels.append(name)
      times.append(.now)
      if name == "First" {
        activity.visit("Intermediate")
        activity.visit("Large folder")
      } else {
        activity.visit("Large folder")
        activity.finish()
      }
    }
    XCTAssertEqual(labels, ["First", "Large folder"])
    if times.count == 2 { XCTAssertGreaterThanOrEqual(times[1] - times[0], .milliseconds(390)) }
  }

  @MainActor private func finish(_ model: Monitor) async throws {
    let deadline = ContinuousClock.now.advanced(by: .seconds(5))
    while model.running != nil && ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(5))
    }
    XCTAssertNil(model.running)
    XCTAssertNil(model.scanFolder)
    XCTAssertFalse(model.stoppingScan)
  }

  @MainActor func testForegroundAndBackgroundClearActivityAtCompletion() async throws {
    let model = Monitor(previewPreferences: prefs, home: home.path)
    let projects = home.appendingPathComponent("Projects")
    let folders = (0..<64).map { "Module-\($0)" }
    for folder in folders {
      try FileManager.default.createDirectory(
        at: projects.appendingPathComponent(folder), withIntermediateDirectories: false)
    }
    model.paths = [projects.path]
    var labels = [String]()
    let subscription = model.$scanFolder.compactMap { $0 }.sink { labels.append($0) }
    defer { subscription.cancel() }
    for automatic in [false, true] {
      labels.removeAll()
      if automatic {
        model.scan(.watch, roots: model.paths, automatic: true)
      } else {
        model.scanForRecovery()
      }
      try await finish(model)
      XCTAssertFalse(labels.isEmpty)
      XCTAssertTrue(Set(labels).isSubset(of: folders + ["Projects", "Example"]))
      XCTAssertEqual(model.snapshots.last?.reports.first?.files, 1)
    }
    XCTAssertTrue(model.history.isEmpty)
    XCTAssertEqual(model.snapshots.count, 2)
  }

  @MainActor func testCancelBackgroundAndChangeScopeDropAllPendingUpdates() async throws {
    let model = Monitor(previewPreferences: prefs, home: home.path)
    model.paths = [home.path]
    var labels = [String]()
    let subscription = model.$scanFolder.compactMap { $0 }.sink { labels.append($0) }
    defer { subscription.cancel() }
    model.scan(.watch, roots: model.paths, automatic: true)
    XCTAssertFalse(model.recoveryScanning)
    model.cancelRecovery()
    model.cancelRecovery()
    XCTAssertTrue(model.stoppingScan)
    XCTAssertNil(model.scanFolder)
    try await finish(model)
    XCTAssertEqual(model.recoveryError, "Anulowano skan.")
    model.scanForRecovery()
    model.scopeChanged()
    XCTAssertTrue(model.stoppingScan)
    try await finish(model)
    try await Task.sleep(for: .milliseconds(410))
    XCTAssertTrue(labels.isEmpty)
    XCTAssertTrue(model.snapshots.isEmpty)
  }
}
