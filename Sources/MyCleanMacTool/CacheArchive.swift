import CryptoKit
import Darwin
import Foundation

/// A leaf inside one of two fixed package caches. No archived file is ever extracted.
/// Yarn's global mirror uses slugifyLocator plus a cache key (Cache.ts).
/// pip's SafeFileCache stores a CacheControl response beside its separate .body.
enum CacheArchive: Codable, Hashable, Sendable {
  case pip(String)
  case yarn(String)

  var category: CleanupCategory {
    switch self {
    case .pip: .pip
    case .yarn: .yarn
    }
  }

  var leaf: String {
    switch self {
    case .pip(let name), .yarn(let name): name
    }
  }

  var valid: Bool {
    switch self {
    case .pip(let name):
      return name.utf8.count == 61 && name.hasSuffix(".body")
        && NPMCache.isHex(String(name.dropLast(5)), count: 56)
    case .yarn(let name):
      return name.utf8.count <= 255 && name.utf8.allSatisfy { $0 < 128 }
        && name.wholeMatch(of: Self.yarnPattern) != nil
    }
  }

  private static let yarnPattern =
    #/(@?[a-z0-9][a-z0-9._-]*)-npm-([0-9]+\.[0-9]+\.[0-9]+(?:-[a-zA-Z0-9.-]+)?)-([0-9a-f]{10})(?:-([0-9]{1,3}(?:c[0-9])?|[0-9a-f]{10}))?\.zip/#

  private func yarnPackage(_ entry: String, digest: String) -> String? {
    guard entry.hasPrefix("node_modules/"), entry.hasSuffix("/package.json"),
      let match = leaf.wholeMatch(of: Self.yarnPattern)
    else { return nil }
    let parts = entry.dropFirst("node_modules/".count).dropLast("/package.json".count)
      .split(separator: "/", omittingEmptySubsequences: false)
    guard parts.count == (parts.first?.hasPrefix("@") == true ? 2 : 1),
      parts.joined(separator: "-") == match.1
    else { return nil }
    let ident = parts.joined().drop(while: { $0 == "@" })
    let key = NPMCache.hex(SHA512.hash(data: Data(ident.utf8))) + "npm:" + match.2
    guard NPMCache.hex(SHA512.hash(data: Data(key.utf8))).prefix(10) == match.3 else { return nil }
    if let checksum = match.4, checksum.count == 10, checksum != digest.prefix(10) { return nil }
    return "node_modules/" + parts.joined(separator: "/") + "/"
  }

  /// Accept only a bounded, single-disk ZIP with a central directory and matching
  /// local entries for the package markers. Skip ZIP64, encryption and comments.
  func check(fd: Int32, size: Int64, digest: String, cancellable: Bool) throws -> String {
    let invalid = NPMCache.invalid
    guard valid, size >= 22 else { throw invalid }
    let end = try Self.read(fd, size - 22, 22)
    let count = end.le16(10)
    let length = end.le32(12)
    let offset = end.le32(16)
    guard end.le32(0) == 0x0605_4b50, end.le32(4) == 0, end.le16(20) == 0,
      (1..<65535).contains(count), count == end.le16(8),
      length <= 16 * 1024 * 1024, offset + length == size - 22, offset >= 30
    else { throw invalid }
    let index = try Self.read(fd, Int64(offset), length)
    var position = 0
    var names = Set<String>()
    var wheel = Set<String>()
    var package: String?
    var startsAtZero = false
    for _ in 0..<count {
      if cancellable { try Task.checkCancellation() }
      guard position + 46 <= length, index.le32(position) == 0x0201_4b50,
        index.le16(position + 8) & 1 == 0, [0, 8].contains(index.le16(position + 10)),
        index.le16(position + 34) == 0
      else { throw invalid }
      let start = position + 46
      let end = start + index.le16(position + 28)
      let next = end + index.le16(position + 30) + index.le16(position + 32)
      let local = index.le32(position + 42)
      let compressed = index.le32(position + 20)
      guard next <= length, local + 30 + compressed <= offset,
        let path = String(bytes: index[start..<end], encoding: .utf8),
        !path.isEmpty, !path.hasPrefix("/"), !path.contains("\\"), !path.utf8.contains(0),
        !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }),
        names.insert(path).inserted
      else { throw invalid }
      startsAtZero = startsAtZero || local == 0
      let marker: Bool
      switch self {
      case .pip:
        marker =
          path.wholeMatch(
            of: #/[a-zA-Z0-9_.]+-[0-9][a-zA-Z0-9_.!+]*\.dist-info\/(WHEEL|METADATA|RECORD)/#) != nil
        if marker { wheel.insert(String(path.prefix(while: { $0 != "/" }))) }
      case .yarn:
        let prefix = yarnPackage(path, digest: digest)
        marker = prefix != nil
        if let prefix { package = prefix }
      }
      if marker || local == 0 {
        let header = try Self.read(fd, Int64(local), 30 + end - start)
        guard header.le32(0) == 0x0403_4b50, header.le16(26) == end - start,
          header.le16(6) == index.le16(position + 8),
          header.le16(8) == index.le16(position + 10),
          header.dropFirst(30).elementsEqual(index[start..<end]),
          local + header.count + header.le16(28) + compressed <= offset,
          !marker || (compressed > 0 && index.le32(position + 24) > 0)
        else { throw invalid }
      }
      position = next
    }
    guard startsAtZero, position == length else { throw invalid }
    switch self {
    case .pip:
      guard wheel.count == 1, let info = wheel.first,
        ["METADATA", "WHEEL", "RECORD"].allSatisfy({ names.contains(info + "/" + $0) })
      else { throw invalid }
      return info.dropLast(".dist-info".count).replacingOccurrences(of: "-", with: " ")
    case .yarn:
      guard let prefix = package, let match = leaf.wholeMatch(of: Self.yarnPattern),
        names.allSatisfy({
          $0.hasPrefix(prefix) || ($0.hasSuffix("/") && prefix.hasPrefix($0))
        })
      else { throw invalid }
      let name = prefix.dropFirst("node_modules/".count).dropLast()
      return String(name) + " " + match.2
    }
  }

  static func read(_ fd: Int32, _ offset: Int64, _ count: Int) throws -> [UInt8] {
    guard count > 0 else { throw NPMCache.invalid }
    var data = [UInt8](repeating: 0, count: count)
    let bytes = data.withUnsafeMutableBytes { pread(fd, $0.baseAddress, count, offset) }
    guard bytes == count else { throw NPMCache.invalid }
    return data
  }
}

