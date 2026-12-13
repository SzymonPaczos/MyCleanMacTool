import CoreText
import SwiftUI
import XCTest

@testable import MyCleanMacTool

final class LayoutTests: XCTestCase {
  func testAutoCareRanksAcrossCategoriesAndPreservesTotalsForTruncatedLists() {
    let a = RecoveryGroup(
      title: "A", detail: "", bytes: 190, count: 3,
      largest: [
        Entry(path: "/fixture/z", bytes: 100, files: 1),
        Entry(path: "/fixture/b", bytes: 80, files: 1),
      ])
    let b = RecoveryGroup(
      title: "B", detail: "", bytes: 180, count: 1,
      largest: [Entry(path: "/fixture/a", bytes: 180, files: 1)])
    let details = AutoCareDetails(groups: [a, b])
    XCTAssertEqual(details.rows.map { $0.entry.path }, ["/fixture/a", "/fixture/z", "/fixture/b"])
    XCTAssertEqual(details.rows.map { $0.category }, ["B", "A", "A"])
    XCTAssertEqual(details.totalBytes, 370)
    XCTAssertEqual(details.count, 4)
    XCTAssertTrue(AutoCareDetails(groups: []).rows.isEmpty)
  }

  @MainActor
  func testScreensFitMinimumContentWidthWithoutOpeningAWindow() throws {
    let font = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(
        "Resources/Inter.ttf")
    CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
    let suite = UUID().uuidString
    let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { prefs.removePersistentDomain(forName: suite) }
    let model = Monitor(previewPreferences: prefs, home: "/fixture")
    let now = Date().timeIntervalSince1970
    model.history = [790, 820, 791].enumerated().map { index, used in
      Sample(
        time: now - Double(2 - index) * 60, disk: "volume", total: 1000,
        free: Int64(1000 - used), important: 250)
    }
    model.live = model.history.last
    model.paths = ["/fixture"]
    model.snapshots = model.history.map { sample in
      Snapshot(
        sample: sample, reports: [Report(path: "/fixture", volume: "volume", bytes: sample.used)])
    }
    model.archive = ArchiveSelection(
      plan: Archive(
        root: "/fixture", volume: "volume",
        rows: [
          Proposal(
            source: "photo.jpg", target: "Zdjęcia/photo.jpg", reason: "Zdjęcie", allocated: 128)
        ],
        skipped: 0, errors: [], totalBytes: 1000, freeBytes: 210, volumeName: "Test"))
    let preview = RecoveryGroup(
      title: "Pamięć podręczna npm", detail: "Przykładowy wynik", bytes: 128,
      count: 1, largest: [Entry(path: "/fixture/.npm/_cacache", bytes: 128, files: 1)])
    let sample = try XCTUnwrap(model.live)
    model.snapshots[model.snapshots.count - 1] = Snapshot(
      sample: sample,
      reports: [
        Report(path: "/fixture", volume: sample.disk, bytes: 128, skipped: 1, recovery: [preview])
      ])
    let screens = [
      AnyView(RecoveryScreen(page: .constant(.overview), selection: .constant(nil))),
      AnyView(AccessScreen(access: model.access, page: .constant(.access))),
      AnyView(Dashboard(hours: .constant(24), page: .constant(.usage))),
      AnyView(ArchiveScreen(page: .constant(.archive))),
    ]
    for scheme in [ColorScheme.light, .dark] {
      for (index, screen) in screens.enumerated() {
        let view = NSHostingController(
          rootView:
            ScrollView {
              VStack(alignment: .leading) { screen }.padding(.horizontal, index == 0 ? 0 : 36)
            }
            .environment(\.colorScheme, scheme).environmentObject(model).buttonStyle(Action()).font(
              face()))
        for width: CGFloat in [825, 985] {
          let fit = view.sizeThatFits(in: CGSize(width: width, height: 576))
          XCTAssertLessThanOrEqual(fit.width, width + 1, "Screen \(index)")
          XCTAssertGreaterThan(fit.height, 0)
        }
        XCTAssertNil(view.view.window)
      }
    }
    XCTAssertNil(model.running)
  }
}
