import CryptoKit
import XCTest

@testable import MyCleanMacTool

final class NPMTrashTests: XCTestCase {
  private let home: URL = {
    let path = realpath(FileManager.default.temporaryDirectory.path, nil)!
    defer { free(path) }
    return URL(fileURLWithPath: String(cString: path)).appendingPathComponent(UUID().uuidString)
  }()
  private var trash: URL { home.appendingPathComponent("SimulatedTrash", isDirectory: true) }
  private var journal: URL { home.appendingPathComponent("Journal", isDirectory: true) }
  private var files = [NPMBlob]()
  private var manager: NPMTrash {
    NPMTrash(home: home, directory: journal, trashRoot: trash, transport: transport)
  }
  private var transport: NPMTrash.Transport {
    { [trash] url in
      let target = trash.appendingPathComponent(url.lastPathComponent, isDirectory: true)
      try FileManager.default.moveItem(at: url, to: target)
      return target
    }
  }

  private func source(_ file: NPMBlob) -> URL {
    home.appendingPathComponent(file.relativePath, isDirectory: false)
  }

  override func setUpWithError() throws {
    try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
    for count in [11, 42, 80] {
      let data = Data(repeating: 65, count: count)
      let hash = SHA512.hash(data: data).map { String(format: "%02x", $0) }.joined()
      let path =
        ".npm/_cacache/content-v2/sha512/" + String(hash.prefix(2)) + "/"
        + hash.dropFirst(2).prefix(2) + "/" + hash.dropFirst(4)
      let url = home.appendingPathComponent(String(path))
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url)
    }
    files = try NPMCache.inventory(home: home)
    guard files.count == 3 else { throw Problem("Fixture rejected") }
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: home)
  }

  private func assertOriginals() throws {
    for file in files {
      try NPMCache.validateMoved(file, at: source(file))
      XCTAssertEqual(
        try Data(contentsOf: source(file)), Data(repeating: 65, count: Int(file.bytes)))
    }
  }

  func testSelectedFilesRoundTripAfterRestart() throws {
    XCTAssertTrue(try manager.history().isEmpty)
    XCTAssertThrowsError(try manager.move([]))
    XCTAssertThrowsError(try manager.move([files[0], files[0]]))
    let entry = try manager.move(Array(files.prefix(2)))
    XCTAssertTrue(entry.inTrash)
    XCTAssertNil(entry.warning)
    XCTAssertEqual(entry.count, 2)
    XCTAssertEqual(entry.movedBytes, 122)
    XCTAssertEqual(entry.remainingBytes, 122)
    XCTAssertFalse(FileManager.default.fileExists(atPath: source(files[0]).path))
    try NPMCache.validate(files[2], home: home)
    let fresh = try XCTUnwrap(try manager.history().first)
    let restored = try manager.restore(fresh)
    XCTAssertFalse(restored.canRestore)
    XCTAssertEqual(restored.movedBytes, 122)
    XCTAssertEqual(restored.remainingBytes, 0)
    XCTAssertFalse(try manager.restore(entry).canRestore)
    try assertOriginals()
  }

  func testTransportFailureRollsBackPreparedFiles() throws {
    let blocked = NPMTrash(
      home: home, directory: journal, trashRoot: trash,
      transport: { _ in throw Problem("test") })
    XCTAssertThrowsError(try blocked.move(files))
    try assertOriginals()
    XCTAssertFalse(try XCTUnwrap(try manager.history().first).canRestore)
  }

  func testPartialCancellationRollsBackWithoutUsingTrash() async throws {
    let first = source(files[0])
    let test = NPMTrash(
      home: home, directory: journal, trashRoot: trash,
      transport: { _ in
        XCTFail("Should cancel before handoff")
        throw Problem("test")
      },
      beforeRename: {
        if !FileManager.default.fileExists(atPath: first.path) {
          withUnsafeCurrentTask { $0?.cancel() }
        }
      })
    let job = Task.detached { [files] in try test.move(files) }
    do {
      _ = try await job.value
      XCTFail("Cancelled work succeeded")
    } catch { XCTAssertTrue(error is CancellationError) }
    try assertOriginals()
  }

  func testReplacementAfterValidationDoesNotMoveSubstitute() throws {
    let target = source(files[1])
    let first = source(files[0])
    let alternate = home.appendingPathComponent("alternate")
    let replacement = Data(repeating: 70, count: Int(files[1].bytes))
    let test = NPMTrash(
      home: home, directory: journal, trashRoot: trash,
      transport: { _ in
        XCTFail()
        throw Problem("test")
      },
      beforeRename: {
        if !FileManager.default.fileExists(atPath: first.path) {
          try FileManager.default.moveItem(at: target, to: alternate)
          try replacement.write(to: target)
        }
      })
    XCTAssertThrowsError(try test.move(files))
    XCTAssertEqual(try Data(contentsOf: target), replacement)
    try NPMCache.validateMoved(files[1], at: alternate)
    try NPMCache.validateMoved(files[0], at: first)
  }

  func testRecoveryAfterAmbiguousHandoff() throws {
    let interrupted = NPMTrash(
      home: home, directory: journal, trashRoot: trash,
      transport: { [transport] source in
        _ = try transport(source)
        throw Problem("No confirmation")
      })
    let result = try interrupted.move(files)
    XCTAssertNotNil(result.warning)
    XCTAssertTrue(result.canRestore)
    _ = try manager.restore(XCTUnwrap(try manager.history().first))
    try assertOriginals()
  }

  func testRestoreRejectsCollisionBeforeMovingAnyFile() throws {
    let entry = try manager.move(files)
    let original = source(files[2])
    let newer = Data("must stay".utf8)
    try newer.write(to: original)
    XCTAssertThrowsError(try manager.restore(entry))
    XCTAssertEqual(try Data(contentsOf: original), newer)
    XCTAssertFalse(FileManager.default.fileExists(atPath: source(files[0]).path))
    XCTAssertTrue(try XCTUnwrap(try manager.history().first).canRestore)
  }

  func testRestoreRejectsChangedContentInTrash() throws {
    let entry = try manager.move(files)
    let folder = try XCTUnwrap(
      try FileManager.default.contentsOfDirectory(
        at: trash, includingPropertiesForKeys: nil
      ).first)
    let file = folder.appendingPathComponent(files[2].digest)
    let newer = Data("new".utf8)
    try newer.write(to: file)
    XCTAssertThrowsError(try manager.restore(entry))
    XCTAssertEqual(try Data(contentsOf: file), newer)
    XCTAssertFalse(FileManager.default.fileExists(atPath: source(files[0]).path))
  }

  func testRestoreRejectsLinkedOriginalParent() throws {
    let entry = try manager.move(files)
    let root = home.appendingPathComponent(".npm")
    let moved = home.appendingPathComponent("Other")
    try FileManager.default.moveItem(at: root, to: moved)
    try FileManager.default.createSymbolicLink(at: root, withDestinationURL: moved)
    XCTAssertThrowsError(try manager.restore(entry))
    XCTAssertFalse(FileManager.default.fileExists(atPath: source(files[0]).path))
  }

  func testRestoreAfterFinderPutBack() throws {
    let entry = try manager.move(files)
    let folder = try XCTUnwrap(
      try FileManager.default.contentsOfDirectory(
        at: trash, includingPropertiesForKeys: nil
      ).first)
    try FileManager.default.moveItem(
      at: folder, to: journal.appendingPathComponent(folder.lastPathComponent))
    _ = try manager.restore(entry)
    try assertOriginals()
  }

  func testUnknownVersionBlocksFurtherMovesAndRemainsUntouched() throws {
    let entry = try manager.move([files[0]])
    let url = journal.appendingPathComponent(entry.id.uuidString + ".json")
    var record = try XCTUnwrap(
      try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    record["version"] = 99
    let invalid = try JSONSerialization.data(withJSONObject: record)
    try invalid.write(to: url)
    XCTAssertThrowsError(try manager.history())
    XCTAssertThrowsError(try manager.move([files[1]]))
    XCTAssertThrowsError(try manager.restore(entry))
    XCTAssertEqual(try Data(contentsOf: url), invalid)
  }

  func testPartialRestoreResumesByIdentityAfterRestart() throws {
    let receipt = try manager.move(files)
    let first = source(files[0])
    let interrupted = NPMTrash(
      home: home, directory: journal, trashRoot: trash,
      transport: transport,
      beforeRename: {
        if FileManager.default.fileExists(atPath: first.path) { throw CancellationError() }
      })
    XCTAssertThrowsError(try interrupted.restore(receipt))
    let incomplete = try XCTUnwrap(try manager.history().first)
    XCTAssertEqual(incomplete.remainingBytes, 53)
    // An earlier approval cannot be reused for a different on-disk manifest.
    XCTAssertThrowsError(try manager.restore(receipt))
    XCTAssertEqual(try manager.history().first, incomplete)
    XCTAssertNotNil(incomplete.warning)
    try NPMCache.validateMoved(files[0], at: first)
    let restored = try manager.restore(incomplete)
    XCTAssertEqual(restored.remainingBytes, 0)
    try assertOriginals()
  }

  func testCollisionAtLastInstantDoesNotOverwrite() throws {
    let receipt = try manager.move(files)
    let first = source(files[0])
    let newer = Data("newer".utf8)
    let race = NPMTrash(
      home: home, directory: journal, trashRoot: trash, transport: transport,
      beforeRename: { try newer.write(to: first) })
    XCTAssertThrowsError(try race.restore(receipt))
    XCTAssertEqual(try Data(contentsOf: first), newer)
    XCTAssertEqual(try manager.history().first?.remainingBytes, receipt.movedBytes)
  }

  func testRenamedTrashItemUsesActualReturnedLocation() throws {
    let changed = NPMTrash(
      home: home, directory: journal, trashRoot: trash,
      transport: { [trash] source in
        let actual = trash.appendingPathComponent(
          source.lastPathComponent + " 2", isDirectory: true)
        try FileManager.default.moveItem(at: source, to: actual)
        return actual
      })
    let result = try changed.move(files)
    XCTAssertTrue(result.lookupName.hasSuffix(" 2"))
    _ = try manager.restore(result)
    try assertOriginals()
  }

  func testTamperedDestinationNameBlocksRestore() throws {
    let receipt = try manager.move(files)
    let url = journal.appendingPathComponent(receipt.id.uuidString + ".json")
    var record = try XCTUnwrap(
      try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    record["trashName"] = receipt.folder + "/../other"
    try JSONSerialization.data(withJSONObject: record).write(to: url)
    XCTAssertThrowsError(try manager.restore(receipt))
    XCTAssertFalse(FileManager.default.fileExists(atPath: source(files[0]).path))
  }
}
