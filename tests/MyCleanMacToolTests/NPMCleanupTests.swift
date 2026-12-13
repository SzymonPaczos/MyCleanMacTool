import CryptoKit
import XCTest

@testable import MyCleanMacTool

final class NPMCleanupTests: XCTestCase {
  private let suite = UUID().uuidString
  private let home: URL = {
    let dir = realpath(FileManager.default.temporaryDirectory.path, nil)!
    defer { free(dir) }
    return URL(fileURLWithPath: String(cString: dir)).appendingPathComponent(UUID().uuidString)
  }()
  private var trash: URL { home.appendingPathComponent("simulated", isDirectory: true) }

  override func setUpWithError() throws {
    try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
    for count in [5, 17, 45] {
      let content = Data(repeating: 3, count: count)
      let hash = SHA512.hash(data: content).map { String(format: "%02x", $0) }.joined()
      let root = home.appendingPathComponent(".npm/_cacache/content-v2/sha512")
        .appendingPathComponent(String(hash.prefix(2)))
        .appendingPathComponent(String(hash.dropFirst(2).prefix(2)))
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      try content.write(to: root.appendingPathComponent(String(hash.dropFirst(4))))
    }
  }

  override func tearDownWithError() throws {
    UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
    try FileManager.default.removeItem(at: home)
  }

  @MainActor private func monitor(
    measure: @escaping @Sendable () throws -> Sample = {
      Sample(time: 1, disk: "fixture", total: 100, free: 20, important: nil)
    }
  ) -> Monitor {
    let manager = NPMTrash(
      home: home, directory: home.appendingPathComponent("journal"), trashRoot: trash,
      transport: { [trash] source in
        let destination = trash.appendingPathComponent(source.lastPathComponent, isDirectory: true)
        try FileManager.default.moveItem(at: source, to: destination)
        return destination
      })
    let cleanup = NPMCleanup(home: home, trash: manager, measure: measure)
    let model = Monitor(
      previewPreferences: UserDefaults(suiteName: suite)!, home: home.path, cleanup: cleanup)
    model.paths = [home.path]
    model.cleanupSheet = .files
    return model
  }

  @MainActor private func waitForResult(_ model: Monitor) async throws {
    for _ in 0..<600 where model.cleanup.busy {
      try await Task.sleep(for: .milliseconds(5))
    }
    XCTAssertFalse(model.cleanup.busy)
  }

  @MainActor func testPreviewOnlyThenMoveSelectedFilesAndRestoreFromNewSession() async throws {
    let model = monitor()
    let cleanup = model.cleanup
    cleanup.prepare(model, historyOnly: false)
    try await waitForResult(model)
    let items = cleanup.files
    XCTAssertEqual(items.map(\.bytes), [45, 17, 5])
    XCTAssertTrue(cleanup.receipts.isEmpty)
    XCTAssertEqual(try NPMCache.inventory(home: home), items)
    let selection = NPMSelection(items)
    XCTAssertEqual(selection.count, 0)
    selection.set(1, to: true)
    cleanup.move(selection.selected, model: model)
    model.scanForRecovery()
    XCTAssertFalse(model.recoveryScanning)
    XCTAssertNil(model.running)
    try await waitForResult(model)
    XCTAssertNil(cleanup.error)
    XCTAssertEqual(cleanup.outcome?.bytes, 17)
    XCTAssertEqual(cleanup.outcome?.change, 0)
    XCTAssertEqual(try NPMCache.inventory(home: home).map(\.bytes), [45, 5])
    let next = monitor()
    next.cleanupSheet = .history
    next.cleanup.prepare(next, historyOnly: true)
    try await waitForResult(next)
    let record = try XCTUnwrap(next.cleanup.receipts.first)
    XCTAssertTrue(record.inTrash)
    next.cleanup.restore(record, model: next)
    try await waitForResult(next)
    XCTAssertEqual(next.cleanup.outcome?.bytes, 17)
    XCTAssertEqual(next.cleanup.outcome?.restored, true)
    XCTAssertEqual(try NPMCache.inventory(home: home).map(\.digest), items.map(\.digest))
    XCTAssertFalse(try XCTUnwrap(next.cleanup.receipts.first).canRestore)
  }

  @MainActor func testScopeChangeOutsideSelectionAndMissingPlanBlockMovement() async throws {
    let model = monitor()
    let items = try NPMCache.inventory(home: home)
    let cleanup = model.cleanup
    cleanup.move(items, model: model)
    XCTAssertNotNil(cleanup.error)
    model.paths = [home.path + "/.npm/_cacache/content-v2/sha512/aa"]
    cleanup.prepare(model, historyOnly: false)
    try await waitForResult(model)
    XCTAssertFalse(cleanup.allowed)
    XCTAssertTrue(cleanup.files.isEmpty)
    model.paths = [home.path + "/.npm"]
    cleanup.prepare(model, historyOnly: false)
    try await waitForResult(model)
    XCTAssertEqual(cleanup.files, items)
    cleanup.move([], model: model)
    XCTAssertNotNil(cleanup.error)
    cleanup.move(items + items, model: model)
    XCTAssertNotNil(cleanup.error)
    model.paths = [home.path]
    cleanup.move(items, model: model)
    XCTAssertNotNil(cleanup.error)
    XCTAssertEqual(try NPMCache.inventory(home: home), items)
  }

  @MainActor func testNoMeasurementAndChangedVolumeBlockAction() async throws {
    for missing in [true, false] {
      let model = monitor {
        if missing { throw Problem("Brak pomiaru") }
        return Sample(time: 2, disk: "other", total: 100, free: 37, important: nil)
      }
      model.live = Sample(time: 1, disk: "fixture", total: 100, free: 20, important: nil)
      let cleanup = model.cleanup
      cleanup.prepare(model, historyOnly: false)
      try await waitForResult(model)
      cleanup.move(cleanup.files, model: model)
      try await waitForResult(model)
      XCTAssertNotNil(cleanup.error)
      XCTAssertTrue(cleanup.receipts.isEmpty)
      XCTAssertEqual(try NPMCache.inventory(home: home).count, 3)
    }
  }

  func testBalanceDoesNotInferFreedSpaceFromSelectedBytes() {
    func sample(_ free: Int64, _ disk: String = "fixture") -> Sample {
      Sample(time: 1, disk: disk, total: 100, free: free, important: nil)
    }
    let before = sample(35)
    XCTAssertEqual(CleanupOutcome.balance(before: before, after: sample(22)), -13)
    XCTAssertEqual(CleanupOutcome.balance(before: before, after: sample(39)), 4)
    XCTAssertNil(CleanupOutcome.balance(before: before, after: sample(35, "other")))
    XCTAssertNil(CleanupOutcome.balance(before: before, after: nil))
    XCTAssertNil(CleanupOutcome.balance(before: before, after: sample(101)))
  }
}
