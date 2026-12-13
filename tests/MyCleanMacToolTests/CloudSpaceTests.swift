import XCTest

@testable import MyCleanMacTool

final class CloudSpaceTests: XCTestCase {
  private let home = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)
  private let suite = UUID().uuidString
  private var drive: String { CloudSpace.drive(in: home.path) }

  override func tearDownWithError() throws {
    UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
    if FileManager.default.fileExists(atPath: home.path) {
      try FileManager.default.removeItem(at: home)
    }
  }

  @MainActor private func monitor() throws -> Monitor {
    let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
    return Monitor(previewPreferences: prefs, home: home.path)
  }

  private func write(_ folder: String) throws {
    try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
    try Data(repeating: 1, count: 16_384).write(to: URL(fileURLWithPath: folder + "/sample"))
  }

  @MainActor private func finish(_ model: Monitor) async throws {
    let deadline = ContinuousClock.now.advanced(by: .seconds(5))
    while model.running != nil && ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(5))
    }
    XCTAssertNil(model.running)
  }

  func testPresentationDistinguishesPartialEmptyUnavailableAndOldResults() {
    let date = Date()
    func reading(_ report: Report, failed: Bool = false, checked: Date? = nil) -> CloudReading {
      CloudReading(
        home: home.path, status: .enabled, report: report, measuredAt: date,
        checkedAt: checked, refreshing: false, failed: failed)
    }
    let parent = Report(path: Area.icloud.path(in: home.path), volume: "fixture", bytes: 42)
    XCTAssertNil(reading(parent).amount)
    var report = Report(path: drive, volume: "fixture")
    XCTAssertEqual(reading(report).amount, "0 B")
    XCTAssertFalse(reading(report).previous)
    XCTAssertTrue(reading(report, failed: true).previous)
    XCTAssertTrue(reading(report, checked: date.addingTimeInterval(1)).previous)
    report.skipped = 1
    XCTAssertEqual(reading(report).amount, "Brak pełnego odczytu")
    report.bytes = 80
    XCTAssertEqual(reading(report).amount, "≥ 80 B")
    report.rootStatus = .denied
    XCTAssertNil(reading(report).amount)
  }

  @MainActor func testRequiresExplicitICloudAccessAndExactDriveRoot() throws {
    let m = try monitor()
    XCTAssertEqual(drive, home.path + "/Library/Mobile Documents/com~apple~CloudDocs")
    m.access.set(.enabled, for: .cloud)
    m.access.set(.enabled, for: .library)
    for state: ReadStatus in [.unknown, .denied, .skipped, .missing, .unavailable, .reading] {
      m.access.set(state, for: .icloud)
      m.scan(.cloud, roots: [drive])
      XCTAssertNil(m.running)
      XCTAssertNil(m.cloudReport)
      XCTAssertNotNil(m.cloudError)
      XCTAssertEqual(m.access.states[.icloud], state)
    }
    m.access.set(.enabled, for: .icloud)
    for roots in [[Area.icloud.path(in: home.path)], [drive, home.path], [drive + "/.."]] {
      m.scan(.cloud, roots: roots)
      XCTAssertNil(m.running)
      XCTAssertNotNil(m.cloudError)
    }
  }

  @MainActor func testScanIsLocalIsolatedAndSkipsMediaAndLinks() async throws {
    let m = try monitor()
    let sibling = Area.icloud.path(in: home.path) + "/OtherApp"
    try write(sibling)
    try write(drive + "/Projekt")
    try write(drive + "/Photos.photoslibrary")
    try FileManager.default.createSymbolicLink(
      atPath: drive + "/link", withDestinationPath: sibling)
    m.explorer = Report(path: "/fixture", volume: "fixture")
    m.access.set(.enabled, for: .icloud)
    XCTAssertNil(m.cloudReport)
    m.scan(.cloud, roots: [drive])
    try await finish(m)
    XCTAssertNil(m.cloudError)
    XCTAssertNotNil(m.cloudMeasuredAt)
    let report = try XCTUnwrap(m.cloudReport)
    XCTAssertEqual(report.path, drive)
    XCTAssertEqual(report.files, 1)
    XCTAssertEqual(report.skipped, 1)
    XCTAssertEqual(report.entries.map(\.name), ["Projekt"])
    XCTAssertEqual(report.bytes, report.entries.first?.bytes)
    XCTAssertGreaterThan(report.bytes, 0)
    XCTAssertEqual(m.explorer?.path, "/fixture")
    XCTAssertFalse(m.recording)
    XCTAssertTrue(m.history.isEmpty)
    XCTAssertTrue(m.snapshots.isEmpty)
  }

  @MainActor func testRevocationCancelsPendingResult() async throws {
    let m = try monitor()
    try write(drive)
    m.access.set(.enabled, for: .icloud)
    m.scan(.cloud, roots: [drive])
    XCTAssertEqual(m.running, .cloud)
    m.access.set(.skipped, for: .icloud)
    m.scopeChanged()
    try await finish(m)
    XCTAssertNil(m.cloudReport)
    XCTAssertNil(m.cloudMeasuredAt)
    XCTAssertNil(m.cloudError)
    XCTAssertEqual(m.access.states[.icloud], .skipped)
  }

  @MainActor func testFailureAndCancellationPreserveEarlierReadingUntilAccessIsRevoked()
    async throws
  {
    let m = try monitor()
    m.access.set(.enabled, for: .icloud)
    try write(drive)
    m.scan(.cloud, roots: [drive])
    try await finish(m)
    let measured = try XCTUnwrap(m.cloudMeasuredAt)
    m.scan(.cloud, roots: [drive])
    m.cancel()
    try await finish(m)
    XCTAssertNotNil(m.cloudError)
    XCTAssertEqual(m.cloudMeasuredAt, measured)
    try FileManager.default.removeItem(atPath: drive)
    m.scan(.cloud, roots: [drive])
    try await finish(m)
    XCTAssertNotNil(m.cloudError)
    XCTAssertEqual(m.cloudMeasuredAt, measured)
    XCTAssertEqual(m.cloudReport?.files, 1)
    m.access.set(.denied, for: .icloud)
    m.scopeChanged()
    XCTAssertNil(m.cloudReport)
    XCTAssertNil(m.cloudMeasuredAt)
    XCTAssertNil(m.cloudError)
  }
}
