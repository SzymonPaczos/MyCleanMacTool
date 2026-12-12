import XCTest

@testable import MyCleanMacTool

final class StartupCatalogTests: XCTestCase {
  // macOS may alias /var to /private/var. Only the test fixture resolves that link.
  private let root: URL = {
    let temp = FileManager.default.temporaryDirectory
    guard let physical = realpath(temp.path, nil) else {
      preconditionFailure("Brak folderu testowego")
    }
    defer { free(physical) }
    return URL(fileURLWithPath: String(cString: physical)).appendingPathComponent(UUID().uuidString)
  }()
  private var home: String { root.path + "/home" }
  private var library: String { root.path + "/Library" }
  private var agents: String { home + "/Library/LaunchAgents" }
  private var shared: String { library + "/LaunchAgents" }
  private var daemons: String { library + "/LaunchDaemons" }

  override func setUpWithError() throws {
    try FileManager.default.createDirectory(atPath: agents, withIntermediateDirectories: true)
  }
  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: root)
  }
  private func write(_ file: String, _ fields: [String: Any], binary: Bool = false) throws {
    let path = URL(fileURLWithPath: file)
    try FileManager.default.createDirectory(
      at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
    try PropertyListSerialization.data(
      fromPropertyList: fields, format: binary ? .binary : .xml, options: 0
    ).write(to: path)
  }
  private func catalog() -> StartupCatalog {
    StartupCatalog.read(home: home, library: library)
  }

  func testOnlyThreeRootsAndDirectPlists() throws {
    let fields = ["Label": "org.demo.sync", "Program": "/opt/bin/sync"]
    for folder in [
      agents, shared, daemons, agents + "/nested", home + "/Library/LaunchDaemons",
      root.path + "/System/Library/LaunchDaemons",
    ] {
      try write(folder + "/org.demo.sync.plist", fields, binary: folder == daemons)
    }
    for file in [
      "ignored.bak", "test.plist.bak", "test.bak.plist", "test~.plist", ".hidden.plist",
      "test.plist.old",
    ] {
      try write(agents + "/" + file, fields)
    }
    let result = catalog()
    XCTAssertEqual(result.items.count, 3)
    XCTAssertEqual(
      Set(result.items.map(\.scope)),
      ["Agent użytkownika", "Agent wszystkich użytkowników", "Demon systemowy"])
    XCTAssertEqual(
      Set(result.items.map(\.id)),
      Set([agents, shared, daemons].map { $0 + "/org.demo.sync.plist" }))
    XCTAssertEqual(result.skipped, 0)
  }

  func testBasenameOnlyWithNoEnvironmentOrAdditionalArguments() throws {
    try write(
      agents + "/a.plist",
      [
        "Label": "org.demo.ocr", "Program": "/private/example-secret/Application Support/python3",
        "ProgramArguments": ["/secret/override", "--token=SECRET", "/secret/LLM"],
        "RunAtLoad": true,
        "EnvironmentVariables": ["API_KEY": "SECRET"],
      ])
    try write(
      agents + "/b.plist",
      [
        "Label": "org.demo.e2e",
        "ProgramArguments": ["/private/example-secret/node", "/secret/test.js", "SECRET"],
        "WatchPaths": ["/secret"],
      ], binary: true)
    try write(
      agents + "/c.plist", ["Label": "org.demo.helper", "ProgramArguments": ["--token=SECRET"]])
    let items = catalog().items
    XCTAssertEqual(items.count, 3)
    XCTAssertEqual(items.first { $0.label.hasSuffix("ocr") }?.executable, "python3")
    XCTAssertEqual(items.first { $0.label.hasSuffix("e2e") }?.executable, "node")
    XCTAssertNil(items.first { $0.label.hasSuffix("helper") }?.executable)
    XCTAssertFalse(String(describing: items).lowercased().contains("secret"))
  }

  func testLoadIsNotLoginAndCalendarIsDistinctFromIntervals() throws {
    try write(
      agents + "/a.plist",
      ["Label": "org.a", "Program": "a", "RunAtLoad": true, "StartInterval": 900])
    try write(
      agents + "/b.plist",
      ["Label": "org.b", "Program": "b", "StartCalendarInterval": ["Hour": 7, "Minute": 5]])
    try write(
      agents + "/c.plist",
      [
        "Label": "org.c", "Program": "c",
        "StartCalendarInterval": [["Weekday": 1], ["Weekday": 3]],
      ])
    try write(
      daemons + "/d.plist",
      ["Label": "org.d", "Program": "d", "KeepAlive": ["SuccessfulExit": false]])
    try write(
      agents + "/e.plist",
      ["Label": "org.e", "Program": "e", "RunAtLoad": false, "StartInterval": 0])
    XCTAssertEqual(
      catalog().items.map(\.trigger),
      [
        "Po załadowaniu · Co 15 min", "Codziennie 07:05", "Według kalendarza",
        "Warunkowe wznawianie", "Brak stałego harmonogramu",
      ])
  }

  func testLaunchdWeekdaysAndFallbackForOtherCalendarFields() throws {
    for (i, schedule) in [
      ["Weekday": 0], ["Weekday": 7], ["Weekday": 2], ["Weekday": 8], ["Weekday": 2, "Month": 12],
      ["Day": 2],
    ].enumerated() {
      let date = schedule.merging(["Hour": 6, "Minute": 4]) { $1 }
      try write(
        agents + "/\(i).plist",
        ["Label": "org.schedule.\(i)", "Program": "a", "StartCalendarInterval": date])
    }
    XCTAssertEqual(
      catalog().items.map(\.trigger),
      [
        "Niedziela 06:04", "Niedziela 06:04", "Wtorek 06:04",
        "Według kalendarza", "Według kalendarza", "Według kalendarza",
      ])
  }

  func testLocalNamesUseWholeTokensOnly() throws {
    for token in ["ocr", "e2e", "snapshot-pull", "llm", "democracy"] {
      try write(
        agents + "/" + token + ".plist",
        ["Label": "org.demo." + token, "Program": "/opt/bin/helper"])
    }
    let names = Dictionary(
      uniqueKeysWithValues: catalog().items.map { ($0.label, $0.suggestedName) })
    XCTAssertEqual(names["org.demo.ocr"], "Rozpoznawanie tekstu (OCR)")
    XCTAssertEqual(names["org.demo.e2e"], "Testy całego procesu (E2E)")
    XCTAssertEqual(names["org.demo.snapshot-pull"], "Pobieranie migawek")
    XCTAssertEqual(names["org.demo.llm"], "Obsługa modelu językowego (LLM)")
    XCTAssertEqual(names["org.demo.democracy"], "Usługa w tle · democracy")
  }

  func testRejectsOversizeCorruptLinksAndSpecialFiles() throws {
    let fm = FileManager.default
    let outside = root.path + "/outside.plist"
    try write(outside, ["Label": "other", "Program": "other"])
    try fm.createSymbolicLink(atPath: agents + "/symlink.plist", withDestinationPath: outside)
    try fm.linkItem(atPath: outside, toPath: agents + "/hard.plist")
    try fm.createDirectory(atPath: agents + "/folder.plist", withIntermediateDirectories: true)
    XCTAssertEqual(mkfifo(agents + "/pipe.plist", 0o600), 0)
    try write(
      agents + "/huge.plist",
      ["Label": "huge", "Program": "huge", "Padding": String(repeating: "x", count: 600000)])
    try Data("invalid".utf8).write(to: URL(fileURLWithPath: agents + "/broken.plist"))
    try write(agents + "/missing.plist", ["Program": "missing-label"])
    try write(agents + "/invalid.plist", ["Label": "--token=SECRET"])
    let result = catalog()
    XCTAssertTrue(result.items.isEmpty)
    XCTAssertEqual(result.skipped, 8)
  }

  func testLinkedDirectoriesAreNeverFollowed() throws {
    let fm = FileManager.default
    let external = root.path + "/somewhere"
    try write(external + "/LaunchAgents/linked.plist", ["Label": "external", "Program": "other"])
    try fm.createSymbolicLink(atPath: library, withDestinationPath: external)
    try fm.removeItem(atPath: agents)
    try fm.createSymbolicLink(atPath: agents, withDestinationPath: external + "/LaunchAgents")
    let result = catalog()
    XCTAssertTrue(result.items.isEmpty)
    XCTAssertGreaterThan(result.skipped, 0)
  }
}
