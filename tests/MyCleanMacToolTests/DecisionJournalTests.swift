import XCTest

@testable import MyCleanMacTool

final class DecisionJournalTests: XCTestCase {
  private let home: URL = {
    let path = realpath(FileManager.default.temporaryDirectory.path, nil)!
    defer { free(path) }
    return URL(fileURLWithPath: String(cString: path))
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
  }()
  private var directory: URL { home.appendingPathComponent("ai-decisions", isDirectory: true) }
  private var storage: URL { directory.appendingPathComponent("decisions.json") }

  override func setUpWithError() throws {
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: false)
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: home)
  }

  @MainActor private func start(
    _ journal: DecisionJournal, id: UUID = UUID(), category: CleanupCategory = .pip,
    reviewer: CleanupReviewer = .claude, restore: Bool = false
  ) throws -> UUID {
    let request = CleanupReviewRequest(
      restoring: restore, count: 3, bytes: 42, largest: 21, interrupted: false, category: category)
    try journal.begin(id: id, reviewer: reviewer, category: category, request: request)
    return id
  }

  @MainActor func testPersistentPlanAndResultContainOnlyBoundedMetadata() async throws {
    let journal = DecisionJournal(directory: directory)
    XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    let moved = try start(journal)
    try journal.update(id: moved, state: .approved)
    try journal.update(id: moved, state: .executing)
    try journal.update(id: moved, state: .completed(bytes: 42, change: -28))
    let restored = try start(journal, category: .yarn, reviewer: .codex, restore: true)
    try journal.update(id: restored, state: .approved)
    try journal.update(id: restored, state: .executing)
    try journal.update(id: restored, state: .completed(bytes: 40, change: nil))
    let reopened = DecisionJournal(directory: directory)
    XCTAssertNil(reopened.error)
    XCTAssertEqual(reopened.entries, journal.entries)
    XCTAssertEqual(reopened.entries.map(\.id), [restored, moved])
    XCTAssertEqual(reopened.entries.map(\.reviewer), [.codex, .claude])
    XCTAssertEqual(reopened.entries.map(\.category), [.yarn, .pip])
    XCTAssertEqual(reopened.entries.map(\.restoring), [true, false])
    XCTAssertEqual(reopened.entries.map(\.bytes), [42, 42])
    XCTAssertEqual(reopened.entries.first?.state, .completed(bytes: 40, change: nil))
    XCTAssertEqual(reopened.entries.last?.state, .completed(bytes: 42, change: -28))
    let data = try Data(contentsOf: storage)
    let top = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    let entries = try XCTUnwrap(top["entries"] as? [[String: Any]])
    for entry in entries {
      XCTAssertEqual(
        Set(entry.keys),
        [
          "id", "date", "provider", "category", "restoring", "count", "bytes", "largest",
          "interrupted", "state",
        ])
    }
    let mode = try FileManager.default.attributesOfItem(atPath: storage.path)[.posixPermissions]
    XCTAssertEqual(mode as? Int, 0o600)
  }

  @MainActor func testRestartReportsUnfinishedWorkWithoutResumingIt() async throws {
    let journal = DecisionJournal(directory: directory)
    let waiting = try start(journal)
    let approved = try start(journal)
    try journal.update(id: approved, state: .approved)
    let executing = try start(journal)
    try journal.update(id: executing, state: .approved)
    try journal.update(id: executing, state: .executing)
    XCTAssertThrowsError(try journal.clear())
    let reopened = DecisionJournal(directory: directory)
    XCTAssertEqual(reopened.entries.map(\.state), [.uncertain, .abandoned, .cancelled])
    XCTAssertThrowsError(try reopened.update(id: waiting, state: .approved))
    XCTAssertThrowsError(try reopened.update(id: approved, state: .executing))
    XCTAssertThrowsError(
      try reopened.update(id: executing, state: .completed(bytes: 42, change: 0)))
  }

  @MainActor func testRefusalFailureAndCancellationCannotBecomeApproval() async throws {
    let journal = DecisionJournal(directory: directory)
    for result in [
      DecisionState.failed, .cancelled, .blocked(.risk), .blocked(.invalid), .blocked(.uncertain),
    ] {
      let id = try start(journal)
      XCTAssertThrowsError(try start(journal, id: id))
      XCTAssertThrowsError(try journal.update(id: id, state: .executing))
      try journal.update(id: id, state: result)
      XCTAssertThrowsError(try journal.update(id: id, state: .approved))
      XCTAssertThrowsError(try journal.update(id: id, state: .executing))
    }
    XCTAssertThrowsError(try start(journal, reviewer: .off))
    XCTAssertEqual(DecisionJournal(directory: directory).entries, journal.entries)
  }

  @MainActor func testLateOutcomeCannotOverwriteFailureOrClaimTooManyBytes() async throws {
    let journal = DecisionJournal(directory: nil)
    let id = try start(journal)
    try journal.update(id: id, state: .approved)
    XCTAssertThrowsError(try journal.update(id: id, state: .completed(bytes: 42, change: 3)))
    try journal.update(id: id, state: .executing)
    XCTAssertThrowsError(try journal.update(id: id, state: .completed(bytes: 43, change: 3)))
    try journal.update(id: id, state: .executionFailed)
    XCTAssertThrowsError(try journal.update(id: id, state: .completed(bytes: 42, change: 3)))
    XCTAssertEqual(journal.entries.first?.state, .executionFailed)
  }

  @MainActor func testClearKeepsRestoreManifestAndOlderWriterCannotRecreateDecisions() async throws
  {
    let journal = DecisionJournal(directory: directory)
    try journal.update(id: start(journal), state: .blocked(.risk))
    let stale = DecisionJournal(directory: directory)
    let manifest = directory.appendingPathComponent("restore.json")
    let bytes = Data("untouched".utf8)
    try bytes.write(to: manifest)
    try journal.clear()
    XCTAssertThrowsError(try start(stale))
    XCTAssertNotNil(stale.error)
    let current = DecisionJournal(directory: directory)
    XCTAssertNil(current.error)
    XCTAssertTrue(current.entries.isEmpty)
    XCTAssertEqual(try Data(contentsOf: manifest), bytes)
  }

  @MainActor func testJournalCapsHistoryAndPreservesCurrentReview() async throws {
    let journal = DecisionJournal(directory: nil)
    let waiting = try start(journal)
    let oldest = try start(journal)
    try journal.update(id: oldest, state: .failed)
    for _ in 0..<DecisionJournal.limit {
      try journal.update(id: start(journal), state: .cancelled)
    }
    XCTAssertEqual(journal.entries.count, DecisionJournal.limit)
    XCTAssertEqual(journal.entries.last?.id, waiting)
    XCTAssertFalse(journal.entries.contains { $0.id == oldest })
  }

  @MainActor func testCorruptOrNewerJournalIsNotSilentlyOverwritten() async throws {
    let journal = DecisionJournal(directory: directory)
    _ = try start(journal)
    var json = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(contentsOf: storage)) as? [String: Any])
    json["version"] = 999
    for data in [Data("bad".utf8), try JSONSerialization.data(withJSONObject: json)] {
      try data.write(to: storage)
      let reopened = DecisionJournal(directory: directory)
      XCTAssertNotNil(reopened.error)
      XCTAssertTrue(reopened.entries.isEmpty)
      XCTAssertThrowsError(try start(reopened))
      XCTAssertEqual(try Data(contentsOf: storage), data)
    }
  }

  @MainActor func testSymlinkToAnotherJournalCannotBeReadOrReplaced() async throws {
    let other = home.appendingPathComponent("elsewhere", isDirectory: true)
    let target = DecisionJournal(directory: other)
    try target.update(id: start(target), state: .failed)
    let source = other.appendingPathComponent(storage.lastPathComponent)
    let before = try Data(contentsOf: source)
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: false,
      attributes: [.posixPermissions: 0o700])
    try FileManager.default.createSymbolicLink(at: storage, withDestinationURL: source)
    let journal = DecisionJournal(directory: directory)
    XCTAssertNotNil(journal.error)
    XCTAssertThrowsError(try start(journal))
    XCTAssertTrue(journal.entries.isEmpty)
    XCTAssertEqual(try Data(contentsOf: source), before)
    XCTAssertEqual(
      try FileManager.default.destinationOfSymbolicLink(atPath: storage.path), source.path)
  }
}
