import CryptoKit
import Darwin
import Foundation

/// A verified cache object. Paths from a stored plan must never become arbitrary destinations.
struct NPMBlob: Codable, Hashable, Identifiable, Sendable {
  let digest: String
  let bytes: Int64
  let device: dev_t
  let inode: ino_t
  fileprivate let file: ObjectStamp
  fileprivate let changed: InstantStamp
  fileprivate let directories: [DirectoryStamp]

  var id: String { digest }
  var relativePath: String {
    guard NPMCache.isHex(digest, count: 128) else { return "" }
    return (components + [String(digest.dropFirst(4))]).joined(separator: "/")
  }

  fileprivate var components: [String] {
    NPMCache.root + [String(digest.prefix(2)), String(digest.dropFirst(2).prefix(2))]
  }
}

enum NPMCache {
  fileprivate static let root = [".npm", "_cacache", "content-v2", "sha512"]
  private static let digits = Array("0123456789abcdef".utf8)
  fileprivate static var invalid: Problem {
    Problem("Nie potwierdzono tożsamości, dostępności lub zawartości pliku npm. Ponów sprawdzenie.")
  }

  fileprivate static func isHex(_ text: String, count: Int) -> Bool {
    text.utf8.count == count
      && text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
  }

  static func inventory(home: URL) throws -> [NPMBlob] {
    try Task.checkCancellation()
    var base = try Directory(home)
    for name in root {
      guard let child = try base.child(name) else { return [] }
      base = child
    }
    var result = [NPMBlob]()
    try base.eachName(length: 2) { first in
      guard let folder = try base.child(first) else { return }
      try folder.eachName(length: 2) { second in
        guard let parent = try folder.child(second) else { return }
        try parent.eachName(length: 124) { name in
          // Unknown files, locked objects and invalid content are not part of this plan.
          do {
            let item = try inspect(parent: parent, name: name, digest: first + second + name) { $0 }
            result.append(item)
          } catch is Problem { return }
        }
        try parent.checkLocation()
      }
      try folder.checkLocation()
    }
    try base.checkLocation()
    try Task.checkCancellation()
    return result.sorted { $0.bytes == $1.bytes ? $0.digest < $1.digest : $0.bytes > $1.bytes }
  }

  static func validate(_ blob: NPMBlob, home: URL) throws {
    try withVerifiedSource(blob, home: home) { _, _ in }
  }

  static func validateMoved(_ blob: NPMBlob, at url: URL) throws {
    try withVerifiedMoved(blob, at: url) { _, _ in }
  }

  static func withVerifiedSource<T>(
    _ blob: NPMBlob, home: URL, _ body: (Int32, String) throws -> T
  ) throws -> T {
    let parent = try originalParent(blob, home: home)
    let name = String(blob.digest.dropFirst(4))
    return try inspect(parent: parent, name: name, digest: blob.digest) { current in
      guard current == blob else { throw invalid }
      return try body(parent.fd, name)
    }
  }

  static func withVerifiedMoved<T>(
    _ blob: NPMBlob, at url: URL, checkingCancellation: Bool = true,
    _ body: (Int32, String) throws -> T
  ) throws -> T {
    if checkingCancellation { try Task.checkCancellation() }
    guard isHex(blob.digest, count: 128), url.isFileURL,
      !url.hasDirectoryPath, !url.path.utf8.contains(0)
    else { throw invalid }
    let parent = try Directory(url.deletingLastPathComponent())
    let name = url.lastPathComponent
    guard !name.isEmpty, ![".", "..", "/"].contains(name), !name.contains("/") else {
      throw invalid
    }
    return try inspect(
      parent: parent, name: name, digest: blob.digest, checkingCancellation: checkingCancellation
    ) { current in
      // An exclusive rename changes ctime and the parent, but not the object or its contents.
      guard blob.device == current.device, blob.inode == current.inode,
        blob.bytes == current.bytes, blob.file == current.file
      else { throw invalid }
      return try body(parent.fd, name)
    }
  }

