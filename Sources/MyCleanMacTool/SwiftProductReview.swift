import Darwin
import Foundation

/// A second look at one Auto Care estimate. This never grants eligibility for removal.
struct SwiftProductReview: Sendable {
  let summary: String
  let details: [String]

  static func inspect(_ root: String) throws -> Self {
    try inspect(root, scope: AccessScope(home: NSHomeDirectory(), enabled: []))
  }

  static func canInspect(_ root: String, scope: AccessScope) -> Bool {
    guard scope.home.hasPrefix("/"), root.hasPrefix(scope.home + "/"), root.hasSuffix("/.build"),
      root.utf8.count < MAXPATHLEN, !root.utf8.contains(0)
    else { return false }
    var local = scope
    local.enabled.subtract([.cloud, .icloud])
    let parts = root.split(separator: "/", omittingEmptySubsequences: false).dropFirst()
    return local.excluded(root) == nil
      && parts.allSatisfy {
        !$0.isEmpty && $0 != ".." && $0 != "." && AccessScope.mediaPackage(String($0)) == nil
      }
  }

  static func inspect(
    _ root: String, scope: AccessScope, limit: Int = 20_000, betweenReads: () throws -> Void = {}
  ) throws -> Self {
    try Task.checkCancellation()
    guard canInspect(root, scope: scope) else {
      throw Problem("Wybierz dostępny lokalny folder .build w katalogu domowym.")
    }
    let parts = root.dropFirst(scope.home.count + 1).split(separator: "/")
    let first = try Inventory.read(scope.home, parts, limit)
    if first.incomplete || first.limited || !first.manifest { return first.review(changed: false) }
    try betweenReads()
    let second = try Inventory.read(scope.home, parts, limit)
    try Task.checkCancellation()
    return second.review(changed: first.items != second.items)
  }
}

// Compare two bounded lists, including hidden files. Metadata cannot prove provenance,
// detect every concurrent edit or substitute for checking Git and the build manifest.
private struct Stamp: Equatable {
  let device: dev_t
  let inode: ino_t
  let size: off_t
  let mode: mode_t
  let links: nlink_t
  let flags: UInt32
  let seconds: Int
  let nanos: Int

  init(_ info: stat) {
    device = info.st_dev
    inode = info.st_ino
    size = info.st_size
    mode = info.st_mode
    links = info.st_nlink
    flags = info.st_flags
    seconds = info.st_ctimespec.tv_sec
    nanos = info.st_ctimespec.tv_nsec
  }

  var kind: mode_t { mode & S_IFMT }
  var local: Bool { flags & UInt32(SF_DATALESS) == 0 }

  static func read(_ fd: Int32, _ name: String) -> Self? {
    var info = stat()
    guard fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { return nil }
    return Self(info)
  }

  // Never open a file, resolve a link or enumerate an object that replaced a directory.
  func directory(_ parent: Int32, _ name: String) -> Int32? {
    guard local, kind == S_IFDIR else { return nil }
    let fd = openat(parent, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
    guard fd >= 0 else { return nil }
    var info = stat()
    guard fstat(fd, &info) == 0, self == Self(info) else {
      close(fd)
      return nil
    }
    return fd
  }
}

private struct Inventory {
  var items = [String: Stamp]()
  var manifest = false
  var incomplete = false
  var limited = false
  var products = 0
  var sources = false
  var dependencies = false
  var links = false
  var other = false

  static func read(_ home: String, _ path: [Substring], _ limit: Int) throws -> Self {
    try Task.checkCancellation()
    var fd = open(home, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)
    guard fd >= 0 else { throw Problem("Nie można otworzyć katalogu domowego.") }
    defer { close(fd) }
    var fs = statfs()
    var info = stat()
    guard fstatfs(fd, &fs) == 0, fs.f_flags & UInt32(MNT_LOCAL) != 0, fstat(fd, &info) == 0 else {
      throw Problem("Nie udało się potwierdzić lokalnego dysku.")
    }
    for component in path.dropLast() {
      try Task.checkCancellation()
      let name = String(component)
      guard let stamp = Stamp.read(fd, name), stamp.device == info.st_dev,
        let next = stamp.directory(fd, name)
      else { throw Problem("Sprawdź, czy projekt jest dostępny lokalnie i bez dowiązań.") }
      close(fd)
      fd = next
    }

    var result = Self()
    guard let package = Stamp.read(fd, "Package.swift"), package.kind == S_IFREG,
      package.local, package.device == info.st_dev, package.links == 1
    else { return result }
    result.manifest = true
    result.items["Package.swift"] = package
    guard let build = Stamp.read(fd, ".build"), build.device == info.st_dev,
      build.kind == S_IFDIR, build.local
    else { throw Problem("Folder .build jest niedostępny lub jest dowiązaniem. Ponów skan.") }
    result.items[".build"] = build
    try result.visit(fd, ".build", build, [], limit)
    return result
  }

