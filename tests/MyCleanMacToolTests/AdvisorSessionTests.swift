import XCTest

@testable import MyCleanMacTool

final class AdvisorSessionTests: XCTestCase {
  @MainActor private func monitor() -> Monitor {
    let name = UUID().uuidString
    let prefs = UserDefaults(suiteName: name)!
    addTeardownBlock { prefs.removePersistentDomain(forName: name) }
    let model = Monitor(previewPreferences: prefs, home: "/fixture")
    model.paths = ["/fixture/private"]
    scan(model, 1)
    return model
  }

  @MainActor private func scan(_ model: Monitor, _ n: Double) {
    let sample = Sample(time: n, disk: "private", total: 100, free: 21, important: 42)
    let report = Report(
      path: model.paths[0], volume: "private", bytes: 42, entries: [],
      scopeKey: model.access.scope.key, recovery: [])
    model.snapshots.append(Snapshot(sample: sample, reports: [report]))
  }

  @MainActor private func finish(_ session: AdvisorSession) async throws {
    for _ in 0..<200 where session.busy { try await Task.sleep(for: .milliseconds(5)) }
    XCTAssertFalse(session.busy)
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
    let review = try XCTUnwrap(session.history.last)
    XCTAssertTrue(review.automatic)
    XCTAssertFalse(review.reply.text.contains(question))
    XCTAssertFalse(review.reply.text.contains("private"))
    session.clear()
    XCTAssertTrue(session.history.isEmpty)
    XCTAssertFalse(session.watching)
  }

  @MainActor func testOnlyNewScansAfterConsentAndAtMostThree() async throws {
    let model = monitor()
    let session = AdvisorSession { _ in "Analiza" }
    session.scanned(model)
    XCTAssertFalse(session.busy)
    session.startWatching(model)
    session.scanned(model)
    XCTAssertFalse(session.busy)
    for n in 2...6 {
      scan(model, Double(n))
      session.scanned(model)
      try await finish(session)
      session.scanned(model)
      XCTAssertFalse(session.busy)
    }
    XCTAssertEqual(session.history.count, 3)
    XCTAssertFalse(session.watching)
  }

  @MainActor func testExpiryAndChangedFolderBlockSending() async {
    let model = monitor()
    let session = AdvisorSession { _ in
      XCTFail("No consent")
      return ""
    }
    let start = ContinuousClock.now
    session.startWatching(model, now: start)
    scan(model, 2)
    session.scanned(model, now: start.advanced(by: .seconds(1800)))
    XCTAssertFalse(session.watching)
    session.startWatching(model)
    model.paths = ["/fixture/new"]
    scan(model, 3)
    session.scanned(model)
    XCTAssertFalse(session.watching)
    XCTAssertFalse(session.busy)
  }

  @MainActor func testPauseCancelsLastAutomaticRequestAndIgnoresLateAnswer() async throws {
    let model = monitor()
    let session = AdvisorSession { _ in "Wynik" }
    session.startWatching(model)
    for n in 2...3 {
      scan(model, Double(n))
      session.scanned(model)
      try await finish(session)
    }
    scan(model, 4)
    session.scanned(model)
    XCTAssertTrue(session.busy)
    session.pauseWatching()
    XCTAssertFalse(session.busy)
    try await Task.sleep(for: .milliseconds(20))
    XCTAssertEqual(session.history.count, 2)
  }

  @MainActor func testClearingLocalHistoryRevokesWatchConsent() async {
    let model = monitor()
    model.live = model.snapshots.last?.sample
    let session = AdvisorSession { _ in
      XCTFail("No consent")
      return ""
    }
    session.startWatching(model)
    model.clear()
    scan(model, 2)
    session.scanned(model)
    XCTAssertFalse(session.watching)
    XCTAssertFalse(session.busy)
  }

  @MainActor func testFailureStopsAutomaticRequests() async throws {
    let model = monitor()
    let session = AdvisorSession { _ in throw AdvisorClient.Failure.timeout }
    session.startWatching(model)
    scan(model, 2)
    session.scanned(model)
    try await finish(session)
    XCTAssertFalse(session.watching)
    XCTAssertNotNil(session.notice)
    XCTAssertTrue(session.history.isEmpty)
  }
}
