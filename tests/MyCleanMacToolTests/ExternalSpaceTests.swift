import AppKit
import Combine
import DiskArbitration
import XCTest

@testable import MyCleanMacTool

final class ExternalSpaceTests: XCTestCase {
  private let disk = ExternalVolume(
    id: "BD0CCA1B-38CF-403B-9BEA-67170F86CF2E", name: "Archiwum",
    url: URL(fileURLWithPath: "/fixture/Archiwum", isDirectory: true))

  func testMetadataRequiresExternalMountedStorageWithAnIdentifier() throws {
    let properties: [String: Any] = [
      kDADiskDescriptionVolumeUUIDKey as String: try XCTUnwrap(
        CFUUIDCreateFromString(nil, disk.id as CFString)),
      kDADiskDescriptionVolumePathKey as String: disk.url,
      kDADiskDescriptionVolumeNameKey as String: disk.name,
      kDADiskDescriptionDeviceInternalKey as String: false,
    ]
    XCTAssertEqual(ExternalVolume.fromDescription(properties as NSDictionary), disk)
    for (key, value) in [
      (kDADiskDescriptionVolumeNetworkKey, true as Any),
      (kDADiskDescriptionDeviceInternalKey, true as Any),
      (kDADiskDescriptionDeviceProtocolKey, "Disk Image" as Any),
      (kDADiskDescriptionVolumeUUIDKey, NSNull() as Any),
      (kDADiskDescriptionVolumePathKey, NSNull() as Any),
    ] {
      var changed = properties
      changed[key as String] = value
      XCTAssertNil(ExternalVolume.fromDescription(changed as NSDictionary))
    }
  }

  func testFolderAndResultRequireBothIdentityAndCurrentMountPoint() {
    let path = disk.url.path
    XCTAssertTrue(disk.matches(disk.id, path: path))
    XCTAssertTrue(disk.matches(disk.id.lowercased(), path: path + "/Album"))
    XCTAssertFalse(disk.matches("inny", path: path))
    XCTAssertFalse(disk.matches(disk.id, path: path + " 2/Album"))
    XCTAssertFalse(disk.matches(disk.id, path: path + "/../Inny"))
    XCTAssertFalse(disk.matches(disk.id, path: "Album"))
    let replacement = ExternalVolume(id: "inny", name: disk.name, url: disk.url)
    XCTAssertTrue(disk.accepts(disk.url, mounted: [disk]))
    XCTAssertFalse(disk.accepts(disk.url, mounted: []))
    XCTAssertFalse(disk.accepts(disk.url, mounted: [replacement]))
  }

  func testDuplicateMountIdentityOrPathIsAmbiguousButMatchingDisplayNamesAreAllowed() {
    let otherURL = URL(fileURLWithPath: "/fixture/Archiwum 2", isDirectory: true)
    let clone = ExternalVolume(id: disk.id.lowercased(), name: "Kopia", url: otherURL)
    let sharedPath = ExternalVolume(id: "inny", name: "Inny", url: disk.url)
    let second = ExternalVolume(id: "inny", name: disk.name, url: otherURL)
    XCTAssertTrue(ExternalVolume.unambiguous([disk, clone]).isEmpty)
    XCTAssertTrue(ExternalVolume.unambiguous([disk, sharedPath]).isEmpty)
    XCTAssertEqual(Set(ExternalVolume.unambiguous([disk, second])), [disk, second])
  }

  @MainActor
  func testMountRenameAndUnmountUseOnlySimulatedEvents() async {
    let volumes = ExternalVolumes()
    XCTAssertTrue(volumes.items.isEmpty)
    let renamed = ExternalVolume(
      id: disk.id, name: "Nowa nazwa",
      url: URL(fileURLWithPath: "/fixture/Nowa nazwa", isDirectory: true))
    let source = FakeDrives()
    let center = NotificationCenter()
    let ready = expectation(description: "Initial observation")
    volumes.observe(center: center) {
      source.read(first: ready)
    }
    await fulfillment(of: [ready], timeout: 2)
    for (event, expected) in [
      (NSWorkspace.didMountNotification, [disk]),
      (NSWorkspace.didRenameVolumeNotification, [renamed]),
      (NSWorkspace.didUnmountNotification, []),
    ] {
      source.update(expected)
      let changed = expectation(description: event.rawValue)
      let subscription = volumes.$items.dropFirst().first().sink { items in
        XCTAssertEqual(items, expected)
        changed.fulfill()
      }
      center.post(name: event, object: nil)
      await fulfillment(of: [changed], timeout: 2)
      subscription.cancel()
    }
  }

  func testWrongVolumeStopsFolderAndArchiveScansBeforeTraversal() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: root) }
    let file = root.appendingPathComponent("fixture.txt")
    try Data("fixture".utf8).write(to: file)
    let expected = try Scanner.volume(root.path)
    for archive in [false, true] {
      XCTAssertThrowsError(
        try Scanner.scan(
          root.path, archive: archive, expectedVolume: "different-volume",
          folder: { _ in XCTFail("Unexpected traversal") }))
      let (report, plan) = try Scanner.scan(
        root.path, archive: archive, expectedVolume: expected.lowercased())
      XCTAssertEqual(report.volume, expected)
      XCTAssertEqual(plan?.volume, archive ? expected : nil)
    }
    XCTAssertEqual(try Data(contentsOf: file), Data("fixture".utf8))
  }
}

private final class FakeDrives: @unchecked Sendable {
  private let lock = NSLock()
  private var drives: [ExternalVolume] = []
  private var initial = true

  func read(first: XCTestExpectation) -> [ExternalVolume] {
    lock.withLock {
      if initial {
        initial = false
        first.fulfill()
      }
      return drives
    }
  }

  func update(_ items: [ExternalVolume]) {
    lock.withLock { drives = items }
  }
}
