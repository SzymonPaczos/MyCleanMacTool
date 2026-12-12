import XCTest

@testable import MyCleanMacTool

final class AutoCareUXTests: XCTestCase {
  private let sample = Sample(time: 1, disk: "local", total: 1024, free: 500, important: nil)
  private let root = Report(path: "/fixture", volume: "local", recovery: [])

  private func notice(_ reports: [Report]) throws -> CareNotice? {
    let snapshot = Snapshot(sample: sample, reports: reports)
    return CareNotice.coverage(of: snapshot, estimate: try XCTUnwrap(snapshot.recovery))
  }

  func testEmptySuccessIsNotAWarningOrAnUnreadableScan() throws {
    XCTAssertNil(try notice([root]))
    let denied = Report(path: "/closed", volume: "", rootStatus: .denied)
    XCTAssertNil(Snapshot(sample: sample, reports: [denied]).recovery)
    XCTAssertEqual(try notice([root, denied])?.destination, .access)
  }

  func testExcludedAreaIsNotReportedAsAnAccessDenial() throws {
    var report = root
    report.skipped = 2
    report.excluded = [Area.downloads.rawValue, Area.desktop.rawValue]
    let issue = try XCTUnwrap(notice([report]))
    XCTAssertEqual(issue.destination, .access)
    XCTAssertTrue(issue.message.contains("Pobrane"))
    XCTAssertTrue(issue.message.contains("+1"))
    report.recordFailure(.denied, area: .caches)
    let denied = try XCTUnwrap(notice([report]))
    XCTAssertEqual(denied.destination, .access)
    XCTAssertTrue(denied.message.contains("Brak dostępu"))
  }

  func testOtherDisksOverlappingRootsAndMissingFoldersLeadToSettings() throws {
    let nested = Report(path: "/System/Volumes/Data/fixture/a", volume: "local", recovery: [])
    let external = Report(path: "/external", volume: "other", recovery: [])
    let missing = Report(path: "/removed", volume: "", rootStatus: .missing)
    for report in [nested, external, missing] {
      XCTAssertEqual(try notice([report, root])?.destination, .settings)
    }
    XCTAssertNil(try notice([root, Report(path: "/fixture2", volume: "local", recovery: [])]))
  }

  func testUnknownSkipsDoNotExposeLogsOrPromptForAccess() throws {
    var report = root
    report.skipped = 4
    report.errors = ["diagnostic /fixture/hidden"]
    let issue = try XCTUnwrap(notice([report]))
    XCTAssertNil(issue.destination)
    XCTAssertTrue(issue.message.contains("4"))
    XCTAssertFalse(issue.message.contains("fixture"))
  }

  func testRecoveryAdviceFollowsFoldersAcrossGroupSorting() {
    let groups = [("Swift", "Kompilacja", Int64(120)), ("npm", "Pobieranie", Int64(300))].map {
      RecoveryGroup(
        title: $0.0, detail: $0.1, bytes: $0.2, count: 1,
        largest: [Entry(path: "/fixture/" + $0.0, bytes: $0.2, files: 1)])
    }
    let rows = AutoCareDetails(groups: groups).rows
    XCTAssertEqual(rows.map(\.category), ["npm", "Swift"])
    XCTAssertEqual(rows.map(\.detail), ["Pobieranie", "Kompilacja"])
  }

  func testFocusTargetSurvivesReorderingButNotRemoval() {
    let source = CareSelection(category: "npm")
    let all = CareSelection(category: nil)
    XCTAssertTrue(source.isAvailable(in: ["Swift", "npm"]))
    XCTAssertTrue(source.isAvailable(in: ["npm", "Swift"]))
    XCTAssertFalse(source.isAvailable(in: ["Swift"]))
    XCTAssertTrue(all.isAvailable(in: ["Swift"]))
    XCTAssertFalse(all.isAvailable(in: []))
  }
}
