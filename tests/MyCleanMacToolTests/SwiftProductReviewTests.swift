import XCTest

@testable import MyCleanMacTool

final class SwiftProductReviewTests: XCTestCase {
  private let fm = FileManager.default
  // Foundation may shorten /private/var to /var, a symlink rejected by O_NOFOLLOW_ANY.
  private let home: URL = {
    let path = realpath(FileManager.default.temporaryDirectory.path, nil)!
    defer { free(path) }
    return URL(fileURLWithPath: String(cString: path)).appendingPathComponent(UUID().uuidString)
  }()
  private var build: String { home.path + "/Project/.build" }
  private var scope: AccessScope { AccessScope(home: home.path, enabled: []) }

  override func setUpWithError() throws {
    try write("Package.swift")
    try write(".build/arm64-apple-macosx/debug/App.build/main.swift.o")
  }

  override func tearDownWithError() throws { try fm.removeItem(at: home) }

  private func write(_ relative: String) throws {
    let url = home.appendingPathComponent("Project/" + relative)
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("fixture".utf8).write(to: url)
  }

  private func review() throws -> String {
    let result = try SwiftProductReview.inspect(build, scope: scope)
    XCTAssertTrue((2...3).contains(result.details.count))
    return ([result.summary] + result.details).joined(separator: "\n")
  }

  func testSeventyFiveSyntheticPackagesAgainstAutoCareRanking() throws {
    let extra = [
      ("debug/handmade.o", "Nazwy 2 plików"),
      ("debug/notes.md", "nierozpoznane"),
      ("checkouts/Library/debug/internal.o", "zależności"),
      ("release/custom.swift", "kod źródłowy"),
      ("debug/copy/.git", "repozytoriów"),
    ]
    let targets = ["", "arm64-apple-macosx/", "x86_64-apple-macosx/"]
    let suffixes = RecoveryIndex.swiftSuffixes.sorted()
    let count = 75
    for i in 0..<count {
      let package = "Samples/P\(i)"
      let target = targets[i % targets.count]
      let mode = i.isMultiple(of: 2) ? "debug" : "release"
      let suffix = suffixes[i % suffixes.count]
      let (file, phrase) = extra[i % extra.count]
      try write("\(package)/Package.swift")
      try write("\(package)/.build/\(target)\(mode)/App.build/main\(suffix)")
      try write("\(package)/.build/\(file)")
      if file.hasSuffix(".git") { try write("\(package)/.build/debug/copy/file.o") }
      let path = home.path + "/Project/" + package + "/.build"
      let result = try SwiftProductReview.inspect(path, scope: scope)
      XCTAssertTrue(result.summary.contains("Zachowaj cały folder"))
      XCTAssertTrue(result.details.joined().contains(phrase))
      if !file.hasSuffix("handmade.o") { XCTAssertTrue(result.details[0].contains("Jeden plik")) }
    }
    let report = try Scanner.scan(home.path + "/Project/Samples", development: true, scope: scope).0
    let group = try XCTUnwrap(report.recovery?.first)
    XCTAssertEqual(group.count, count)
    XCTAssertEqual(group.largest.count, 30)
    for entry in group.largest {
      let review = try SwiftProductReview.inspect(entry.path, scope: scope)
      XCTAssertEqual(entry.files, review.details[0].contains("Jeden plik") ? 1 : 2)
    }
  }

  func testProductNamesCannotProveOriginEvenForManuallyAddedObject() throws {
    try write(".build/release/manual.o")
    let before = try fm.subpathsOfDirectory(atPath: build).sorted()
    let message = try review()
    XCTAssertTrue(message.contains("Nazwy 2 plików"))
    XCTAssertTrue(message.contains("Zachowaj cały folder"))
    XCTAssertTrue(message.contains("ręcznie"))
    XCTAssertFalse(message.contains("manual.o"))
    XCTAssertEqual(try fm.subpathsOfDirectory(atPath: build).sorted(), before)
    XCTAssertEqual(
      try String(contentsOfFile: build + "/release/manual.o", encoding: .utf8), "fixture")
  }

