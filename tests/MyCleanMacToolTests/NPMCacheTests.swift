import CryptoKit
import Darwin
import XCTest

@testable import MyCleanMacTool

final class NPMCacheTests: XCTestCase {
  private let fm = FileManager.default
  private let home: URL = {
    let path = realpath(FileManager.default.temporaryDirectory.path, nil)!
    defer { free(path) }
    return URL(fileURLWithPath: String(cString: path)).appendingPathComponent(UUID().uuidString)
  }()
  private var root: URL { home.appendingPathComponent(".npm/_cacache/content-v2/sha512") }

  override func setUpWithError() throws {
    try fm.createDirectory(at: home, withIntermediateDirectories: false)
  }

  override func tearDownWithError() throws { try fm.removeItem(at: home) }

  @discardableResult private func blob(_ payload: Data = Data("package".utf8)) throws -> URL {
    let hex = SHA512.hash(data: payload).map { String(format: "%02x", $0) }.joined()
    let directory = root.appendingPathComponent(String(hex.prefix(2)))
      .appendingPathComponent(String(hex.dropFirst(2).prefix(2)))
    try fm.createDirectory(at: directory, withIntermediateDirectories: true)
    let file = directory.appendingPathComponent(String(hex.dropFirst(4)))
    try payload.write(to: file)
    return file
  }

  private func items() throws -> [NPMBlob] { try NPMCache.inventory(home: home) }

  func testInventoryIncludesAllVerifiedObjectsInStableOrder() throws {
    XCTAssertEqual(try items(), [])
    for i in 1...35 { try blob(Data(repeating: UInt8(i), count: i)) }
    try blob(Data(repeating: 88, count: 35))
    try blob(Data(repeating: 33, count: 300000))
    let blobs = try items()
    XCTAssertEqual(blobs.count, 37)
    XCTAssertEqual(blobs.first?.bytes, 300000)
    XCTAssertEqual(blobs.last?.bytes, 1)
    guard blobs.count == 37 else { return }
    XCTAssertLessThan(blobs[1].digest, blobs[2].digest)
    XCTAssertEqual(try items(), blobs)
    for item in blobs {
      XCTAssertTrue(fm.fileExists(atPath: home.appendingPathComponent(item.relativePath).path))
      let restored = try JSONDecoder().decode(NPMBlob.self, from: JSONEncoder().encode(item))
      XCTAssertEqual(item, restored)
      try NPMCache.validate(restored, home: home)
    }
  }

  func testIndexDocumentUnknownFilesAndWrongHashStayOutsideThePlan() throws {
    let file = try blob()
    let directory = file.deletingLastPathComponent()
    try Data("changed".utf8).write(to: file)
    for name in ["file.md", String(repeating: "g", count: 124), String(repeating: "0", count: 124)]
    {
      try Data("document".utf8).write(to: directory.appendingPathComponent(name))
    }
    try blob(Data())
    let index = home.appendingPathComponent(".npm/_cacache/index-v5")
    try fm.createDirectory(at: index, withIntermediateDirectories: true)
    try Data("record".utf8).write(to: index.appendingPathComponent("entry"))
    XCTAssertTrue(try items().isEmpty)
    XCTAssertEqual(try Data(contentsOf: file), Data("changed".utf8))
  }

  func testSourceAndAncestorsMustNotBeLinks() throws {
    let file = try blob()
    let item = try XCTUnwrap(items().first)
    let other = home.appendingPathComponent("linked")
    try fm.linkItem(at: file, to: other)
    XCTAssertThrowsError(try NPMCache.validate(item, home: home))
    XCTAssertTrue(try items().isEmpty)
    try fm.removeItem(at: file)
    try fm.createSymbolicLink(at: file, withDestinationURL: other)
    XCTAssertTrue(try items().isEmpty)
    try fm.removeItem(at: file)
    try fm.moveItem(at: other, to: file)
    let before = try XCTUnwrap(items().first)
    try fm.moveItem(at: root, to: other)
    try fm.createSymbolicLink(at: root, withDestinationURL: other)
    XCTAssertTrue(try items().isEmpty)
    XCTAssertThrowsError(try NPMCache.validate(before, home: home))
    XCTAssertThrowsError(try NPMCache.validateMoved(before, at: file))
  }

