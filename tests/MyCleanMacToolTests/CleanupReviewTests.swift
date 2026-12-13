import XCTest

@testable import MyCleanMacTool

final class CleanupReviewTests: XCTestCase {
  private let move = CleanupReviewRequest(
    restoring: false, count: 7, bytes: 530, largest: 139, interrupted: false)
  private let restore = CleanupReviewRequest(
    restoring: true, count: 7, bytes: 530, largest: 139, interrupted: false)

  func testReviewerSettingsUseStableKeys() {
    XCTAssertEqual(CleanupReviewer.allCases.map(\.id), ["off", "codex", "claude"])
    XCTAssertTrue(CleanupReviewer.allCases.allSatisfy { !$0.title.isEmpty })
  }

  func testPromptContainsOnlyAggregateNumbersAndFixedText() {
    for request in [move, restore] {
      let text = request.prompt
      XCTAssertLessThan(text.utf8.count, 2048)
      XCTAssertTrue(text.contains("— 7."))
      XCTAssertTrue(text.contains("530 B"))
      XCTAssertTrue(text.contains("139 B"))
      XCTAssertTrue(text.contains("— nie."))
      XCTAssertTrue(text.contains("potwierdzenie użytkownika"))
      XCTAssertFalse(text.contains("/"))
      XCTAssertFalse(text.contains("~"))
      XCTAssertFalse(text.contains("_cacache"))
      XCTAssertFalse(text.contains(".npm"))
      XCTAssertFalse(text.contains(where: { $0 == "@" }))
      XCTAssertFalse(text.contains(request.restoring ? "ALLOW CACHE" : "ALLOW RESTORE"))
    }
    XCTAssertTrue(move.prompt.contains("internetu"))
    XCTAssertTrue(move.prompt.contains("bez jego opróżniania"))
    XCTAssertTrue(restore.prompt.contains("bez nadpisania"))
  }

  func testEveryOfferedCodeHasALocalizedExplanationAndMatchesTheOperation() throws {
    for request in [move, restore] {
      let approval = request.restoring ? "ALLOW RESTORE" : "ALLOW CACHE"
      let wrong = request.restoring ? "ALLOW CACHE" : "ALLOW RESTORE"
      XCTAssertThrowsError(try request.verdict(from: wrong))
      for code in [approval, "BLOCK RISK", "BLOCK INVALID", "BLOCK UNCERTAIN"] {
        XCTAssertTrue(request.prompt.contains(code))
        let explanation: String
        switch try request.verdict(from: code) {
        case .allow(let message):
          XCTAssertEqual(code, approval)
          explanation = message
        case .block(let message):
          XCTAssertNotEqual(code, approval)
          explanation = message
        }
        XCTAssertFalse(explanation.contains(code))
        XCTAssertTrue((1...100).contains(explanation.count))
      }
    }
  }

  func testAmbiguityProseControlsAndLookalikesAreRejected() {
    let responses = [
      "", "ALLOW", "allow cache", "ALLOW  CACHE", " ALLOW CACHE", "ALLOW CACHE.",
      "ALLOW RESTORE now", "BLOCK UNKNOWN", "ALLOW CACHE BLOCK RISK", "ALLOW CACHE\nBLOCK RISK",
      "BLOCK RISK\nALLOW CACHE", "ALLOW CACHE\nALLOW CACHE", "ALLOW CACHE\r", "ALLOW\tCACHE",
      "ALLOW CACHE\0", "ALLOW\u{a0}CACHE", "ALLOW\u{200B} CACHE", "ALLOW CACHE\u{202e}",
      "BLOC\u{212a} RISK", "\u{0410}LLOW CACHE", "**ALLOW CACHE**", "ALLOW CACHE; echo",
      "{\"decision\":\"ALLOW CACHE\"}", String(repeating: "A", count: 8192),
    ]
    for text in responses {
      XCTAssertThrowsError(try CleanupVerdict.parse(text))
    }
  }

  func testInvalidSizesAndInterruptedMovesCannotBeApproved() {
    for (count, bytes, largest, interrupted) in [
      (0, 0, 0, false), (-1, 5, 1, false), (1, -1, 1, false), (1, 1, 0, false),
      (1, 1, 2, false), (2, 10, 4, false), (3, 5, 4, false), (3, 6, 4, true),
    ] {
      let request = CleanupReviewRequest(
        restoring: false, count: count, bytes: Int64(bytes), largest: Int64(largest),
        interrupted: interrupted)
      XCTAssertThrowsError(try request.verdict(from: "ALLOW CACHE"))
    }
    let large = CleanupReviewRequest(
      restoring: false, count: 2, bytes: .max, largest: .max - 1, interrupted: false)
    XCTAssertNoThrow(try large.verdict(from: "ALLOW CACHE"))
  }

  func testInterruptedRestoreCanReconcileZeroOrFewerRemainingBytes() throws {
    for bytes: Int64 in [0, 12, 150] {
      let request = CleanupReviewRequest(
        restoring: true, count: 7, bytes: bytes, largest: 139, interrupted: true)
      XCTAssertTrue(request.prompt.contains("pozostaje \(bytes) B"))
      XCTAssertTrue(request.prompt.contains("— tak."))
      XCTAssertTrue(request.prompt.contains("pierwotnej partii"))
      XCTAssertNoThrow(try request.verdict(from: "ALLOW RESTORE"))
    }
  }
}
