import SwiftUI
import XCTest

@testable import MyCleanMacTool

final class CareStageTests: XCTestCase {
  func testAutomaticScansOnlyTakeOverEmptyResults() {
    XCTAssertEqual(CareStage(watching: false, requested: false, hasResult: false), .start)
    XCTAssertEqual(CareStage(watching: true, requested: false, hasResult: false), .scanning)
    XCTAssertEqual(CareStage(watching: true, requested: false, hasResult: true), .result)
    XCTAssertEqual(CareStage(watching: true, requested: true, hasResult: true), .scanning)
    XCTAssertEqual(CareStage(watching: true, requested: true, hasResult: false), .scanning)
    XCTAssertEqual(CareStage(watching: false, requested: false, hasResult: true), .result)
  }

  func testEveryDestinationIsReachableExactlyOnceWithAutoCareFirst() {
    let pages = Page.sections.flatMap(\.pages)
    XCTAssertEqual(pages.first, .overview)
    XCTAssertEqual(pages.count, Page.allCases.count)
    XCTAssertEqual(Set(pages), Set(Page.allCases))
  }

  @MainActor func testScanFitsWithoutScrollingAndWithReducedMotion() {
    let previous = RecoveryEstimate(bytes: 24_000_000_000, groups: [], partial: true)
    for scheme in [ColorScheme.light, .dark] {
      for reduced in [false, true] {
        for stopping in [false, true] {
          let screen = CareScanView(
            folder: String(repeating: "Długi katalog 🧪", count: 6), background: false,
            previous: previous, stopping: stopping, cancel: {}, reduceMotion: reduced
          )
          .environment(\.colorScheme, scheme)
          let host = NSHostingController(rootView: screen)
          let size = host.sizeThatFits(in: CGSize(width: 825, height: 607))
          XCTAssertLessThanOrEqual(size.width, 825)
          XCTAssertLessThanOrEqual(size.height, 607)
          XCTAssertGreaterThan(size.height, 300)
          XCTAssertNil(host.view.window)
        }
      }
    }
  }
}