  func testIdenticalReplacementChangedModeAndNewParentFailValidation() throws {
    let file = try blob()
    let original = try XCTUnwrap(items().first)
    let old = home.appendingPathComponent("old")
    try fm.moveItem(at: file, to: old)
    try blob()
    XCTAssertThrowsError(try NPMCache.validate(original, home: home))
    XCTAssertThrowsError(try NPMCache.validateMoved(original, at: file))
    let new = try XCTUnwrap(items().first)
    XCTAssertEqual(chmod(file.path, 0o400), 0)
    XCTAssertThrowsError(try NPMCache.validate(new, home: home))
    let stamp = try XCTUnwrap(items().first)
    let replacement = home.appendingPathComponent("parent")
    let folder = file.deletingLastPathComponent()
    try fm.moveItem(at: folder, to: replacement)
    try fm.createDirectory(at: folder, withIntermediateDirectories: false)
    try fm.moveItem(at: replacement.appendingPathComponent(file.lastPathComponent), to: file)
    XCTAssertThrowsError(try NPMCache.withOriginalParent(stamp, home: home) { _, _ in XCTFail() })
    XCTAssertThrowsError(try NPMCache.validate(stamp, home: home))
  }

  func testExclusiveAdvisoryLockHeldUntilCallerReturns() throws {
    let file = try blob()
    let item = try XCTUnwrap(items().first)
    try NPMCache.withVerifiedSource(item, home: home) { parent, name in
      XCTAssertEqual(name, file.lastPathComponent)
      let fd = openat(parent, name, O_RDONLY | O_NONBLOCK | O_EXLOCK)
      if fd >= 0 { close(fd) }
      XCTAssertEqual(fd, -1)
      XCTAssertTrue(try items().isEmpty)
      XCTAssertThrowsError(try NPMCache.validate(item, home: home))
    }
    try NPMCache.validate(item, home: home)
  }

  func testRenameAndUndoPreserveContentsAndParentCannotBeRecreated() throws {
    let file = try blob()
    let item = try XCTUnwrap(items().first)
    let destination = home.appendingPathComponent("moved")
    try NPMCache.withVerifiedSource(item, home: home) { fd, name in
      XCTAssertEqual(renameatx_np(fd, name, AT_FDCWD, destination.path, UInt32(RENAME_EXCL)), 0)
    }
    try NPMCache.validateMoved(item, at: destination)
    try NPMCache.withVerifiedMoved(item, at: destination) { fd, name in
      try NPMCache.withOriginalParent(item, home: home) { target, original in
        XCTAssertEqual(renameatx_np(fd, name, target, original, UInt32(RENAME_EXCL)), 0)
      }
    }
    try NPMCache.validateMoved(item, at: file)
    XCTAssertEqual(try Data(contentsOf: file), Data("package".utf8))
    try fm.moveItem(at: file, to: destination)
    try fm.removeItem(at: file.deletingLastPathComponent())
    XCTAssertThrowsError(try NPMCache.withOriginalParent(item, home: home) { _, _ in XCTFail() })
    XCTAssertFalse(fm.fileExists(atPath: file.deletingLastPathComponent().path))
  }

  func testNestedRepositoryBlocksAnOtherwiseValidPlan() throws {
    let source = try blob()
    let item = try XCTUnwrap(items().first)
    try Data("worktree".utf8).write(
      to: source.deletingLastPathComponent().appendingPathComponent(".git"))
    XCTAssertThrowsError(try items())
    XCTAssertThrowsError(try NPMCache.validate(item, home: home))
    XCTAssertEqual(try Data(contentsOf: source), Data("package".utf8))
  }

  func testForgedDigestCannotFormAPath() throws {
    try blob()
    let item = try XCTUnwrap(items().first)
    let raw = String(decoding: try JSONEncoder().encode(item), as: UTF8.self).replacingOccurrences(
      of: item.digest, with: "..")
    let forged = try JSONDecoder().decode(NPMBlob.self, from: Data(raw.utf8))
    XCTAssertTrue(forged.relativePath.isEmpty)
    XCTAssertThrowsError(try NPMCache.withOriginalParent(forged, home: home) { _, _ in XCTFail() })
    XCTAssertThrowsError(try NPMCache.validate(forged, home: home))
  }

  func testCancellationStillAllowsCheckingAnInterruptedMove() async throws {
    let source = try blob()
    let item = try XCTUnwrap(items().first)
    let destination = home.appendingPathComponent("moved")
    try fm.moveItem(at: source, to: destination)
    let root = home
    let task = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      XCTAssertThrowsError(try NPMCache.inventory(home: root)) {
        XCTAssertTrue($0 is CancellationError)
      }
      XCTAssertThrowsError(try NPMCache.validateMoved(item, at: destination))
      try NPMCache.withVerifiedMoved(item, at: destination, checkingCancellation: false) { _, _ in
        try NPMCache.withOriginalParent(item, home: root, checkingCancellation: false) { _, name in
          XCTAssertEqual(name, source.lastPathComponent)
        }
      }
    }
    try await task.value
  }
}