  private mutating func visit(
    _ parent: Int32, _ name: String, _ folder: Stamp, _ path: [String], _ limit: Int
  ) throws {
    guard path.count < 24 else {
      limited = true
      return
    }
    guard let fd = folder.directory(parent, name) else {
      incomplete = true
      return
    }
    guard let stream = fdopendir(fd) else {
      close(fd)
      incomplete = true
      return
    }
    defer { closedir(stream) }
    // A Git marker may appear last. Discard apparent products from its entire directory.
    let start = products
    var repository = false
    defer { if repository { products = start } }
    while !limited {
      try Task.checkCancellation()
      errno = 0
      guard let entry = readdir(stream) else {
        if errno != 0 || Stamp.read(parent, name) != folder { incomplete = true }
        return
      }
      let child = withUnsafePointer(to: &entry.pointee.d_name) {
        $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) {
          String(validatingUTF8: $0)
        }
      }
      guard let child else {
        incomplete = true
        return
      }
      if child == "." || child == ".." { continue }
      guard items.count - 2 < limit else {
        limited = true
        return
      }
      let key = ".build/" + (path + [child]).joined(separator: "/")
      guard key.utf8.count < MAXPATHLEN, let stamp = Stamp.read(fd, child),
        items.updateValue(stamp, forKey: key) == nil
      else {
        incomplete = true
        return
      }
      guard stamp.local, stamp.device == folder.device else {
        incomplete = true
        continue
      }
      let lower = child.lowercased()
      if lower == ".git" {
        repository = true
        dependencies = true
      }
      if stamp.kind == S_IFLNK || (stamp.kind == S_IFREG && stamp.links > 1) {
        links = true
      } else if stamp.kind == S_IFDIR {
        if [
          "checkouts", "repositories", "artifacts", "dependencies", "node_modules", ".git",
          "sourcepackages", "packages",
        ].contains(lower) {
          dependencies = true
        } else if ["sources", "tests"].contains(lower) {
          sources = true
        } else if AccessScope.mediaPackage(child) != nil || child.hasPrefix(".")
          || ["cloudstorage", "mobile documents", "backups.backupdb"].contains(lower)
        {
          other = true
        } else {
          if !Self.output(path + [child]) && !(path.isEmpty && Self.isTarget(child)) {
            other = true
          }
          try visit(fd, child, stamp, path + [child], limit)
        }
      } else if stamp.kind == S_IFREG
        && ["swift", "c", "m", "mm", "cpp", "h", "hpp"].contains((lower as NSString).pathExtension)
      {
        sources = true
      } else if stamp.kind == S_IFREG, stamp.size > 0, !child.hasPrefix("."),
        Self.output(path),
        RecoveryIndex.swiftSuffixes.contains("." + (child as NSString).pathExtension)
      {
        products += 1
      } else {
        other = true
      }
    }
  }

  private static func isTarget(_ name: String) -> Bool {
    name.hasPrefix("arm64-apple-") || name.hasPrefix("x86_64-apple-")
  }

  private static func output(_ path: [String]) -> Bool {
    guard let first = path.first else { return false }
    if ["debug", "release"].contains(first) { return true }
    return path.count > 1 && isTarget(first)
      && ["debug", "release"].contains(path[1])
  }

  func review(changed: Bool) -> SwiftProductReview {
    if changed || incomplete || limited || !manifest {
      let reason: String
      if limited {
        reason = "Folder jest zbyt duży lub ma zbyt wiele poziomów."
      } else if incomplete {
        reason = "Część elementów jest niedostępna lub zmieniła się podczas odczytu."
      } else if changed {
        reason = "Zawartość zmieniła się w trakcie sprawdzania. Ponów po kompilacji."
      } else {
        reason = "Brak dostępnego lokalnie pliku Package.swift obok .build."
      }
      return SwiftProductReview(
        summary: "Nie udało się sprawdzić całego folderu",
        details: [reason, "Zachowaj cały folder .build."])
    }
    var reasons = [String]()
    if sources { reasons.append("kod źródłowy") }
    if dependencies { reasons.append("foldery zależności lub repozytoriów") }
    if links { reasons.append("dowiązania") }
    if other { reasons.append("nierozpoznane elementy") }
    var details = [
      products == 0
        ? "Nie rozpoznano wyników kompilacji."
        : products == 1
          ? "Jeden plik wygląda na wynik kompilacji."
          : "Nazwy \(products) plików pasują do wyników kompilacji."
    ]
    if !reasons.isEmpty {
      details.append("Wykryto " + reasons.joined(separator: ", ") + ".")
    }
    details.append("Same nazwy nie wykluczają ręcznie dodanych lub zmienionych plików.")
    return SwiftProductReview(summary: "Zachowaj cały folder .build", details: details)
  }
}
