import XCTest

@testable import MyCleanMacTool

final class AdvisorSessionTests: XCTestCase {
  @MainActor private func monitor(_ advisor: AdvisorSession? = nil) -> Monitor {
    let name = UUID().uuidString
    let prefs = UserDefaults(suiteName: name)!
    addTeardownBlock { prefs.removePersistentDomain(forName: name) }
    let model = Monitor(previewPreferences: prefs, home: "/fixture", advisor: advisor)
    model.paths = ["/fixture/private"]
    scan(model, 1)
    return model
  }

  @MainActor private func scan(_ model: Monitor, _ n: Double) {
    let sample = Sample(time: n, disk: "private", total: 100, free: 20 + Int64(n), important: 42)
    let report = Report(
      path: model.paths[0], volume: "private", bytes: 42, entries: [],
      scopeKey: model.access.scope.key, recovery: [])
    model.snapshots.append(Snapshot(sample: sample, reports: [report]))
  }

  @MainActor private func finish(_ session: AdvisorSession) async throws {
    for _ in 0..<200 where session.busy || session.analyzing {
      try await Task.sleep(for: .milliseconds(5))
    }
    XCTAssertFalse(session.busy || session.analyzing)
  }

  func testOnlyExactNavigationMarkersOfferButtons() {
    XCTAssertEqual(AdvisorReply("Sprawdź wykres.\n[[dysk]]").page, .usage)
    XCTAssertEqual(AdvisorReply("Projekty\n[[projekty]]").text, "Projekty")
    for value in [
      "[[auto]]", "Tekst\n[[dysk]];open", "Tekst\n[[ustawienia]]", "Tekst\n[[dysk]]\ncmd",
    ] {
      XCTAssertNil(AdvisorReply(value).page)
    }
  }

  @MainActor func testManualPreviewMatchesInputAndWatchOmitsConversation() async throws {
    let model = monitor()
    let report = AdvisorReport(model: model)
    let session = AdvisorSession { $0 }
    let question = "MÓJ SEKRET"
    session.draft = question
    let preview = session.prompt(question, report: report)
    session.ask(question, report: report)
    try await finish(session)
    XCTAssertEqual(session.history.last?.reply.text, preview)
    XCTAssertTrue(session.draft.isEmpty)
    XCTAssertTrue(session.prompt("a teraz?", report: report).contains(question))
    session.startWatching(model)
    scan(model, 2)
    session.scanned(model)
    try await finish(session)
    let review = try XCTUnwrap(session.analyses.first)
    XCTAssertEqual(session.history.count, 1)
    XCTAssertFalse(try XCTUnwrap(review.answer).contains(question))
    XCTAssertFalse(review.report.contains("private"))
    session.clearChat()
    XCTAssertTrue(session.history.isEmpty)
    XCTAssertTrue(session.watching)
    XCTAssertEqual(session.analyses.count, 2)
  }

  private func store() throws -> History {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    addTeardownBlock { try FileManager.default.removeItem(at: dir) }
    return try History(url: dir.appendingPathComponent("history.sqlite"))
  }

  @MainActor func testEveryScanExactlyOnceEvenWhenBusyAndBeyondThree() async throws {
    let model = monitor()
    let session = AdvisorSession { $0 + "\n[[dysk]]" }
    session.scanned(model)
    XCTAssertTrue(session.analyses.isEmpty)
    session.startWatching(model)
    for n in 2...16 {
      scan(model, Double(n))
      session.scanned(model)
      session.scanned(model)
    }
    XCTAssertTrue(session.analyzing)
    try await finish(session)
    XCTAssertEqual(session.analyses.map(\.time), (1...16).map(Double.init).reversed())
    for item in session.analyses {
      XCTAssertTrue(item.report.contains("wolne \(20 + Int(item.time)) B"))
      XCTAssertEqual(item.reply?.page, .usage)
    }
    XCTAssertTrue(session.watching)
  }

  @MainActor func testRestartRestoresHistoryAndConsentWithoutReplayingCompletedScan() async throws {
    let db = try store()
    let model = monitor()
    let first = AdvisorSession { _ in "Wynik\n[[projekty]]" }
    first.restore(model, store: db)
    first.startWatching(model)
    try await finish(first)
    let session = AdvisorSession { _ in "Nowy" }
    session.restore(model, store: db)
    XCTAssertTrue(session.watching)
    XCTAssertEqual(session.analyses.first?.reply?.page, .development)
    session.scanned(model)
    XCTAssertFalse(session.analyzing)
    scan(model, 2)
    session.scanned(model)
    try await finish(session)
    XCTAssertEqual(try db.analyses().map(\.answer), ["Nowy", "Wynik\n[[projekty]]"])
    session.pauseWatching()
    let stopped = AdvisorSession { _ in
      XCTFail()
      return ""
    }
    stopped.restore(model, store: db)
    XCTAssertFalse(stopped.watching)
    XCTAssertEqual(stopped.analyses.count, 2)
  }