  static func withOriginalParent<T>(
    _ blob: NPMBlob, home: URL, checkingCancellation: Bool = true,
    _ body: (Int32, String) throws -> T
  ) throws -> T {
    let directory = try originalParent(blob, home: home, checkingCancellation: checkingCancellation)
    return try withExtendedLifetime(directory) {
      try body(directory.fd, String(blob.digest.dropFirst(4)))
    }
  }

  private static func originalParent(_ blob: NPMBlob, home: URL, checkingCancellation: Bool = true)
    throws -> Directory
  {
    if checkingCancellation { try Task.checkCancellation() }
    guard isHex(blob.digest, count: 128) else { throw invalid }
    var folder = try Directory(home)
    for name in blob.components {
      guard let child = try folder.child(name) else { throw invalid }
      folder = child
    }
    guard folder.chain == blob.directories else { throw invalid }
    try folder.checkLocation()
    if checkingCancellation { try Task.checkCancellation() }
    return folder
  }

  // The advisory lock stays held through the caller's rename. The caller must use an
  // exclusive rename and revalidate the destination too: a lock does not pin a filename.
  private static func inspect<T>(
    parent: Directory, name: String, digest: String, checkingCancellation: Bool = true,
    _ body: (NPMBlob) throws -> T
  ) throws -> T {
    if checkingCancellation { try Task.checkCancellation() }
    var initial = stat()
    guard fstatat(parent.fd, name, &initial, AT_SYMLINK_NOFOLLOW) == 0,
      initial.st_dev == parent.device, initial.st_mode & S_IFMT == S_IFREG,
      initial.st_uid == geteuid(), initial.st_nlink == 1, initial.st_size > 0,
      initial.st_flags & blockedFlags == 0
    else { throw invalid }
    let fd = openat(parent.fd, name, O_RDONLY | O_NOFOLLOW | O_EXLOCK | O_NONBLOCK | O_CLOEXEC)
    guard fd >= 0 else { throw invalid }
    defer { close(fd) }
    var info = stat()
    guard fstat(fd, &info) == 0, same(initial, info) else { throw invalid }

    var hash = SHA512()
    var buffer = [UInt8](repeating: 0, count: min(262144, Int(initial.st_size)))
    var remaining = initial.st_size
    while remaining > 0 {
      if checkingCancellation { try Task.checkCancellation() }
      let count = buffer.withUnsafeMutableBytes { raw in
        read(fd, raw.baseAddress!, min(raw.count, Int(remaining)))
      }
      if count < 0 && errno == EINTR { continue }
      guard count > 0 else { throw invalid }
      buffer.withUnsafeBytes {
        hash.update(bufferPointer: UnsafeRawBufferPointer(rebasing: $0[..<count]))
      }
      remaining -= off_t(count)
    }
    var expected = digest.utf8.makeIterator()
    for byte in hash.finalize() {
      guard expected.next() == digits[Int(byte >> 4)], expected.next() == digits[Int(byte & 15)]
      else { throw invalid }
    }
    guard expected.next() == nil, fstat(fd, &info) == 0, same(initial, info) else { throw invalid }
    try parent.checkLocation()
    if checkingCancellation { try Task.checkCancellation() }
    guard fstatat(parent.fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0, same(initial, info)
    else { throw invalid }
    return try body(
      NPMBlob(
        digest: digest, bytes: info.st_size, device: info.st_dev, inode: info.st_ino,
        file: ObjectStamp(info), changed: InstantStamp(info.st_ctimespec), directories: parent.chain
      ))
  }

  private static func same(_ lhs: stat, _ rhs: stat) -> Bool {
    lhs.st_dev == rhs.st_dev && lhs.st_ino == rhs.st_ino && lhs.st_nlink == rhs.st_nlink
      && lhs.st_size == rhs.st_size && ObjectStamp(lhs) == ObjectStamp(rhs)
      && InstantStamp(lhs.st_ctimespec) == InstantStamp(rhs.st_ctimespec)
  }
}

private let blockedFlags = UInt32(SF_DATALESS | SF_IMMUTABLE | SF_APPEND | UF_IMMUTABLE | UF_APPEND)

private struct InstantStamp: Codable, Hashable, Sendable {
  let seconds: Int
  let nanos: Int
  init(_ value: timespec) {
    seconds = value.tv_sec
    nanos = value.tv_nsec
  }
}

private struct ObjectStamp: Codable, Hashable, Sendable {
  let mode: mode_t
  let flags: UInt32
  let owner: uid_t
  let modified: InstantStamp
  let created: InstantStamp
  init(_ info: stat) {
    mode = info.st_mode
    flags = info.st_flags
    owner = info.st_uid
    modified = InstantStamp(info.st_mtimespec)
    created = InstantStamp(info.st_birthtimespec)
  }
}

private struct DirectoryStamp: Codable, Hashable, Sendable {
  let inode: ino_t
  let created: InstantStamp
  init(_ info: stat) {
    inode = info.st_ino
    created = InstantStamp(info.st_birthtimespec)
  }
}

private final class Directory {
  let fd: Int32
  let device: dev_t
  let chain: [DirectoryStamp]
  private let path: String
  private static let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC

