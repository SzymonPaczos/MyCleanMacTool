import XCTest

@testable import MyCleanMacTool

final class AdvisorReportTests: XCTestCase {
  private let suite = UUID().uuidString
  private let secret = "PRIVATE-NAME"
  private let gb: Int64 = 1_000_000_000

  override func tearDown() {
    UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
  }

  @MainActor private func monitor() -> Monitor {
    let model = Monitor(previewPreferences: UserDefaults(suiteName: suite)!, home: "/fixture")
    model.paths = ["/fixture/" + secret]
    return model
  }

  private func sample(_ time: Double = 100, free: Int64 = 21) -> Sample {
    Sample(time: time, disk: secret, total: 100 * gb, free: free * gb, important: 42 * gb)
  }

  private func report() -> Report {
    let entry = Entry(path: "/fixture/" + secret, bytes: gb, files: 1)
    return Report(
      path: entry.path, volume: secret, bytes: 11 * gb, entries: [entry], scopeKey: "",
      recovery: [
        RecoveryGroup(title: secret, detail: secret, bytes: 5 * gb),
        RecoveryGroup(title: "Pamięć podręczna npm", detail: secret, bytes: gb, largest: [entry]),
        RecoveryGroup(title: "Pliki kompilacji Swift", detail: secret, bytes: 2 * gb),
      ])
  }

  @MainActor func testOnlyNumericSummariesAndKnownCategoryLabelsLeaveTheModel() {
    let model = monitor()
    model.snapshots = [Snapshot(sample: sample(), reports: [report()])]
    model.lastError = secret
    model.progress = secret
    model.message = secret
    model.storageError = secret
    let result = AdvisorReport(model: model)
    XCTAssertEqual(result.completedScan, 100)
    XCTAssertFalse(result.text.contains(secret))
    XCTAssertFalse(result.summary.contains(secret))
    XCTAssertTrue(result.text.contains("wolne 21,0 GB z 100,0 GB, zajęte 79,0%"))
    XCTAssertTrue(result.text.contains("8,0 GB do odzyskania"))
    XCTAssertTrue(
      result.text.contains("Pliki kompilacji Swift · 2,0 GB\nPamięć podręczna npm · 1,0 GB"))
    XCTAssertTrue(result.text.contains("ponad godzinę"))
    XCTAssertTrue(result.text.contains("nie usuwa plików"))
    XCTAssertEqual(result, AdvisorReport(model: model))
  }

  @MainActor func testMissingAndDeniedAreDifferentFromZero() {
    let model = monitor()
    XCTAssertTrue(AdvisorReport(model: model).text.contains("Brak pomiaru dysku"))
    let denied = Report.unreadable(
      model.paths[0], scope: model.access.scope, status: .denied, reason: secret)
    model.snapshots = [Snapshot(sample: sample(), reports: [denied])]
    let missing = AdvisorReport(model: model)
    XCTAssertNil(missing.completedScan)
    XCTAssertTrue(missing.text.contains("Odmowa dostępu"))
    XCTAssertTrue(missing.text.contains("Brak danych o miejscu do odzyskania"))
    XCTAssertFalse(missing.text.contains(secret))
    var empty = report()
    empty.recovery = []
    model.snapshots.append(Snapshot(sample: sample(200), reports: [empty]))
    let zero = AdvisorReport(model: model)
    XCTAssertEqual(zero.completedScan, 200)
    XCTAssertTrue(zero.summary.contains("0 B do odzyskania"))
    XCTAssertFalse(zero.text.contains("zmieniła się"))
  }

  @MainActor func testInProgressAndFailedAttemptsKeepLastScanWithoutTriggeringAnotherReview() {
    let model = monitor()
    model.snapshots = [Snapshot(sample: sample(), reports: [report()])]
    model.running = .browse
    model.scanForRecovery()  // Busy, no actual scan.
    model.running = nil
    let failed = AdvisorReport(model: model)
    XCTAssertEqual(failed.completedScan, 100)
    XCTAssertTrue(failed.summary.contains("Poprzedni"))
    XCTAssertTrue(failed.text.contains("nie dała nowego wyniku"))
    model.running = .watch
    model.live = sample(300, free: 8)
    let scanning = AdvisorReport(model: model)
    XCTAssertEqual(scanning.completedScan, 100)
    XCTAssertTrue(scanning.text.contains("wolne 8,0 GB"))
    XCTAssertTrue(scanning.summary.contains("Poprzedni"))
    model.paths = []
    XCTAssertNil(AdvisorReport(model: model).completedScan)
  }

  @MainActor func testChangedPermissionsOrVolumeInvalidateStoredScan() {
    let model = monitor()
    model.snapshots = [Snapshot(sample: sample(), reports: [report()])]
    model.live = Sample(time: 300, disk: "other", total: 100 * gb, free: 33 * gb, important: nil)
    let changedDisk = AdvisorReport(model: model)
    XCTAssertNil(changedDisk.completedScan)
    XCTAssertTrue(changedDisk.text.contains("wolne 33,0 GB"))
    XCTAssertFalse(changedDisk.text.contains("npm"))
    model.live = sample()
    model.access.set(.enabled, for: .downloads)
    let changedScope = AdvisorReport(model: model)
    XCTAssertNil(changedScope.completedScan)
    XCTAssertFalse(changedScope.text.contains("npm"))
  }

  @MainActor func testChangesAreWithheldForIncompleteScans() {
    let model = monitor()
    let first = Snapshot(sample: sample(), reports: [report()])
    var second = report()
    second.bytes += 3 * gb
    model.snapshots = [first, Snapshot(sample: sample(200, free: 22), reports: [second])]
    let complete = AdvisorReport(model: model)
    XCTAssertTrue(complete.text.contains("−1,0 GB"))
    XCTAssertTrue(complete.text.contains("+3,0 GB"))
    second.skipped = 1
    second.errors = [secret]
    model.snapshots = [first, Snapshot(sample: sample(200, free: 22), reports: [second])]
    let partial = AdvisorReport(model: model)
    XCTAssertFalse(partial.text.contains(secret))
    XCTAssertTrue(partial.text.contains("Pominięte pozycje w skanie · 1"))
    XCTAssertTrue(partial.summary.contains("częściowy"))
    XCTAssertTrue(partial.text.contains("Brak dwóch porównywalnych skanów"))
    XCTAssertFalse(partial.text.contains("+3,0 GB"))
  }
}