extension Array where Element == UInt8 {
  fileprivate func le16(_ i: Int) -> Int { Int(self[i]) | Int(self[i + 1]) << 8 }
  fileprivate func le32(_ i: Int) -> Int { le16(i) | le16(i + 2) << 16 }
}

/// Parse the header map at the start of CacheControl's version 4 MessagePack record.
/// Only accept an empty internal body, a binary HTTP 200 response and exact length.
struct PipMetadata {
  let data: [UInt8]
  private var i = 0
  init(_ data: [UInt8]) { self.data = data }

  mutating func check(length: Int64) throws {
    let prefix = Array("cc=4,".utf8) + [0x82, 0xa8] + Array("response".utf8)
    guard data.starts(with: prefix) else { throw NPMCache.invalid }
    i = prefix.count
    guard try byte() == 0x86, try string() == "body", try byte() == 0xc4, try byte() == 0,
      try string() == "headers"
    else { throw NPMCache.invalid }
    let code = try byte()
    let count: Int
    switch code {
    case 0x80...0x8f: count = code - 0x80
    case 0xde: count = try byte() * 256 + byte()
    default: throw NPMCache.invalid
    }
    guard count <= 256 else { throw NPMCache.invalid }
    var headers: [String: String] = [:]
    for _ in 0..<count {
      let key = try string().lowercased()
      guard headers[key] == nil else { throw NPMCache.invalid }
      headers[key] = try string()
    }
    guard try string() == "status", try byte() == 0xcc, try byte() == 200,
      try string() == "version", try byte() <= 0x7f,
      try string() == "reason", try string() == "OK",
      try string() == "decode_content", try [0xc2, 0xc3].contains(byte()),
      try string() == "vary", try byte() == 0x80, i == data.count,
      headers["content-length"] == String(length),
      let type = headers["content-type"]?.lowercased(),
      ["application/octet-stream", "binary/octet-stream", "application/zip"].contains(type)
    else { throw NPMCache.invalid }
  }

  private mutating func byte() throws -> Int {
    guard i < data.count else { throw NPMCache.invalid }
    defer { i += 1 }
    return Int(data[i])
  }

  private mutating func string() throws -> String {
    let code = try byte()
    let size: Int
    switch code {
    case 0xa0...0xbf: size = code - 0xa0
    case 0xd9: size = try byte()
    case 0xda: size = try byte() * 256 + byte()
    default: throw NPMCache.invalid
    }
    guard i + size <= data.count, let value = String(bytes: data[i..<(i + size)], encoding: .utf8)
    else { throw NPMCache.invalid }
    i += size
    return value
  }
}