  init(_ url: URL) throws {
    let path = url.path
    guard url.isFileURL, path.hasPrefix("/"), !path.utf8.contains(0),
      !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
    else { throw NPMCache.invalid }
    let fd = open(path, Self.flags)
    guard fd >= 0 else { throw NPMCache.invalid }
    var info = stat()
    var fs = statfs()
    guard fstat(fd, &info) == 0, fstatfs(fd, &fs) == 0,
      fs.f_flags & UInt32(MNT_LOCAL) != 0, info.st_uid == geteuid(),
      info.st_flags & blockedFlags == 0
    else {
      close(fd)
      throw NPMCache.invalid
    }
    self.fd = fd
    self.path = path
    device = info.st_dev
    chain = [DirectoryStamp(info)]
  }

  private init(parent: Directory, name: String, fd: Int32, info: stat) {
    self.fd = fd
    path = parent.path + "/" + name
    device = parent.device
    chain = parent.chain + [DirectoryStamp(info)]
  }

  deinit { close(fd) }

  func child(_ name: String) throws -> Directory? {
    var info = stat()
    guard fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else {
      if errno == ENOENT { return nil }
      throw NPMCache.invalid
    }
    guard info.st_dev == device, info.st_mode & S_IFMT == S_IFDIR,
      info.st_flags & blockedFlags == 0, info.st_uid == geteuid()
    else { return nil }
    let next = openat(fd, name, Self.flags)
    guard next >= 0 else { throw NPMCache.invalid }
    var current = stat()
    guard fstat(next, &current) == 0, current.st_dev == device,
      DirectoryStamp(current) == DirectoryStamp(info),
      fstatat(next, ".git", &current, AT_SYMLINK_NOFOLLOW) != 0, errno == ENOENT
    else {
      close(next)
      throw NPMCache.invalid
    }
    return Directory(parent: self, name: name, fd: next, info: info)
  }

  func checkLocation() throws {
    let fd = open(path, Self.flags)
    guard fd >= 0 else { throw NPMCache.invalid }
    defer { close(fd) }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_dev == device,
      DirectoryStamp(info) == chain.last
    else { throw NPMCache.invalid }
  }

  func eachName(length: Int, _ body: (String) throws -> Void) throws {
    let copy = dup(fd)
    guard copy >= 0 else { throw NPMCache.invalid }
    guard let stream = fdopendir(copy) else {
      close(copy)
      throw NPMCache.invalid
    }
    defer { closedir(stream) }
    while true {
      try Task.checkCancellation()
      errno = 0
      guard let entry = readdir(stream) else {
        if errno != 0 { throw NPMCache.invalid }
        return
      }
      guard Int(entry.pointee.d_namlen) == length else { continue }
      let name = withUnsafePointer(to: &entry.pointee.d_name) {
        $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) {
          String(validatingUTF8: $0)
        }
      }
      guard let name, NPMCache.isHex(name, count: length) else { continue }
      try body(name)
    }
  }
}
