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

  // These optional fields are absent from version 1 npm manifests.
  fileprivate let archive: CacheArchive?
  fileprivate let metadata: MetadataStamp?
  // Display only. Never used to build a source, staging or restore path.
  let packageLabel: String?

  var category: CleanupCategory { archive?.category ?? .npm }
  var id: String { stageName }
  var stageName: String {
    guard archive != nil else { return digest }
    return NPMCache.hex(SHA512.hash(data: Data(relativePath.utf8)))
  }

  var relativePath: String {
    guard NPMCache.isHex(digest, count: 128), archive?.valid != false,
      (category == .pip) == (metadata != nil)
    else { return "" }
    return (components + [leaf]).joined(separator: "/")
  }

  fileprivate var leaf: String { archive?.leaf ?? String(digest.dropFirst(4)) }

  fileprivate var components: [String] {
    switch category {
    case .npm: category.root + [String(digest.prefix(2)), String(digest.dropFirst(2).prefix(2))]
    case .pip: category.root + leaf.prefix(5).map(String.init)
    case .yarn: category.root
    }
  }
}

private struct MetadataStamp: Codable, Hashable, Sendable {
  let inode: ino_t
  let file: ObjectStamp
  let changed: InstantStamp
  let digest: String
}

enum NPMCache {
  static func hex(_ digest: SHA512.Digest) -> String {
    let digits = Array("0123456789abcdef".utf8)
    return String(
      decoding: digest.flatMap { [digits[Int($0 >> 4)], digits[Int($0 & 15)]] }, as: UTF8.self)
  }

  static var invalid: Problem {
    Problem("Nie potwierdzono tożsamości, dostępności lub zawartości pliku. Ponów sprawdzenie.")
  }

  static func isHex(_ text: String, count: Int) -> Bool {
    text.utf8.count == count
      && text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
  }

  static func inventory(home: URL, category: CleanupCategory = .npm) throws -> [NPMBlob] {
    try Task.checkCancellation()
    var base = try Directory(home)
    for name in category.root {
      guard let child = try base.child(name) else { return [] }
      base = child
    }
    var result = [NPMBlob]()
    func collect(_ folder: Directory, _ prefix: String) throws {
      let depth = category == .npm ? 4 : category == .pip ? 5 : 0
      if prefix.count < depth {
        let width = category == .npm ? 2 : 1
        try folder.eachName(hexLength: width) { part in
          if let next = try folder.child(part) { try collect(next, prefix + part) }
        }
      } else {
        try folder.eachName(hexLength: category == .npm ? 124 : nil) { name in
          let archive: CacheArchive?
          switch category {
          case .npm: archive = nil
          case .pip:
            guard name.hasPrefix(prefix) else { return }
            archive = .pip(name)
          case .yarn: archive = .yarn(name)
          }
          guard archive?.valid != false else { return }
          do {
            try inspect(parent: folder, name: name, archive: archive) { item in
              if category != .npm || item.digest == prefix + name { result.append(item) }
            }
          } catch is Problem { return }
        }
      }
      try folder.checkLocation()
    }
    try collect(base, "")
    try Task.checkCancellation()
    return result.sorted { $0.bytes == $1.bytes ? $0.id < $1.id : $0.bytes > $1.bytes }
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
    let name = blob.leaf
    return try inspect(parent: parent, name: name, archive: blob.archive) { current in
      guard current == blob else { throw invalid }
      return try body(parent.fd, name)
    }
  }

