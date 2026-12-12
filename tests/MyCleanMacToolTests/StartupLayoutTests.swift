import SwiftUI
import XCTest

@testable import MyCleanMacTool

final class StartupLayoutTests: XCTestCase {
  func testManualQuestionOnlyUsesPreview() {
    let preview = StartupExplanation.prompt(
      label: "org.example.timer", executable: "/private/fixture/runner", trigger: "Wtorek 04:00")
    let question = StartupExplanation.question(preview: preview)
    XCTAssertTrue(question.hasSuffix(preview))
    XCTAssertTrue(question.contains("StartCalendarInterval"))
    XCTAssertFalse(question.contains("04:00"))
    XCTAssertFalse(question.contains("/private"))
  }

  @MainActor
  func testPreviewAndDetailsFitAtMinimumWidth() throws {
    let item = StartupItem(
      id: "/fixture/Library/LaunchAgents/org.example.worker.plist",
      label: "org.example.worker", scope: "Agent użytkownika",
      executable: "worker", trigger: "Wtorek 12:00",
      suggestedName: "Rozpoznawanie tekstu (OCR)")
    let suite = UUID().uuidString
    let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { prefs.removePersistentDomain(forName: suite) }
    for scheme in [ColorScheme.light, .dark] {
      let views: [(AnyView, CGFloat)] = [
        (
          AnyView(StartupScreen(prefs: prefs, fixture: StartupCatalog(items: [item], skipped: 0))),
          813
        ),
        (AnyView(StartupItemDetail(item: item, alias: "Moje dokumenty") { _ in }), 486),
        (AnyView(StartupAskSheet(item: item)), 500),
      ]
      for (screen, width) in views {
        let view = NSHostingController(rootView: screen.environment(\.colorScheme, scheme))
        let fit = view.sizeThatFits(in: CGSize(width: width, height: 600))
        XCTAssertLessThanOrEqual(fit.width, width + 1)
        XCTAssertGreaterThan(fit.height, 0)
        XCTAssertNil(view.view.window)
      }
    }
  }
}
