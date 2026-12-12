import XCTest

@testable import MyCleanMacTool

final class AccessGuideTests: XCTestCase {
  func testSettingsReturnIsConsumedOnceForRequestedFolder() {
    var retry = AccessRetry.waiting(.downloads)
    retry.activated(bundleID: "com.apple.systempreferences", isSelf: false)
    retry.activated(bundleID: "example.MyCleanMacTool", isSelf: true)
    XCTAssertEqual(retry.consume(visible: true), .downloads)
    XCTAssertNil(retry.consume(visible: true))
  }

  func testReturningToDifferentScreenDiscardsRequest() {
    var retry = AccessRetry.waiting(.desktop)
    retry.activated(bundleID: "com.apple.systempreferences", isSelf: false)
    XCTAssertNil(retry.consume(visible: false))
    XCTAssertNil(retry.consume(visible: true))
  }

  func testSettingsWithoutRequestOrLaunchFailureCannotTriggerRetry() {
    var retry = AccessRetry.idle
    retry.activated(bundleID: "com.apple.systempreferences", isSelf: false)
    XCTAssertNil(retry.consume(visible: true))
    retry = .waiting(.documents)
    XCTAssertNil(retry.consume(visible: true))
  }

  func testSwitchingViaAnotherAppCancelsRetry() {
    var retry = AccessRetry.waiting(.pictures)
    retry.activated(bundleID: "com.apple.systempreferences", isSelf: false)
    retry.activated(bundleID: "com.apple.finder", isSelf: false)
    retry.activated(bundleID: "com.apple.systempreferences", isSelf: false)
    XCTAssertNil(retry.consume(visible: true))
  }

  func testLateUnrelatedSettingsVisitCannotTriggerOldRequest() {
    let deadline = Date(timeIntervalSince1970: 100)
    var retry = AccessRetry.waiting(.downloads, launchBy: deadline)
    retry.activated(
      bundleID: "com.apple.systempreferences", isSelf: false, now: deadline.addingTimeInterval(1))
    XCTAssertNil(retry.consume(visible: true))
  }
}
