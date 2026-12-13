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
    journal: DecisionJournal? = nil,
    sendReview: NPMCleanup.SendReview? = nil,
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
    let cleanup = NPMCleanup(
      home: home, trash: manager, journal: journal, sendReview: sendReview, measure: measure)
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
      let model = monitor(measure: {
        if missing { throw Problem("Brak pomiaru") }
        return Sample(time: 2, disk: "other", total: 100, free: 37, important: nil)
      })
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

  @MainActor private func reviewModel(
    _ reviewer: CleanupReviewer = .codex, send: @escaping NPMCleanup.SendReview
  ) async throws -> Monitor {
    let model = monitor(sendReview: send)
    model.cleanupSheet = nil
    model.setCleanupReviewer(reviewer)
    model.cleanupSheet = .files
    model.cleanup.prepare(model, historyOnly: false)
    try await waitForResult(model)
    return model
  }

  @MainActor private func waitForReview(_ cleanup: NPMCleanup) async throws {
    for _ in 0..<600 where cleanup.reviewStatus == .waiting {
      try await Task.sleep(for: .milliseconds(5))
    }
    XCTAssertNotEqual(cleanup.reviewStatus, .waiting)
  }

  @MainActor func testDeveloperModePersistsAndCannotBeDisabledInPanel() async throws {
    XCTAssertEqual(monitor().cleanupReviewer, .off)
    let model = try await reviewModel(.claude) { _, _ in
      XCTFail("No background review")
      return "ALLOW CACHE"
    }
    model.setCleanupReviewer(.off)
    XCTAssertEqual(model.cleanupReviewer, .claude)
    let next = monitor()
    XCTAssertEqual(next.cleanupReviewer, .claude)
    next.cleanupSheet = nil
    next.setCleanupReviewer(.off)
    XCTAssertEqual(monitor().cleanupReviewer, .off)
  }

  @MainActor func testSeparateExplicitReviewForEachDirectionAndConfirmation() async throws {
    let model = try await reviewModel(.claude) { reviewer, prompt in
      XCTAssertEqual(reviewer, .claude)
      XCTAssertFalse(prompt.contains("/"))
      return prompt.contains("ALLOW RESTORE") ? "ALLOW RESTORE" : "ALLOW CACHE"
    }
    let cleanup = model.cleanup
    let selected = Array(cleanup.files.prefix(1))
    cleanup.move(selected, model: model)
    XCTAssertNotNil(cleanup.error)
    XCTAssertTrue(cleanup.receipts.isEmpty)
    cleanup.askForReview(.move(selected), model: model)
    try await waitForReview(cleanup)
    guard case .accepted = cleanup.reviewStatus else { return XCTFail("Expected approval") }
    XCTAssertEqual(try NPMCache.inventory(home: home).count, 3)
    cleanup.move(selected, model: model)
    try await waitForResult(model)
    let receipt = try XCTUnwrap(cleanup.receipts.first)
    XCTAssertEqual(cleanup.reviewStatus, .idle)
    cleanup.restore(receipt, model: model)
    XCTAssertNotNil(cleanup.error)
    XCTAssertFalse(cleanup.busy)
    cleanup.askForReview(.restore(receipt), model: model)
    try await waitForReview(cleanup)
    guard case .accepted = cleanup.reviewStatus else { return XCTFail("Expected approval") }
    XCTAssertEqual(try NPMCache.inventory(home: home).count, 2)
    cleanup.restore(receipt, model: model)
    try await waitForResult(model)
    XCTAssertEqual(try NPMCache.inventory(home: home).count, 3)
    XCTAssertEqual(cleanup.reviewStatus, .idle)
    XCTAssertEqual(cleanup.journal.entries.map(\.restoring), [true, false])
    XCTAssertEqual(
      cleanup.journal.entries.map(\.state),
      [.completed(bytes: 45, change: 0), .completed(bytes: 45, change: 0)])
    try cleanup.journal.clear()
    XCTAssertEqual(cleanup.receipts.count, 1)
  }

  @MainActor func testApprovalIsBoundToFilesEvenWithIdenticalAggregates() async throws {
    let data = Data(repeating: 4, count: 45)
    let sha = SHA512.hash(data: data).map { String(format: "%02x", $0) }.joined()
    let dir = home.appendingPathComponent(".npm/_cacache/content-v2/sha512")
      .appendingPathComponent(String(sha.prefix(2)))
      .appendingPathComponent(String(sha.dropFirst(2).prefix(2)))
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    try data.write(to: dir.appendingPathComponent(String(sha.dropFirst(4))))
    let model = try await reviewModel { provider, prompt in
      XCTAssertEqual(provider, .codex)
      XCTAssertFalse(prompt.contains(sha))
      return "ALLOW CACHE"
    }
    let c = model.cleanup
    let a = [c.files[0]]
    let b = [c.files[1]]
    XCTAssertEqual(NPMOperation.move(a).request, NPMOperation.move(b).request)
    c.askForReview(.move(a), model: model)
    try await waitForReview(c)
    c.move(b, model: model)
    XCTAssertFalse(c.busy)
    XCTAssertNotNil(c.error)
    c.move(a, model: model)
    XCTAssertFalse(c.busy)
    XCTAssertEqual(try NPMCache.inventory(home: home), c.files)
  }

  @MainActor func testBlockFailureMalformedAndWrongDirectionNeverStartMovement() async throws {
    for answer in ["BLOCK RISK", "ALLOW RESTORE", "ALLOW CACHE\nBLOCK RISK", ""] {
      let model = try await reviewModel { _, _ in
        if answer.isEmpty { throw AdvisorClient.Failure.timeout }
        return answer
      }
      let c = model.cleanup
      c.askForReview(.move(c.files), model: model)
      try await waitForReview(c)
      switch c.reviewStatus {
      case .blocked, .failed: break
      default: XCTFail("Expected a veto or failure")
      }
      XCTAssertEqual(
        c.journal.entries.first?.state, answer == "BLOCK RISK" ? .blocked(.risk) : .failed)
      c.move(c.files, model: model)
      XCTAssertNotNil(c.error)
      XCTAssertFalse(c.busy)
      XCTAssertEqual(try NPMCache.inventory(home: home), c.files)
    }
  }

  @MainActor func testLateReplyAfterCancellationCannotAuthorizeOperation() async throws {
    let started = expectation(description: "started")
    let finished = expectation(description: "finished")
    let model = try await reviewModel { _, _ in
      started.fulfill()
      try? await Task.sleep(for: .seconds(5))
      finished.fulfill()
      return "ALLOW CACHE"
    }
    let c = model.cleanup
    c.askForReview(.move(c.files), model: model)
    await fulfillment(of: [started], timeout: 1)
    c.discardReview()
    await fulfillment(of: [finished], timeout: 1)
    await Task.yield()
    XCTAssertEqual(c.journal.entries.first?.state, .cancelled)
    XCTAssertEqual(c.reviewStatus, .idle)
    c.move(c.files, model: model)
    XCTAssertFalse(c.busy)
    XCTAssertEqual(try NPMCache.inventory(home: home), c.files)
  }

  @MainActor func testPositiveReviewDoesNotBypassLocalRevalidation() async throws {
    let model = try await reviewModel { _, _ in "ALLOW CACHE" }
    let c = model.cleanup
    let items = c.files
    c.askForReview(.move(items), model: model)
    try await waitForReview(c)
    let file = home.appendingPathComponent(items[0].relativePath)
    let edited = Data("changed".utf8)
    try edited.write(to: file)
    c.move(items, model: model)
    try await waitForResult(model)
    XCTAssertNotNil(c.error)
    XCTAssertEqual(c.journal.entries.first?.state, .executionFailed)
    XCTAssertEqual(try Data(contentsOf: file), edited)
    XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: trash.path).isEmpty)
  }

  @MainActor func testRetryAfterTimeoutRequiresConfirmationAndRefreshVoidsApproval() async throws {
    actor Responder {
      var called = false
      func respond() throws -> String {
        if called { return "ALLOW CACHE" }
        called = true
        throw AdvisorClient.Failure.timeout
      }
    }
    let responder = Responder()
    let model = try await reviewModel { _, _ in try await responder.respond() }
    let c = model.cleanup
    c.askForReview(.move(c.files), model: model)
    try await waitForReview(c)
    guard case .failed = c.reviewStatus else { return XCTFail("Expected failure") }
    c.askForReview(.move(c.files), model: model)
    try await waitForReview(c)
    guard case .accepted = c.reviewStatus else { return XCTFail("Expected fresh approval") }
    XCTAssertTrue(c.receipts.isEmpty)
    XCTAssertEqual(c.journal.entries.map(\.state), [.approved, .failed])
    c.prepare(model, historyOnly: false)
    try await waitForResult(model)
    XCTAssertEqual(c.reviewStatus, .idle)
    c.move(c.files, model: model)
    XCTAssertFalse(c.busy)
    XCTAssertEqual(try NPMCache.inventory(home: home).count, 3)
  }

  @MainActor func testChangingCategoryInvalidatesReviewAndEnforcesLibraryAccess() async throws {
    let model = try await reviewModel { _, _ in "ALLOW CACHE" }
    let cleanup = model.cleanup
    let original = cleanup.files
    cleanup.askForReview(.move(original), model: model)
    try await waitForReview(cleanup)
    XCTAssertEqual(cleanup.journal.entries.first?.state, .approved)
    cleanup.prepare(model, historyOnly: false, category: .pip)
    try await waitForResult(model)
    XCTAssertFalse(cleanup.allowed)
    XCTAssertNotNil(cleanup.error)
    XCTAssertEqual(cleanup.journal.entries.first?.state, .abandoned)
    model.access.set(.enabled, for: .caches)
    cleanup.prepare(model, historyOnly: false, category: .pip)
    try await waitForResult(model)
    XCTAssertTrue(cleanup.allowed)
    XCTAssertNil(cleanup.error)
    cleanup.move(original, model: model)
    XCTAssertFalse(cleanup.busy)
    XCTAssertNotNil(cleanup.error)
    XCTAssertEqual(try NPMCache.inventory(home: home), original)
    model.paths = [home.path + "/.npm"]
    cleanup.prepare(model, historyOnly: false, category: .yarn)
    try await waitForResult(model)
    XCTAssertFalse(cleanup.allowed)
    XCTAssertTrue(cleanup.files.isEmpty)
  }

  @MainActor func testJournalWriteFailureBlocksSubmissionOrExecution() async throws {
    let directory = home.appendingPathComponent("ai-decisions")
    let journal = DecisionJournal(directory: directory)
    let model = monitor(journal: journal, sendReview: { _, _ in "ALLOW CACHE" })
    model.cleanupSheet = nil
    model.setCleanupReviewer(.codex)
    model.openCleanup(.npm)
    let cleanup = model.cleanup
    cleanup.prepare(model, historyOnly: false)
    try await waitForResult(model)
    cleanup.askForReview(.move(cleanup.files), model: model)
    try await waitForReview(cleanup)
    XCTAssertEqual(journal.entries.first?.state, .approved)
    let url = directory.appendingPathComponent("decisions.json")
    try Data("invalid".utf8).write(to: url)
    cleanup.move(cleanup.files, model: model)
    XCTAssertFalse(cleanup.busy)
    XCTAssertNotNil(cleanup.error)
    XCTAssertTrue(cleanup.receipts.isEmpty)
    cleanup.askForReview(.move(cleanup.files), model: model)
    guard case .failed = cleanup.reviewStatus else { return XCTFail("Unlogged approval") }
    XCTAssertEqual(try NPMCache.inventory(home: home).count, 3)
  }

  @MainActor func testCategoryIsVisibleInPromptWithoutPaths() {
    for category in CleanupCategory.allCases {
      XCTAssertEqual(CleanupCategory.matching(category.recoveryTitle), category)
      let dir = home.path + "/" + category.root.joined(separator: "/")
      XCTAssertTrue(NPMCleanup.coversCache(home: home.path, paths: [dir], category: category))
      XCTAssertFalse(
        NPMCleanup.coversCache(home: home.path, paths: [dir + "-other"], category: category))
      for restore in [true, false] {
        let prompt = CleanupReviewRequest(
          restoring: restore, count: 2, bytes: 15, largest: 10, interrupted: false,
          category: category
        ).prompt
        XCTAssertTrue(prompt.contains(category.title))
        XCTAssertFalse(prompt.contains("/"))
      }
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