  func testSourcesDependenciesAndUnexpectedItemsStayProtected() throws {
    try write(".build/checkouts/Kit/debug/modified.o")
    try write(".build/release/Sources/main.swift")
    try write(".build/debug/custom.swift")
    try write(".build/debug/.private")
    try write(".build/repositories/Kit/data.o")
    try write(".build/foreign.o")
    let message = try review()
    for phrase in ["Jeden plik", "kod źródłowy", "zależności", "nierozpoznane"] {
      XCTAssertTrue(message.contains(phrase), message)
    }
  }

  func testLinksNeverCountAsProductsOrExposeTarget() throws {
    try write("private/source.swift")
    try fm.createSymbolicLink(
      atPath: build + "/debug", withDestinationPath: home.path + "/Project/private")
    try fm.linkItem(atPath: home.path + "/Project/private/source.swift", toPath: build + "/link.o")
    let message = try review()
    XCTAssertTrue(message.contains("dowiązania"))
    XCTAssertFalse(message.contains("kod źródłowy"))
    XCTAssertTrue(message.contains("Jeden plik"))
  }

  func testMissingAndLinkedManifestStopInspection() throws {
    let manifest = home.path + "/Project/Package.swift"
    try fm.removeItem(atPath: manifest)
    XCTAssertTrue(try review().contains("Package.swift"))
    try fm.createSymbolicLink(atPath: manifest, withDestinationPath: build)
    XCTAssertTrue(try review().contains("Package.swift"))
  }

  func testRejectsBuildAndAncestorSymlinks() throws {
    try fm.createSymbolicLink(
      atPath: home.path + "/alias", withDestinationPath: home.path + "/Project")
    XCTAssertThrowsError(try SwiftProductReview.inspect(home.path + "/alias/.build", scope: scope))
    try fm.moveItem(atPath: build, toPath: build + ".other")
    try fm.createSymbolicLink(atPath: build, withDestinationPath: build + ".other")
    XCTAssertThrowsError(try review())
  }

  func testScopeIsCheckedWithoutOpeningProtectedPaths() {
    var allowed = scope
    allowed.enabled = [.desktop, .icloud, .cloud, .library]
    XCTAssertTrue(SwiftProductReview.canInspect(build, scope: scope))
    XCTAssertFalse(SwiftProductReview.canInspect(home.path + "/Desktop/.build", scope: scope))
    XCTAssertTrue(SwiftProductReview.canInspect(home.path + "/Desktop/.build", scope: allowed))
    for relative in [
      "../outside/.build", "Library/CloudStorage/Project/.build",
      "Library/Mobile Documents/Project/.build", "Library.photoslibrary/.build",
      "Project/.build/debug", "Project\u{0}/.build", "Project//.build",
    ] {
      let root = home.path + "/" + relative
      XCTAssertFalse(SwiftProductReview.canInspect(root, scope: allowed))
      XCTAssertThrowsError(try SwiftProductReview.inspect(root, scope: allowed))
    }
  }

  func testStopsAtEntryLimitAndDepthLimit() throws {
    let limited = try SwiftProductReview.inspect(build, scope: scope, limit: 1)
    XCTAssertTrue(limited.details[0].contains("zbyt duży"))
    try write(".build/" + String(repeating: "d/", count: 25) + "photo.jpg")
    XCTAssertTrue(try review().contains("zbyt wiele poziomów"))
  }

  func testSameSizeReplacementInvalidatesReview() throws {
    let result = try SwiftProductReview.inspect(build, scope: scope) {
      try self.fm.moveItem(atPath: self.build, toPath: self.build + ".old")
      try self.write(".build/arm64-apple-macosx/debug/App.build/main.swift.o")
    }
    XCTAssertTrue(result.details[0].contains("zmieniła"))
    XCTAssertTrue(result.details.contains("Zachowaj cały folder .build."))
  }

  func testChecksCancellationBeforeSecondPass() async {
    let task = Task {
      try SwiftProductReview.inspect(build, scope: scope) {
        withUnsafeCurrentTask { $0?.cancel() }
      }
    }
    do {
      _ = try await task.value
      XCTFail("Expected cancellation")
    } catch {
      XCTAssertTrue(error is CancellationError)
    }
  }
}
