import Darwin
import XCTest

@testable import MyCleanMacTool

final class AdditionalCacheTests: XCTestCase {
  private let fm = FileManager.default
  private let home: URL = {
    let path = realpath(FileManager.default.temporaryDirectory.path, nil)!
    defer { free(path) }
    return URL(fileURLWithPath: String(cString: path)).appendingPathComponent(UUID().uuidString)
  }()
  private var trash: URL { home.appendingPathComponent("SimulatedTrash", isDirectory: true) }
  private let wheel = ["WHEEL", "METADATA", "RECORD"].map { "demo-1.0.dist-info/" + $0 }
  private let yarn = "demo-npm-1.0.0-235ffcf9a4-10c0.zip"
  private let key = String(repeating: "a", count: 56)
  private var manager: NPMTrash {
    NPMTrash(
      home: home, directory: home.appendingPathComponent("Journal"), trashRoot: trash,
      transport: { [trash] url in
        let target = trash.appendingPathComponent(url.lastPathComponent, isDirectory: true)
        try FileManager.default.moveItem(at: url, to: target)
        return target
      })
  }

  override func setUpWithError() throws {
    try fm.createDirectory(at: trash, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws { try fm.removeItem(at: home) }

  // A tiny stored ZIP. Each entry contains the byte "x" (CRC32 8cdc1683).
  private func zip(_ names: [String]) -> Data {
    func word(_ n: Int) -> [UInt8] { [UInt8(n & 255), UInt8(n >> 8)] }
    func long(_ n: Int) -> [UInt8] { word(n & 65535) + word(n >> 16) }
    var files = [UInt8]()
    var index = [UInt8]()
    for name in names {
      let path = Array(name.utf8)
      var common = word(20) + [UInt8](repeating: 0, count: 8)
      common += long(0x8cdc_1683) + long(1) + long(1) + word(path.count) + word(0)
      index += long(0x0201_4b50) + word(20) + common
      index += [UInt8](repeating: 0, count: 10) + long(files.count) + path
      files += long(0x0403_4b50) + common + path + [120]
    }
    var end = long(0x0605_4b50) + long(0) + word(names.count) + word(names.count)
    end += long(index.count) + long(files.count) + word(0)
    return Data(files + index + end)
  }

  private func metadata(_ length: Int) -> Data {
    var data = Array("cc=4,".utf8)
    func field(_ text: String) {
      data.append(0xa0 + UInt8(text.utf8.count))
      data.append(contentsOf: text.utf8)
    }
    data.append(0x82)
    field("response")
    data.append(0x86)
    field("body")
    data.append(contentsOf: [0xc4, 0])
    field("headers")
    data.append(0x82)
    field("Content-Length")
    field(String(length))
    field("Content-Type")
    field("binary/octet-stream")
    field("status")
    data.append(contentsOf: [0xcc, 200])
    field("version")
    data.append(11)
    field("reason")
    field("OK")
    field("decode_content")
    data.append(0xc2)
    field("vary")
    data.append(0x80)
    return Data(data)
  }

  @discardableResult private func write(_ data: Data, _ path: String) throws -> URL {
    let url = home.appendingPathComponent(path)
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
    return url
  }

  @discardableResult private func pip(_ name: String, _ data: Data) throws -> URL {
    let path = "Library/Caches/pip/http-v2/a/a/a/a/a/" + name
    try write(metadata(data.count), path)
    return try write(data, path + ".body")
  }

  private func items(_ category: CleanupCategory) throws -> [NPMBlob] {
    try NPMCache.inventory(home: home, category: category)
  }

  func testOnlyValidPairedWheelsInExactShardsAreEligible() throws {
    let data = zip(wheel)
    let url = try pip(key, data)
    try pip("b" + key.dropFirst(), data)
    try pip(key + "b", data)
    try pip(key.dropLast() + "b", zip(["demo-1.0.dist-info/WHEEL"]))
    try pip(key.dropLast() + "c", Data("personal document".utf8))
    try write(data, "Library/Caches/pip/wheels/local.whl")
    let entry = try XCTUnwrap(items(.pip).first)
    XCTAssertEqual(try items(.pip).count, 1)
    XCTAssertEqual(entry.category, .pip)
    XCTAssertEqual(entry.packageLabel, "demo 1.0")
    XCTAssertEqual(home.appendingPathComponent(entry.relativePath), url)
    let response = url.deletingPathExtension()
    for bad in [
      Data(), Data("cc=4,".utf8), Data(metadata(data.count).dropLast()), metadata(data.count + 1),
    ] {
      try bad.write(to: response)
      XCTAssertTrue(try items(.pip).isEmpty)
    }
    try fm.removeItem(at: response)
    XCTAssertTrue(try items(.pip).isEmpty)
    let other = try write(metadata(data.count), "elsewhere")
    try fm.createSymbolicLink(at: response, withDestinationURL: other)
    XCTAssertTrue(try items(.pip).isEmpty)
    XCTAssertEqual(try Data(contentsOf: url), data)
  }

  func testChangedMetadataPreventsMovingOrRestoringOldBody() throws {
    let data = zip(wheel)
    let file = try pip(key, data)
    let response = file.deletingPathExtension()
    let before = try XCTUnwrap(items(.pip).first)
    try metadata(data.count).write(to: response, options: .atomic)
    XCTAssertThrowsError(try NPMCache.validate(before, home: home))
    let entry = try manager.move(items(.pip))
    XCTAssertTrue(fm.fileExists(atPath: response.path))
    try metadata(data.count).write(to: response, options: .atomic)
    XCTAssertThrowsError(try manager.restore(entry))
    XCTAssertFalse(fm.fileExists(atPath: file.path))
    XCTAssertTrue(try XCTUnwrap(manager.history().first).canRestore)
  }

  func testIdenticalWheelsAtDifferentKeysDoNotCollide() throws {
    let data = zip(wheel)
    let first = try pip(key, data)
    let other = try pip(key.dropLast() + "b", data)
    let list = try items(.pip)
    XCTAssertEqual(Set(list.map(\.id)).count, 2)
    XCTAssertEqual(Set(list.map(\.digest)).count, 1)
    XCTAssertTrue(try manager.move(list).inTrash)
    XCTAssertTrue(try items(.pip).isEmpty)
    let saved = try XCTUnwrap(manager.history().first)
    XCTAssertEqual(saved.category, .pip)
    XCTAssertFalse(try manager.restore(saved).canRestore)
    for url in [first, other] { XCTAssertEqual(try Data(contentsOf: url), data) }
  }

  func testYarnVerifiesLocatorAndPackageIncludingScope() throws {
    let path = ".yarn/berry/cache/"
    let data = zip(["node_modules/demo/package.json"])
    try write(data, path + yarn)
    try write(data, path + "demo-npm-1.0.0-deadbeef00-10c0.zip")
    try write(data, path + "demo-npm-1.0.0-235ffcf9a4-0123456789.zip")
    try write(data, "Project/.yarn/cache/" + yarn)
    try write(
      zip(["node_modules/", "node_modules/@types/", "node_modules/@types/semver/package.json"]),
      path + "@types-semver-npm-7.5.8-26073743d7-10c0.zip")
    let list = try items(.yarn)
    XCTAssertEqual(list.count, 2)
    XCTAssertTrue(list.allSatisfy { $0.category == .yarn })
    XCTAssertEqual(Set(list.compactMap(\.packageLabel)), ["demo 1.0.0", "@types/semver 7.5.8"])
    XCTAssertTrue(try manager.move(list).inTrash)
    let saved = try XCTUnwrap(manager.history().first)
    XCTAssertEqual(saved.category, .yarn)
    XCTAssertFalse(try manager.restore(saved).canRestore)
    XCTAssertEqual(try items(.yarn).map(\.id), list.map(\.id))
  }

  func testYarnSkipsFalseMarkersAndDamagedArchives() throws {
    let member = "node_modules/demo/package.json"
    let path = ".yarn/berry/cache/" + yarn
    var damaged = zip([member])
    damaged[30] ^= 1
    for data in [
      Data("PK".utf8), zip(["package.json"]), zip(["node_modules/other/package.json"]),
      zip([member, "private.txt"]), zip([member, "node_modules/demo/../private.txt"]),
      zip([member, member]), damaged, Data(zip([member]).dropLast()),
    ] {
      try write(data, path)
      XCTAssertTrue(try items(.yarn).isEmpty)
    }
  }

  func testForgedLeafAndMixedBatchesCannotStartMove() throws {
    try write(zip(["node_modules/demo/package.json"]), ".yarn/berry/cache/" + yarn)
    try pip(key, zip(wheel))
    let y = try XCTUnwrap(items(.yarn).first)
    let p = try XCTUnwrap(items(.pip).first)
    XCTAssertThrowsError(try manager.move([p, y]))
    let encoded = String(decoding: try JSONEncoder().encode(y), as: UTF8.self)
    let bad = encoded.replacingOccurrences(of: yarn, with: "../../file")
    let forged = try JSONDecoder().decode(NPMBlob.self, from: Data(bad.utf8))
    XCTAssertTrue(forged.relativePath.isEmpty)
    XCTAssertThrowsError(try NPMCache.validate(forged, home: home))
    XCTAssertThrowsError(try manager.move([forged]))
    XCTAssertTrue(try manager.history().isEmpty)
  }
}

extension AdditionalCacheTests {
  @MainActor func testYarnNeedsSelectionSpecificPnPAcknowledgementWithOrWithoutAI() async throws {
    let dir = ".yarn/berry/cache/"
    try write(zip(["node_modules/demo/package.json"]), dir + yarn)
    try write(
      zip(["node_modules/@types/semver/package.json"]),
      dir + "@types-semver-npm-7.5.8-26073743d7-10c0.zip")
    let suite = UUID().uuidString
    let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { prefs.removePersistentDomain(forName: suite) }
    let cleanup = NPMCleanup(
      home: home, trash: manager,
      sendReview: { _, text in
        XCTAssertTrue(text.contains("Plug’n’Play"))
        XCTAssertFalse(text.contains("demo"))
        XCTAssertFalse(text.contains("semver"))
        return "ALLOW CACHE"
      }, measure: { Sample(time: 1, disk: "example", total: 500, free: 100, important: nil) })
    let model = Monitor(previewPreferences: prefs, home: home.path, cleanup: cleanup)
    model.paths = [home.path]
    for reviewer in [CleanupReviewer.off, .codex] {
      model.setCleanupReviewer(reviewer)
      model.openCleanup(.yarn)
      cleanup.prepare(model, historyOnly: false)
      for _ in 0..<600 where cleanup.busy { try await Task.sleep(for: .milliseconds(5)) }
      XCTAssertEqual(cleanup.category, .yarn)
      let selected = cleanup.files
      XCTAssertEqual(selected.count, 2)
      cleanup.move(selected, model: model)
      XCTAssertFalse(cleanup.busy)
      XCTAssertNotNil(cleanup.error)
      cleanup.acknowledgeYarnRisk(Array(selected.prefix(1)), accepted: true)
      cleanup.move(selected, model: model)
      XCTAssertFalse(cleanup.busy)
      XCTAssertFalse(cleanup.yarnAcknowledged)
      XCTAssertTrue(cleanup.journal.entries.isEmpty)
      if reviewer == .codex {
        cleanup.acknowledgeYarnRisk(selected, accepted: true)
        cleanup.askForReview(.move(selected), model: model)
        for _ in 0..<600 where cleanup.reviewStatus == .waiting {
          try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertEqual(cleanup.journal.entries.first?.state, .approved)
        XCTAssertEqual(cleanup.journal.entries.first?.category, .yarn)
        XCTAssertEqual(try items(.yarn).count, 2)
        cleanup.move(selected, model: model)
        for _ in 0..<600 where cleanup.busy { try await Task.sleep(for: .milliseconds(5)) }
        XCTAssertEqual(try items(.yarn).count, 0)
        XCTAssertFalse(cleanup.yarnAcknowledged)
        let entry = try XCTUnwrap(cleanup.journal.entries.first)
        XCTAssertEqual(entry.state, .completed(bytes: entry.bytes, change: 0))
      }
      model.cleanupSheet = nil
      cleanup.close(model)
    }
  }
}
