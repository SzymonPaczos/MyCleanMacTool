import CryptoKit
import Darwin
import XCTest

@testable import MyCleanMacTool

final class NPMSelectionTests: XCTestCase {
  func testVerifiedInventorySelectionIsExplicitAndCanBeReversed() throws {
    let fm = FileManager.default
    let base = try XCTUnwrap(realpath(fm.temporaryDirectory.path, nil))
    defer { free(base) }
    let home = URL(fileURLWithPath: String(cString: base)).appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: home, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: home) }
    let root = home.appendingPathComponent(".npm/_cacache/content-v2/sha512")
    for size in 1...31 {
      let payload = Data(repeating: 32, count: size)
      let hash = SHA512.hash(data: payload).map { String(format: "%02x", $0) }.joined()
      let folder = root.appendingPathComponent(String(hash.prefix(2)))
        .appendingPathComponent(String(hash.dropFirst(2).prefix(2)))
      try fm.createDirectory(at: folder, withIntermediateDirectories: true)
      try payload.write(to: folder.appendingPathComponent(String(hash.dropFirst(4))))
    }
    let files = try NPMCache.inventory(home: home)
    let choice = NPMSelection(files)
    XCTAssertEqual(choice.total, 496)
    XCTAssertEqual(choice.count, 0)
    XCTAssertTrue(choice.selected.isEmpty)

    choice.set(0, to: true)
    choice.set(0, to: true)
    choice.set(30, to: true)
    XCTAssertEqual(choice.selected.map(\.bytes), [31, 1])
    XCTAssertEqual(choice.count, 2)
    XCTAssertEqual(choice.size, 32)
    choice.set(30, to: false)
    XCTAssertEqual(choice.size, 31)

    choice.setAll(true)
    XCTAssertEqual(choice.selected, files)
    XCTAssertEqual(choice.size, choice.total)
    choice.set(0, to: false)
    choice.set(0, to: false)
    XCTAssertEqual(choice.count, 30)
    XCTAssertEqual(choice.size, 465)
    XCTAssertEqual(choice.selected, Array(files.dropFirst()))
    choice.set(0, to: true)
    XCTAssertEqual(choice.size, choice.total)
    choice.setAll(false)
    XCTAssertEqual(choice.size, 0)
    XCTAssertEqual(choice.count, 0)
    XCTAssertEqual(try NPMCache.inventory(home: home), files)
  }

  func testEmptyInventoryRejectsStaleIndices() {
    let empty = NPMSelection([])
    empty.setAll(true)
    empty.set(0, to: true)
    empty.set(-1, to: false)
    XCTAssertFalse(empty.includes(0))
    XCTAssertEqual(empty.count, 0)
    XCTAssertEqual(empty.size, 0)
    XCTAssertTrue(empty.selected.isEmpty)
  }
}