  static func withVerifiedMoved<T>(
    _ blob: NPMBlob, at url: URL, checkingCancellation: Bool = true,
    _ body: (Int32, String) throws -> T
  ) throws -> T {
    if checkingCancellation { try Task.checkCancellation() }
    guard !blob.relativePath.isEmpty, url.isFileURL,
      !url.hasDirectoryPath, !url.path.utf8.contains(0)
    else { throw invalid }
    let parent = try Directory(url.deletingLastPathComponent())
    let name = url.lastPathComponent
    guard !name.isEmpty, ![".", "..", "/"].contains(name), !name.contains("/") else {
      throw invalid
    }
    return try inspect(
      parent: parent, name: name, archive: blob.archive, moved: true,
      checkingCancellation: checkingCancellation
    ) { current in
      // An exclusive rename changes ctime and the parent, but not the object or its contents.
      guard blob.digest == current.digest, blob.device == current.device,
        blob.inode == current.inode,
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
    return try withMetadata(directory, archive: blob.archive, length: blob.bytes) { stamp in
      guard stamp == blob.metadata else { throw invalid }
      return try withExtendedLifetime(directory) { try body(directory.fd, blob.leaf) }
    }
  }

  private static func originalParent(_ blob: NPMBlob, home: URL, checkingCancellation: Bool = true)
    throws -> Directory
  {
    if checkingCancellation { try Task.checkCancellation() }
    guard !blob.relativePath.isEmpty else { throw invalid }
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

  // Hold a second advisory lock on the matching response while the body is
  // moved or put back. A newer response must never inherit an older body.
  private static func withMetadata<T>(
    _ parent: Directory, archive: CacheArchive?, length: Int64,
    _ body: (MetadataStamp?) throws -> T
  ) throws -> T {
    guard case .pip(let name) = archive else { return try body(nil) }
    return try locked(parent, name: String(name.dropLast(5))) { fd, info, recheck in
      guard info.st_size <= 262144 else { throw invalid }
      let data = try CacheArchive.read(fd, 0, Int(info.st_size))
      var response = PipMetadata(data)
      try response.check(length: length)
      let stamp = MetadataStamp(
        inode: info.st_ino, file: ObjectStamp(info),
        changed: InstantStamp(info.st_ctimespec), digest: hex(SHA512.hash(data: Data(data))))
      try recheck()
      return try body(stamp)
    }
  }

  private static func inspect<T>(
    parent: Directory, name: String, archive: CacheArchive?, moved: Bool = false,
    checkingCancellation: Bool = true, _ body: (NPMBlob) throws -> T
  ) throws -> T {
    if checkingCancellation { try Task.checkCancellation() }
    return try locked(parent, name: name) { fd, info, recheck in
      let digest = try contentHash(fd, info.st_size, checkingCancellation)
      let label = try archive?.check(
        fd: fd, size: info.st_size, digest: digest, cancellable: checkingCancellation)
      return try withMetadata(parent, archive: moved ? nil : archive, length: info.st_size) {
        stamp in
        if checkingCancellation { try Task.checkCancellation() }
        try recheck()
        return try body(
          NPMBlob(
            digest: digest, bytes: info.st_size, device: info.st_dev, inode: info.st_ino,
            file: ObjectStamp(info), changed: InstantStamp(info.st_ctimespec),
            directories: parent.chain, archive: archive, metadata: stamp, packageLabel: label))
      }
    }
  }

  // The advisory lock stays held through the caller's rename. The caller must use an
  // exclusive rename and revalidate the destination too: a lock does not pin a filename.
  private static func locked<T>(
    _ parent: Directory, name: String, prepare: (Int32, stat, () throws -> Void) throws -> T
  ) throws -> T {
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

    return try prepare(fd, info) {
      guard fstat(fd, &info) == 0, same(initial, info) else { throw invalid }
      try parent.checkLocation()
      guard fstatat(parent.fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0, same(initial, info)
      else { throw invalid }
    }
  }

  private static func contentHash(_ fd: Int32, _ length: Int64, _ checkingCancellation: Bool) throws
    -> String
  {
    var hash = SHA512()
    var buffer = [UInt8](repeating: 0, count: min(262144, Int(length)))
    var remaining = length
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
    return hex(hash.finalize())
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

  func eachName(hexLength: Int?, _ body: (String) throws -> Void) throws {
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
      if let hexLength, Int(entry.pointee.d_namlen) != hexLength { continue }
      let name = withUnsafePointer(to: &entry.pointee.d_name) {
        $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) {
          String(validatingUTF8: $0)
        }
      }
      guard let name else { continue }
      if let hexLength, !NPMCache.isHex(name, count: hexLength) { continue }
      try body(name)
    }
  }
}
