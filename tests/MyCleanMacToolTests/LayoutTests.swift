import CoreText
import SwiftUI
import XCTest

@testable import MyCleanMacTool

final class LayoutTests: XCTestCase {
  @MainActor
  func testThreeScreensFitMinimumContentWidthWithoutOpeningAWindow() throws {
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
    let screens = [
      AnyView(AccessScreen(access: model.access, page: .constant(.access))),
      AnyView(Dashboard(hours: .constant(24), page: .constant(.overview))),
      AnyView(ArchiveScreen(page: .constant(.archive))),
    ]
    for scheme in [ColorScheme.light, .dark] {
      for (index, screen) in screens.enumerated() {
        let view = NSHostingController(
          rootView:
            ScrollView { VStack(alignment: .leading) { screen }.padding(.horizontal, 28) }
            .environment(\.colorScheme, scheme).environmentObject(model).buttonStyle(Action()).font(
              face()))
        for width: CGFloat in [829, 989] {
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
