import XCTest

@testable import MyCleanMacTool

final class StartupNamesTests: XCTestCase {
  private func item(_ path: String, program: String = "python") -> StartupItem {
    StartupItem(
      id: path, label: "org.example.worker", scope: "Agent użytkownika",
      executable: program, trigger: "Codziennie 04:00", suggestedName: "Przetwarzanie dokumentów")
  }

  func testLabelStaysSearchableAndAliasIsPrivateToItem() throws {
    let suite = UUID().uuidString
    let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { prefs.removePersistentDomain(forName: suite) }
    var names = StartupNames(prefs)
    let target = item("/fixture/user/a.plist")
    XCTAssertTrue(names.save("  Księgowość  ", for: target))
    let copy = StartupNames(prefs)
    XCTAssertEqual(copy.alias(target), "Księgowość")
    XCTAssertTrue(copy.matches(target, query: "ksiegowosc WORKER"))
    XCTAssertTrue(copy.matches(target, query: "org.example.worker"))
    XCTAssertTrue(copy.matches(target, query: "python 04:00"))
    XCTAssertFalse(copy.matches(target, query: "brak"))
    XCTAssertNil(copy.alias(item("/fixture/library/a.plist")))
    XCTAssertNil(copy.alias(item(target.id, program: "helper")))
    let stored = try XCTUnwrap(prefs.persistentDomain(forName: suite))
    XCTAssertFalse(String(describing: stored).contains(target.id))
    XCTAssertTrue(names.save(nil, for: target))
    XCTAssertNil(StartupNames(prefs).alias(target))
  }

  func testAliasMustBeAShortSingleLine() {
    for name in [" ", "a\nb", "ab\u{202e}cd", String(repeating: "b", count: 81)] {
      XCTAssertNil(StartupNames.normalized(name))
    }
  }
}