  @MainActor func testInterruptedWorkResumesOnlyForMatchingScope() async throws {
    let db = try store()
    let model = monitor()
    let digest = AdvisorScope(model).digest
    try db.setAnalysisConsent(digest)
    for n in 1...2 {
      let record = AdvisorAnalysis(
        time: Double(n), scope: digest, report: "raport \(n)", answer: nil, failure: nil)
      try db.saveAnalysis(record)
    }
    let session = AdvisorSession { prompt in prompt.contains("raport 1") ? "Pierwszy" : "Drugi" }
    session.restore(model, store: db)
    try await finish(session)
    XCTAssertEqual(try db.analyses().map(\.answer), ["Drugi", "Pierwszy"])
    try db.saveAnalysis(
      AdvisorAnalysis(time: 3, scope: digest, report: "stary", answer: nil, failure: nil))
    model.paths = ["/elsewhere"]
    let changed = AdvisorSession { _ in
      XCTFail()
      return ""
    }
    changed.restore(model, store: db)
    XCTAssertFalse(changed.watching)
    XCTAssertNil(try db.analysisConsent())
    XCTAssertNotNil(changed.analyses.first?.failure)
    XCTAssertTrue(try db.pendingAnalyses().isEmpty)
  }

  @MainActor func testScopeChangeAndClearingRejectLateReplies() async throws {
    let db = try store()
    let session = AdvisorSession { _ in
      try? await Task.sleep(for: .milliseconds(25))
      return "Spóźniona odpowiedź"
    }
    let model = monitor(session)
    session.restore(model, store: db)
    session.startWatching(model)
    await Task.yield()
    model.paths = ["/fixture/new"]
    scan(model, 2)
    session.scanned(model)
    XCTAssertFalse(session.watching)
    XCTAssertNotNil(session.analyses.first?.failure)
    session.startWatching(model)
    await Task.yield()
    model.clear()
    try await Task.sleep(for: .milliseconds(50))
    XCTAssertTrue(session.analyses.isEmpty)
    XCTAssertFalse(session.watching)
    XCTAssertTrue(try db.analyses().isEmpty)
    XCTAssertNil(try db.analysisConsent())
  }

  @MainActor func testFailureAndManualRetryDoNotBlockNextScan() async throws {
    actor Responses {
      var index = 0
      func respond() throws -> String {
        index += 1
        if index == 1 { throw AdvisorClient.Failure.timeout }
        return "OK"
      }
    }
    let replies = Responses()
    let session = AdvisorSession { _ in try await replies.respond() }
    let model = monitor()
    session.startWatching(model)
    scan(model, 2)
    session.scanned(model)
    try await finish(session)
    XCTAssertTrue(session.watching)
    let failed = try XCTUnwrap(session.analyses.last)
    XCTAssertNotNil(failed.failure)
    XCTAssertEqual(session.analyses.first?.answer, "OK")
    session.retry(failed, model: model)
    try await finish(session)
    XCTAssertEqual(session.analyses.map(\.answer), ["OK", "OK"])
    XCTAssertFalse(session.canRetry(failed, model: model))
  }

  @MainActor func testActualMonitorDeliversScanWithoutWindowAndNeverForCancelledJob() async throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try Data("fixture".utf8).write(to: dir.appendingPathComponent("my-private-filename"))
    let session = AdvisorSession { text in
      XCTAssertFalse(text.contains("my-private-filename"))
      XCTAssertFalse(text.contains(dir.path))
      return "Ocena"
    }
    let model = monitor(session)
    model.paths = [dir.path]
    model.snapshots = []
    model.live = try Sample.measure()
    session.startWatching(model)
    for cancel in [true, false] {
      model.scan(.watch, roots: model.paths, automatic: true)
      if cancel { model.cancel() }
      for _ in 0..<400 where model.running != nil { try await Task.sleep(for: .milliseconds(5)) }
      XCTAssertNil(model.running)
      try await finish(session)
      XCTAssertEqual(session.analyses.count, cancel ? 0 : 1)
    }
    XCTAssertEqual(session.analyses.first?.answer, "Ocena")
    XCTAssertFalse(model.showAdvisor)
  }

  @MainActor func testOldRecordOutsideFirstPageIsNotSentAgain() async throws {
    let db = try store()
    let model = monitor()
    let scope = AdvisorScope(model).digest
    for i in 1...55 {
      try db.saveAnalysis(
        AdvisorAnalysis(time: Double(i), scope: scope, report: "Skan", answer: "OK", failure: nil))
    }
    let session = AdvisorSession { _ in
      XCTFail("Already reviewed")
      return ""
    }
    session.restore(model, store: db)
    session.startWatching(model)
    XCTAssertFalse(session.analyzing)
    XCTAssertEqual(session.analyses.count, 50)
    XCTAssertTrue(session.hasMore)
    session.loadMore()
    XCTAssertEqual(session.analyses.count, 55)
    XCTAssertFalse(session.hasMore)
    session.clearAnalyses()
    XCTAssertTrue(try db.analyses().isEmpty)
    XCTAssertNil(try db.analysisConsent())
  }
}
