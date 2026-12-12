import XCTest

@testable import MyCleanMacTool

final class AccessGuideTests: XCTestCase {
  func testFourteenFoldersAppearExactlyOnceAndNavigationStopsAtEnds() {
    let order = AccessGuide.order
    XCTAssertEqual(order.count, 14)
    XCTAssertEqual(Set(order), Set(Area.allCases))
    XCTAssertEqual(order.first, .downloads)
    XCTAssertNil(AccessGuide.neighbor(.downloads, offset: -1))
    XCTAssertNil(AccessGuide.neighbor(.trash, offset: 1))
    for (i, area) in order.enumerated() {
      XCTAssertEqual(AccessGuide.step(area), i + 1)
      if i > 0 {
        XCTAssertEqual(AccessGuide.neighbor(area, offset: -1), order[i - 1])
        XCTAssertEqual(AccessGuide.neighbor(order[i - 1], offset: 1), area)
      }
    }
  }

  func testProgressCountsDecisionsAndCompletedAttemptsOnly() {
    XCTAssertEqual(AccessGuide.resolved([:]), 0)
    let states: [Area: ReadStatus] = [
      .desktop: .enabled, .downloads: .denied, .cloud: .unavailable, .library: .skipped,
      .pictures: .unknown, .documents: .reading, .music: .missing,
    ]
    XCTAssertEqual(AccessGuide.resolved(states), 5)
  }

  func testPreviousGuideStepRemainsOnSameFolder() {
    XCTAssertEqual(AccessGuide.previousChoice(7), .docker)
    XCTAssertEqual(AccessGuide.previousChoice(14), .library)
    XCTAssertEqual(AccessGuide.previousChoice(-1), .downloads)
    XCTAssertEqual(AccessGuide.previousChoice(55), .downloads)
  }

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
