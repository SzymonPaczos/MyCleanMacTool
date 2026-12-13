import SwiftUI
import XCTest

@testable import MyCleanMacTool

final class PlacesTests: XCTestCase {
  func testMacTabsAndJobDestinations() {
    XCTAssertEqual(Places.macPages, [.usage, .folders, .development, .startup])
    XCTAssertEqual(Places.macSection(.monitor), .usage)
    XCTAssertEqual(Places.macSection(.diagnostics), .usage)
    for page in [Page.cloud, .external, .archive, .overview, .access, .settings] {
      XCTAssertNil(Places.macSection(page))
    }
    XCTAssertEqual(Places.destination(for: .watch), .overview)
    XCTAssertEqual(Places.destination(for: .browse), .folders)
    XCTAssertEqual(Places.destination(for: .archive), .archive)
    XCTAssertEqual(Places.destination(for: .cloud), .cloud)
    XCTAssertEqual(Places.label(for: .cloud), "Skan iCloud Drive")
  }

  func testNeverMatchesByVolumeNameOrOldPath() {
    let path = URL(fileURLWithPath: "/fixture/Dysk", isDirectory: true)
    let first = ExternalVolume(id: "ABC", name: "Dysk", url: path)
    let other = ExternalVolume(id: "XYZ", name: "Dysk", url: path)
    XCTAssertEqual(Places.matching("abc", among: [first]), first)
    XCTAssertNil(Places.matching(first.id, among: [other]))
    XCTAssertNil(Places.matching(nil, among: [first]))
  }

  @MainActor func testBothSidebarsAndAttachedOrDisconnectedDriveAtMinimumSize() throws {
    let suite = UUID().uuidString
    let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { prefs.removePersistentDomain(forName: suite) }
    let disk = ExternalVolume(
      id: "external", name: String(repeating: "Wakacje i rodzina ", count: 8),
      url: URL(fileURLWithPath: "/fixture/Archiwum", isDirectory: true))
    let fixture = WorkspaceFixture(prefs, populated: true)
    for places in [true, false] {
      prefs.set(places, forKey: "placesSidebar")
      for connected in [true, false] {
        for page in [Page.external, .archive, .folders, .cloud, .usage, .overview] {
          autoreleasepool {
            let view = Shell(
              page: page, selectedVolume: disk,
              driveFixtures: connected ? [disk] : [], startupFixture: fixture.catalog
            )
            .environmentObject(fixture.model).defaultAppStorage(prefs)
            let host = NSHostingController(rootView: view)
            let size = host.sizeThatFits(in: CGSize(width: 1050, height: 660))
            XCTAssertLessThanOrEqual(size.width, 1051, "\(page)")
            XCTAssertLessThanOrEqual(size.height, 661, "\(page)")
            XCTAssertNil(host.view.window)
          }
        }
      }
    }
    XCTAssertNil(fixture.model.running)
    XCTAssertNil(fixture.model.cloudReport)
    XCTAssertNil(fixture.model.access.checking)
  }
}
