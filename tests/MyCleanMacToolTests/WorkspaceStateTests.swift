import XCTest

@testable import MyCleanMacTool

final class WorkspaceStateTests: XCTestCase {
  func testSwingSelectionFollowsTimeRangeThroughRerankingAndFallsBackIfMissing() {
    func sample(_ time: Double) -> Sample {
      Sample(time: time, disk: "home", total: 100, free: Int64(time), important: nil)
    }
    let a = DiskSwing(start: sample(1), end: sample(2), before: nil, after: nil)
    let b = DiskSwing(start: sample(2), end: sample(3), before: nil, after: nil)
    let state = WorkspaceState()
    state.selectSwing(b.id, hours: 24)
    state.selectSwing(a.id, hours: 72)
    XCTAssertEqual(state.selection(in: [a, b], hours: 24), 1)
    XCTAssertEqual(state.selection(in: [b, a], hours: 24), 0)
    XCTAssertEqual(state.selection(in: [b, a], hours: 72), 1)
    XCTAssertEqual(state.selection(in: [a], hours: 24), 0)
    XCTAssertNil(state.selection(in: [], hours: 24))
  }

  func testFolderStateIsLocalToVolumePathAndSession() {
    let state = WorkspaceState()
    let a = Report(path: "/fixture/photo", volume: "one")
    let b = Report(path: "/fixture/photo", volume: "two")
    let child = Report(path: "/fixture/photo/trip", volume: "one")
    state[folder: a].query = "trip"
    state[folder: a].selected = child.path
    state[folder: b].query = "work"
    state[folder: child].query = "sea"
    var updated = a
    updated.volume = "ONE"
    updated.bytes = 400
    XCTAssertEqual(state[folder: updated].query, "trip")
    XCTAssertEqual(state[folder: updated].selected, child.path)
    XCTAssertEqual(state[folder: child].query, "sea")
    XCTAssertEqual(state[folder: b].query, "work")
    XCTAssertNil(state[folder: b].selected)
    XCTAssertEqual(WorkspaceState()[folder: a], .init())
  }

  func testRememberOnlyTheLatestValidReportPerVolume() {
    let state = WorkspaceState()
    let first = Report(path: "/fixture/photos", volume: "one")
    let second = Report(path: "/fixture/docs", volume: "ONE")
    let home = Report(path: "/fixture/mac", volume: "home")
    state.remember(first)
    state.remember(home)
    state.remember(second)
    state.remember(Report(path: "/fixture/missing", volume: "one", rootStatus: .missing))
    XCTAssertEqual(state.recall(volume: "one")?.path, second.path)
    XCTAssertEqual(state.recall(volume: "HOME")?.path, home.path)
    XCTAssertNil(state.recall(volume: nil))
    XCTAssertNil(state.recall(volume: "other"))
    state.forget(volume: "home")
    XCTAssertNil(state.recall(volume: "home"))
    XCTAssertEqual(state.recall(volume: "ONE")?.path, second.path)
  }

  func testBrowserCannotReuseAReportFromAnotherVolume() {
    let state = WorkspaceState()
    let external = Report(path: "/fixture/photos", volume: "EXT")
    let home = Report(path: "/fixture/mac", volume: "HOME")
    XCTAssertNil(state.visibleReport(external, external: nil, home: "home"))
    XCTAssertNil(state.visibleReport(external, external: "other", home: "home"))
    XCTAssertNil(state.visibleReport(home, external: "ext", home: "home"))
    XCTAssertNotNil(state.visibleReport(external, external: "ext", home: "home"))
    XCTAssertNotNil(state.visibleReport(home, external: nil, home: "home"))
    let unknown = Report(path: "/fixture/mac", volume: "", rootStatus: .denied)
    state.remember(unknown)
    state[folder: unknown].query = "secret"
    XCTAssertFalse(unknown.hasMeasurement)
    XCTAssertNil(state.recall(volume: ""))
    XCTAssertEqual(state[folder: unknown].query, "")
    XCTAssertNil(state.visibleReport(unknown, external: "", home: "home"))
    XCTAssertEqual(state.visibleReport(unknown, external: nil, home: "home")?.rootStatus, .denied)
  }

  func testSameVolumeRemountedElsewhereCannotReuseStalePath() {
    let workspace = WorkspaceState()
    let volume = ExternalVolume(
      id: "EXT", name: "Disk", url: URL(fileURLWithPath: "/Volumes/Disk", isDirectory: true))
    let old = Report(path: "/Volumes/Disk 1/photos", volume: "EXT")
    let new = Report(path: "/Volumes/Disk/photos", volume: "EXT")
    XCTAssertNil(workspace.visibleReport(old, external: "ext", home: "home", mount: volume))
    XCTAssertNotNil(workspace.visibleReport(new, external: "ext", home: "home", mount: volume))
  }

  func testStartupSelectionSurvivesReorderingAndMissingItemsCannotBeSelected() {
    func item(_ label: String) -> StartupItem {
      StartupItem(
        id: "/fixture/" + label, label: label, scope: "test", executable: nil,
        trigger: "test", suggestedName: label)
    }
    let a = item("job1")
    let b = item("job2")
    let state = WorkspaceState()
    state.startupQuery = "job"
    state.startupID = b.id
    XCTAssertEqual(state.visibleStartupID(in: [a, b]), b.id)
    XCTAssertEqual(state.visibleStartupID(in: [b, a]), b.id)
    XCTAssertEqual(state.visibleStartupID(in: [a]), a.id)
    XCTAssertNil(state.visibleStartupID(in: []))
    XCTAssertEqual(state.startupQuery, "job")
    XCTAssertEqual(WorkspaceState().startupQuery, "")
    XCTAssertNil(WorkspaceState().startupID)
  }
}
