import SQLite3
import XCTest

@testable import MyCleanMacTool

final class AdvisorArchiveTests: XCTestCase {
  private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)
  private var url: URL { directory.appendingPathComponent("test.sqlite") }
  private let scope = Data(repeating: 42, count: 32).base64EncodedString()

  override func setUpWithError() throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: directory)
  }

  private func review(_ time: Double, answer: String? = nil, failure: String? = nil)
    -> AdvisorAnalysis
  {
    AdvisorAnalysis(
      time: time, scope: scope, report: "Zajętość dysku 75%.", answer: answer, failure: failure)
  }

  func testOrderPaginationAndRequestsArrivingBetweenPages() throws {
    let store = try History(url: url)
    for n in 1...55 { try store.saveAnalysis(review(Double(n), answer: "Ocena")) }
    let first = try store.analyses()
    XCTAssertEqual(first.map(\.time), (6...55).reversed().map(Double.init))
    try store.saveAnalysis(review(56))
    let next = try store.analyses(before: first.last?.time, limit: 3)
    XCTAssertEqual(next.map(\.id), [5, 4, 3])
    XCTAssertEqual(try store.analyses(before: next.last?.time).map(\.id), [2, 1])
    XCTAssertTrue(try store.analyses(before: 1).isEmpty)
    XCTAssertTrue(try store.analyses(limit: -1).isEmpty)
    XCTAssertTrue(try store.analyses(limit: 0).isEmpty)
  }

  func testDuplicateDetectionLooksBeyondFirstPageAndIgnoresOtherKinds() throws {
    do {
      let store = try History(url: url)
      try store.save(42, kind: "disk", time: 1.25)
      try store.saveAnalysis(review(1.5, answer: "Ocena"))
      for time in 2...54 { try store.saveAnalysis(review(Double(time))) }
    }
    let reopened = try History(url: url)
    XCTAssertFalse(try reopened.analyses().contains(where: { $0.time == 1.5 }))
    XCTAssertTrue(try reopened.hasAnalysis(at: 1.5))
    XCTAssertTrue(try reopened.hasAnalysis(at: 54))
    XCTAssertFalse(try reopened.hasAnalysis(at: 1.25))
    XCTAssertFalse(try reopened.hasAnalysis(at: 1.5.nextUp))
    try reopened.clearAnalyses()
    XCTAssertFalse(try reopened.hasAnalysis(at: 1.5))
  }

  func testPendingQueueIsOldestFirstAndReplacedByAnswersOrFailures() throws {
    do {
      let store = try History(url: url)
      for time in [2.5, 5, 2, 1, 3] { try store.saveAnalysis(review(time)) }
      XCTAssertEqual(try store.pendingAnalyses().map(\.time), [1, 2, 2.5, 3, 5])
      try store.saveAnalysis(review(3, failure: "Brak połączenia."))
      try store.saveAnalysis(review(2, answer: "Sprawdź projekty.\n[[projekty]]"))
      try store.saveAnalysis(review(1, answer: "Brak zmian.\n[[ustawienia]]"))
    }
    let reopened = try History(url: url)
    XCTAssertEqual(try reopened.pendingAnalyses(), [review(2.5), review(5)])
    let records = try reopened.analyses()
    XCTAssertEqual(records.map(\.time), [5, 3, 2.5, 2, 1])
    XCTAssertEqual(records[1].failure, "Brak połączenia.")
    XCTAssertNil(records[1].reply)
    XCTAssertEqual(records[3].reply?.page, .development)
    XCTAssertEqual(records[3].reply?.text, "Sprawdź projekty.")
    XCTAssertNil(records[4].reply?.page)
  }

  func testExistingDatabaseAndBothClearOperations() throws {
    // Match the exact pre-archive schema. Insert a sample before opening with the current client.
    var database: OpaquePointer?
    XCTAssertEqual(sqlite3_open(url.path, &database), SQLITE_OK)
    let create = """
      CREATE TABLE records(kind TEXT, t REAL, data BLOB, PRIMARY KEY(kind,t));
      INSERT INTO records VALUES('disk', 1, CAST('{"time":1,"disk":"demo","total":100,"free":25}' AS BLOB));
      """
    XCTAssertEqual(sqlite3_exec(database, create, nil, nil, nil), SQLITE_OK)
    XCTAssertEqual(sqlite3_close(database), SQLITE_OK)

    let store = try History(url: url)
    XCTAssertTrue(try store.pendingAnalyses().isEmpty)
    XCTAssertNil(try store.analysisConsent())
    try store.setAnalysisConsent(scope)
    try store.saveAnalysis(review(1))
    try store.clearAnalyses()
    XCTAssertTrue(try store.analyses().isEmpty)
    XCTAssertNil(try store.analysisConsent())
    XCTAssertEqual(try store.load(Sample.self, kind: "disk", since: 0, limit: 10).first?.free, 25)

    try store.saveAnalysis(review(1, answer: "Ocena"))
    try store.setAnalysisConsent(scope)
    try store.clear()
    XCTAssertTrue(try store.analyses().isEmpty)
    XCTAssertNil(try store.analysisConsent())
    XCTAssertTrue(try store.load(Sample.self, kind: "disk", since: 0, limit: 10).isEmpty)
  }

  func testArchiveAndConsentSurvivePruningAndRestart() throws {
    do {
      let store = try History(url: url)
      try store.saveAnalysis(review(1, answer: "Wynik"))
      try store.saveAnalysis(review(2))
      try store.save(42, kind: "disk", time: 1)
      try store.save(42, kind: "folders", time: 2)
      try store.setAnalysisConsent(scope)
    }
    let reopened = try History(url: url)
    try reopened.prune()
    for kind in ["disk", "folders"] {
      XCTAssertTrue(try reopened.load(Int.self, kind: kind, since: 0, limit: 10).isEmpty)
    }
    XCTAssertEqual(try reopened.analyses(), [review(2), review(1, answer: "Wynik")])
    XCTAssertEqual(try reopened.analysisConsent(), scope)
    let replacement = Data(repeating: 90, count: 32).base64EncodedString()
    try reopened.setAnalysisConsent(replacement)
    XCTAssertEqual(try reopened.analysisConsent(), replacement)
    try reopened.setAnalysisConsent(nil)
    XCTAssertNil(try reopened.analysisConsent())
    XCTAssertEqual(try reopened.analyses().count, 2)
  }

  func testInvalidScopeAndAmbiguousRecordsAreRejected() throws {
    let store = try History(url: url)
    for invalid in ["/fixture/secret", "", Data(repeating: 42, count: 31).base64EncodedString()] {
      XCTAssertThrowsError(try store.setAnalysisConsent(invalid))
      XCTAssertThrowsError(
        try store.saveAnalysis(
          AdvisorAnalysis(time: 1, scope: invalid, report: "", answer: nil, failure: nil)))
    }
    XCTAssertThrowsError(try store.saveAnalysis(review(1, answer: "Ocena", failure: "Błąd")))
    XCTAssertThrowsError(try store.saveAnalysis(review(.nan)))
    XCTAssertTrue(try store.analyses().isEmpty)
    XCTAssertNil(try store.analysisConsent())
    try store.save("/fixture", kind: "advisorConsent", time: 0)
    XCTAssertNil(try store.analysisConsent())
  }
}
