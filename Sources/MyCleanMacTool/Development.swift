import Foundation

struct DevGroup: Codable, Identifiable {
  let name: String
  var bytes: Int64 = 0
  var count = 0
  var largest = [Entry]()
  var id: String { name }

  mutating func add(_ entry: Entry) {
    bytes += entry.bytes
    count += 1
    largest.append(entry)
    if largest.count >= 100 { trim() }
  }
  mutating func trim() {
    largest = Array(
      largest.sorted {
        $0.bytes == $1.bytes ? $0.path < $1.path : $0.bytes > $1.bytes
      }.prefix(30))
  }
}

struct DevIndex {
  static let trees = "Git worktree"
  static let docker = "Docker • dysk maszyny"
  private struct Frame {
    var start: Int64
    var files: Int
    var group: String?
    var insideGroup: Bool
    var worktree = false
  }
  private var frames = [Frame]()
  private var totals = [String: DevGroup]()
  private static let names = [
    "node_modules": "Node • node_modules", ".npm": "npm • cache", ".pnpm-store": "pnpm • magazyn",
    ".yarn": "Yarn", ".git": "Git • dane repozytoriów", ".venv": "Python • .venv",
    ".build": "Swift • .build", "DerivedData": "Xcode • DerivedData",
    "CoreSimulator": "Xcode • symulatory", ".next": "Next.js • .next", ".turbo": "Turborepo",
    ".gradle": "Gradle", ".m2": "Maven", ".cargo": "Rust • Cargo", ".nuget": "NuGet",
    ".ollama": "Ollama", ".bun": "Bun",
  ]

  // Directory totals come from the traversal's running counters. Never walk a project twice.
  mutating func enter(_ depth: Int, name: String, bytes: Int64, files: Int) {
    let enclosed = depth > 0 && frames[depth - 1].insideGroup
    let group = enclosed ? nil : Self.names[name]
    let frame = Frame(
      start: bytes, files: files, group: group, insideGroup: enclosed || group != nil)
    if depth < frames.count { frames[depth] = frame } else { frames.append(frame) }
  }
  mutating func leave(_ depth: Int, path: UnsafePointer<CChar>, bytes: Int64, files: Int) {
    guard depth < frames.count else { return }
    let frame = frames[depth]
    guard frame.group != nil || frame.worktree else { return }
    let e = Entry(
      path: String(cString: path), bytes: bytes - frame.start, files: files - frame.files)
    if let group = frame.group { totals[group, default: DevGroup(name: group)].add(e) }
    if frame.worktree { totals[Self.trees, default: DevGroup(name: Self.trees)].add(e) }
  }

  mutating func file(
    _ depth: Int, path: UnsafePointer<CChar>, name: UnsafePointer<CChar>, info: stat
  ) {
    guard depth > 0, depth <= frames.count else { return }
    if name.pointee == 68 && (strcmp(name, "Docker.raw") == 0 || strcmp(name, "Docker.qcow2") == 0)
    {
      let e = Entry(path: String(cString: path), bytes: Int64(info.st_blocks) * 512, files: 1)
      totals[Self.docker, default: DevGroup(name: Self.docker)].add(e)
    } else if name.pointee == 46 && strcmp(name, ".git") == 0 && info.st_size > 8
      && info.st_size <= 4096
    {
      // Only inspect the small Git pointer. Do not follow it or invoke Git in an untrusted tree.
      let fd = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
      guard fd >= 0 else { return }
      defer { close(fd) }
      var current = stat()
      guard fstat(fd, &current) == 0, current.st_dev == info.st_dev, current.st_ino == info.st_ino,
        current.st_mode & S_IFMT == S_IFREG
      else { return }
      var data = [UInt8](repeating: 0, count: Int(info.st_size))
      let n = read(fd, &data, Int(info.st_size))
      guard n == data.count else { return }
      let line = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .newlines)
      if line.hasPrefix("gitdir: "), !line.contains("\n"),
        line.split(separator: "/").dropLast().last == "worktrees"
      {
        frames[depth - 1].worktree = true
      }
    }
  }

  func result() -> [DevGroup] {
    totals.values.map { group in
      var copy = group
      copy.trim()
      return copy
    }.sorted { $0.bytes > $1.bytes }
  }
}

extension Snapshot {
  var development: [DevGroup] {
    var groups = [String: DevGroup]()
    for report in reports {
      for g in report.development ?? [] {
        groups[g.name, default: DevGroup(name: g.name)].count += g.count
        groups[g.name]?.bytes += g.bytes
        groups[g.name]?.largest.append(contentsOf: g.largest)
        groups[g.name]?.trim()
      }
    }
    return groups.values.sorted { $0.bytes > $1.bytes }
  }
}
