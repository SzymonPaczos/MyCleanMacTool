import XCTest

@testable import MyCleanMacTool

final class AccessLifecycleTests: XCTestCase {
  private let root = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)
  private let suite = UUID().uuidString
  private var prefs: UserDefaults { UserDefaults(suiteName: suite)! }
  private var home: String { root.appendingPathComponent("a/b/c/home").path }

  override func setUpWithError() throws {
    try FileManager.default.createDirectory(atPath: home, withIntermediateDirectories: true)
  }
  override func tearDownWithError() throws {
    prefs.removePersistentDomain(forName: suite)
    try FileManager.default.removeItem(at: root)
  }
  private func write(in directory: String) throws {
    try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
    try Data(repeating: 1, count: 16384).write(to: URL(fileURLWithPath: directory + "/entry"))
  }

  @MainActor
  func testOldApprovalRequiresCurrentIdentityAndTime() {
    let first = AccessCenter(prefs: prefs, home: home)
    first.set(.enabled, for: .desktop)
    first.set(.skipped, for: .downloads)
    first.set(.denied, for: .documents)
    XCTAssertTrue(AccessCenter(prefs: prefs, home: home).scope.enabled.contains(.desktop))
    prefs.set("different build", forKey: "accessBuild.v3")
    let changed = AccessCenter(prefs: prefs, home: home)
    XCTAssertEqual(changed.states[.desktop], .unknown)
    XCTAssertEqual(changed.awaitingConfirmation, [.desktop])
    changed.set(.skipped, for: .desktop)
    XCTAssertTrue(changed.awaitingConfirmation.isEmpty)
    XCTAssertEqual(changed.states[.downloads], .skipped)
    XCTAssertEqual(changed.states[.documents], .denied)
    changed.set(.enabled, for: .downloads)
    prefs.removeObject(forKey: "accessTimes.v3")
    let undated = AccessCenter(prefs: prefs, home: home)
    XCTAssertTrue(undated.scope.enabled.isEmpty)
    prefs.set([Area.downloads.rawValue: Date.distantFuture], forKey: "accessTimes.v3")
    XCTAssertTrue(AccessCenter(prefs: prefs, home: home).scope.enabled.isEmpty)
  }

  @MainActor
  func testLossOfDirectAccessAndExplicitRecheck() async throws {
    let center = AccessCenter(prefs: prefs, home: home)
    let downloads = Area.downloads.path(in: home)
    try write(in: downloads)
    await center.check(.downloads)
    let prior = center.scope
    let good = try Scanner.scan(downloads, scope: prior).0
    let denied = Report.unreadable(
      downloads, scope: prior, status: .error(EACCES), reason: "denied")
    center.applyFailures([denied], started: Date())
    XCTAssertEqual(center.states[.downloads], .denied)
    XCTAssertFalse(center.scope.enabled.contains(.downloads))
    let excluded = try Scanner.scan(downloads, scope: center.scope).0
    XCTAssertEqual(excluded.rootStatus, .denied)
    XCTAssertFalse(excluded.hasMeasurement)
    XCTAssertTrue(excluded.entries.isEmpty)
    let sample = Sample(time: 1, disk: good.volume, total: 100, free: 40, important: nil)
    let before = Snapshot(sample: sample, reports: [good])
    let after = Snapshot(sample: sample, reports: [denied])
    XCTAssertTrue(after.changes(from: before).isEmpty)
    XCTAssertNil(after.residual(from: before))
    XCTAssertNil(after.visibleChange(from: before))
    var partial = good
    partial.recordFailure(.missing, area: .downloads)
    let incomplete = Snapshot(sample: sample, reports: [partial])
    XCTAssertNil(incomplete.visibleChange(from: before))
    XCTAssertNil(before.visibleChange(from: incomplete))
    let stale = Date.distantPast
    await center.check(.downloads)
    center.applyFailures([denied], started: stale)
    XCTAssertEqual(center.states[.downloads], .enabled)
    XCTAssertEqual(try Scanner.scan(downloads, scope: center.scope).0.files, 1)
  }

  @MainActor
  func testMissingRootAndMissingProbeWhileScanningAncestor() throws {
    let center = AccessCenter(prefs: prefs, home: home)
    center.set(.enabled, for: .desktop)
    center.set(.enabled, for: .docker)
    let desktop = Area.desktop.path(in: home)
    let direct = try Scanner.scan(desktop, scope: center.scope).0
    XCTAssertEqual(direct.rootStatus, .missing)
    XCTAssertFalse(direct.hasMeasurement)
    center.applyFailures([direct], started: Date())
    XCTAssertEqual(center.states[.desktop], .missing)
    XCTAssertEqual(center.states[.docker], .enabled)
    try write(in: home + "/Projects")
    let result = try Scanner.scan(home, scope: center.scope).0
    XCTAssertEqual(result.files, 1)
    XCTAssertEqual(result.accessFailures?[Area.docker.rawValue], .missing)
    center.applyFailures([result], started: Date())
    XCTAssertEqual(center.states[.docker], .missing)
    XCTAssertTrue(center.scope.enabled.isEmpty)
  }

  func testNestedHomeAndPackageRootCannotBypassExclusions() throws {
    let scope = AccessScope(home: home, enabled: [.docker])
    try write(in: home + "/Projects")
    try write(in: home + "/Downloads/test")
    try write(in: home + "/Library/Containers/other/Data")
    try write(in: Area.docker.probe(in: home))
    let inside = home + "/Projects/Library.photoslibrary/Contents"
    try write(in: inside)
    let result = try Scanner.scan(root.path, scope: scope).0
    XCTAssertEqual(result.files, 2)
    XCTAssertTrue(result.excluded?.contains(Area.downloads.rawValue) == true)
    XCTAssertTrue(result.excluded?.contains(Area.library.rawValue) == true)
    XCTAssertEqual(try Scanner.scan(inside, scope: scope).0.rootStatus, .skipped)
    XCTAssertEqual(scope.excluded(home.uppercased() + "/projects/../downloads"), .downloads)
    XCTAssertEqual(scope.excluded("/System/Volumes/Data" + home + "/Downloads"), .downloads)
  }

  func testCustomRootPausedUntilManualReadWithoutAffectingOtherRoots() throws {
    let scope = AccessScope(home: home, enabled: [])
    let custom = home + "/projects/app"
    let intact = home + "/projects/other"
    try write(in: intact)
    let paused = try Scanner.scan(custom, scope: scope).0
    let success = try Scanner.scan(intact, scope: scope).0
    var failures = WatchFailures(prefs: prefs)
    failures.update([paused, success], paths: [custom, intact], prefs: prefs)
    try write(in: custom)
    var reopened = WatchFailures(prefs: prefs)
    XCTAssertEqual(reopened.placeholder(custom, scope: scope)?.rootStatus, .missing)
    XCTAssertNil(reopened.placeholder(intact, scope: scope))
    let manual = try Scanner.scan(custom, scope: scope).0
    reopened.update([manual, success], paths: [custom, intact], prefs: prefs)
    XCTAssertNil(reopened.placeholder(custom, scope: scope))
  }
}
