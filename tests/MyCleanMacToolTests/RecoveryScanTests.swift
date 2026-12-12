import XCTest

@testable import MyCleanMacTool

final class RecoveryScanTests: XCTestCase {
  private let home = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)
  private let suite = UUID().uuidString
  private var prefs: UserDefaults { UserDefaults(suiteName: suite)! }

  override func setUpWithError() throws {
    try write(".npm/_cacache")
  }

  override func tearDownWithError() throws {
    prefs.removePersistentDomain(forName: suite)
    try FileManager.default.removeItem(at: home)
  }

  private func write(_ path: String) throws {
    let dir = home.appendingPathComponent(path)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    try Data(repeating: 1, count: 16384).write(to: dir.appendingPathComponent("entry"))
  }

  @MainActor private func monitor() -> Monitor {
    let model = Monitor(previewPreferences: prefs, home: home.path)
    model.paths = [home.path]
    return model
  }

  @MainActor private func finish(_ model: Monitor) async throws {
    let deadline = ContinuousClock.now.advanced(by: .seconds(5))
    while model.running != nil && ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(5))
    }
    XCTAssertNil(model.running)
    XCTAssertFalse(model.recoveryScanning)
    XCTAssertEqual(model.progress, "")
  }

  @MainActor func testOneShotHonorsExplicitAccessWithoutStartingRecording() async throws {
    try write("Downloads")
    try write("Library/Caches/com.apple.Safari")
    let model = monitor()
    model.access.set(.denied, for: .downloads)
    model.scanForRecovery()
    XCTAssertEqual(model.running, .watch)
    XCTAssertTrue(model.recoveryScanning)
    try await finish(model)

    XCTAssertNil(model.recoveryError)
    XCTAssertFalse(model.recording)
    XCTAssertTrue(model.history.isEmpty)
    XCTAssertEqual(model.access.states[.downloads], .denied)
    XCTAssertEqual(model.access.states[.caches], .unknown)
    let snapshot = try XCTUnwrap(model.snapshots.last)
    let estimate = try XCTUnwrap(snapshot.recovery)
    XCTAssertTrue(estimate.partial)
    XCTAssertEqual(snapshot.reports.first?.files, 1)
    XCTAssertGreaterThan(estimate.bytes, 0)
    XCTAssertEqual(estimate.bytes, snapshot.reports.first?.bytes)
  }

  @MainActor func testRepeatedRequestsJoinCurrentWatch() async throws {
    let model = monitor()
    model.recording = true
    model.scan(.watch, roots: model.paths, automatic: true)
    XCTAssertFalse(model.recoveryScanning)
    model.scanForRecovery()
    model.scanForRecovery()
    XCTAssertTrue(model.recoveryScanning)
    try await finish(model)
    XCTAssertEqual(model.snapshots.count, 1)
    XCTAssertEqual(model.history.count, 1)
    XCTAssertNotNil(model.snapshots.last?.recovery)
    XCTAssertNil(model.recoveryError)
  }

  @MainActor func testReadableFolderWithNoCandidatesReplacesPreviousEstimateWithZero() async throws
  {
    let model = monitor()
    model.scanForRecovery()
    try await finish(model)
    XCTAssertGreaterThan(try XCTUnwrap(model.snapshots.last?.recovery).bytes, 0)
    try FileManager.default.removeItem(at: home.appendingPathComponent(".npm"))
    model.scanForRecovery()
    try await finish(model)
    XCTAssertNil(model.recoveryError)
    XCTAssertEqual(model.snapshots.count, 2)
    XCTAssertEqual(model.snapshots.last?.recovery?.bytes, 0)
  }

  @MainActor func testCancelledOrFailedScanPreservesResultUntilExplicitRetry() async throws {
    let model = monitor()
    let folder = home.appendingPathComponent(".npm")
    model.paths = [folder.path]
    model.scan(.watch, roots: model.paths)
    try await finish(model)
    let good = try XCTUnwrap(model.snapshots.last)
    XCTAssertNotNil(good.recovery)

    model.scanForRecovery()
    model.cancelRecovery()
    try await finish(model)
    XCTAssertNotNil(model.recoveryError)
    XCTAssertEqual(model.snapshots.last?.sample.time, good.sample.time)

    try FileManager.default.removeItem(at: folder)
    model.scanForRecovery()
    try await finish(model)
    XCTAssertNotNil(model.recoveryError)
    XCTAssertEqual(model.snapshots.last?.sample.time, good.sample.time)

    try write(".npm/_cacache")
    model.scanForRecovery()
    try await finish(model)
    XCTAssertNotNil(model.recoveryError)
    XCTAssertEqual(model.snapshots.count, 1)

    model.scan(.watch, roots: model.paths)
    try await finish(model)
    XCTAssertNil(model.recoveryError)
    XCTAssertEqual(model.snapshots.count, 2)
  }

  @MainActor func testPausedRootIsNotRetriedAlongsideHealthyOne() async throws {
    let paused = home.appendingPathComponent("Private").path
    try write("Private")
    let paths = [paused, home.appendingPathComponent(".npm").path]
    var failures = WatchFailures(prefs: prefs)
    let report = Report.unreadable(
      paused, scope: AccessScope(home: home.path, enabled: []),
      status: .denied, reason: "Denied", observe: false)
    failures.update([report], paths: paths, prefs: prefs)
    let model = monitor()
    model.paths = paths
    model.scanForRecovery()
    try await finish(model)
    let snapshot = try XCTUnwrap(model.snapshots.last)
    XCTAssertEqual(snapshot.reports.first?.rootStatus, .denied)
    XCTAssertEqual(snapshot.reports.first?.files, 0)
    XCTAssertEqual(snapshot.recovery?.partial, true)
    XCTAssertGreaterThan(try XCTUnwrap(snapshot.recovery).bytes, 0)
    XCTAssertNil(model.recoveryError)
  }

  @MainActor func testChangedRootsOrPermissionsDiscardPendingResult() async throws {
    let model = monitor()
    model.scanForRecovery()
    model.updateRoots([])
    try await finish(model)
    XCTAssertNotNil(model.recoveryError)
    XCTAssertTrue(model.snapshots.isEmpty)
    model.scanForRecovery()
    XCTAssertNil(model.running)
    XCTAssertFalse(model.recoveryScanning)
    XCTAssertNotNil(model.recoveryError)

    model.updateRoots([home.path])
    model.scanForRecovery()
    model.access.set(.enabled, for: .downloads)
    try await finish(model)
    XCTAssertNotNil(model.recoveryError)
    XCTAssertTrue(model.snapshots.isEmpty)
    model.scanForRecovery()
    try await finish(model)
    XCTAssertEqual(model.access.states[.downloads], .missing)
    XCTAssertNotNil(model.recoveryError)
    XCTAssertTrue(model.snapshots.isEmpty)
  }

  @MainActor func testRecoveryDoesNotInterruptArchiveOrExplorer() async throws {
    let model = monitor()
    for job in [Job.archive, .browse] {
      model.scan(job, roots: model.paths)
      model.scanForRecovery()
      model.cancelRecovery()
      XCTAssertFalse(model.recoveryScanning)
      XCTAssertEqual(model.running, job)
      try await finish(model)
      XCTAssertTrue(model.snapshots.isEmpty)
    }
    XCTAssertNotNil(model.archive)
    XCTAssertNotNil(model.explorer)
  }
}
