import Foundation

struct Proposal: Identifiable, Codable {
  let source: String
  let target: String?
  let reason: String
  var allocated: Int64?
  var id: String { source }

  func excluding(_ reason: String) -> Proposal {
    Proposal(source: source, target: nil, reason: reason, allocated: allocated)
  }

  var photoKey: (stem: String, sidecar: Bool)? {
    target == nil ? nil : photoIdentity
  }

  // Even an excluded sidecar can make the rest of its group unsafe to separate.
  // The key includes the relative directory. Two shoots may reuse the same filename.
  fileprivate var photoIdentity: (stem: String, sidecar: Bool)? {
    let path = source as NSString
    switch path.pathExtension.lowercased() {
    case "xmp", "aae": return (path.deletingPathExtension, true)
    case "cr2", "cr3", "nef", "arw", "dng", "raf", "rw2", "orf", "jpg", "jpeg",
      "png", "heic", "tiff", "tif", "webp", "gif":
      return (path.deletingPathExtension, false)
    default: return nil
    }
  }
}

struct Archive: Codable {
  let root: String
  let volume: String
  let rows: [Proposal]
  let skipped: Int
  let errors: [String]
  var totalBytes: Int64?
  var freeBytes: Int64?
  var measuredAt = Date()
  var volumeName: String?
  var proposed: Int { rows.filter { $0.target != nil }.count }
}

enum Scanner {
  static func volume(_ path: String) throws -> String {
    guard
      let id = try URL(fileURLWithPath: path).resourceValues(forKeys: [.volumeUUIDStringKey])
        .volumeUUIDString
    else { throw Problem("Brak identyfikatora wolumenu. Wybierz inny folder.") }
    return id
  }

  static func overlaps(_ a: String, _ b: String) -> Bool {
    let x = a.lowercased()
    let y = b.lowercased()
    return x == y || x == "/" || y == "/" || x.hasPrefix(y + "/") || y.hasPrefix(x + "/")
  }

  static func protected(_ path: String) -> Bool {
    let ext = (path as NSString).pathExtension.lowercased()
    return [
      "photoslibrary", "app", "bundle", "vmwarevm", "pvm", "xcodeproj", "sparsebundle",
      "lrcat", "lrdata", "backupbundle", "musiclibrary", "fcpbundle", "framework", "git", "rtfd",
      "pages", "numbers", "key",
    ].contains(ext)
      || ["Backups.backupdb", ".git", ".TimeMachine", ".Trashes", ".Spotlight-V100", ".fseventsd"]
        .contains((path as NSString).lastPathComponent)
      || FileManager.default.fileExists(atPath: path + "/.git")
  }

  // Physical traversal with no change to the process working directory.
  static func scan(
    _ path: String, archive: Bool = false, development: Bool = false, scope: AccessScope? = nil,
    expectedVolume: String? = nil, folder: ((String) -> Void)? = nil,
    progress: (Int) -> Void = { _ in }
  ) throws -> (Report, Archive?) {
    func failure(_ status: ReadStatus, _ reason: String) throws -> (Report, Archive?) {
      guard let scope else { throw Problem(reason) }
      return (.unreadable(path, scope: scope, status: status, reason: reason), nil)
    }
    if let scope {
      let area = scope.excluded(path)
      let package = path.split(separator: "/").lazy.compactMap {
        AccessScope.mediaPackage(String($0))
      }.first
      if let label = area?.title ?? package {
        let state = area.flatMap { scope.failures[$0] } ?? .skipped
        var report = Report.unreadable(
          path, scope: scope, status: state,
          reason: state.rawValue + " • " + label + " • sprawdź Dostępy", observe: false)
        report.excluded = [area?.rawValue ?? label]
        return (report, nil)
      }
    }
    var root = stat()
    guard lstat(path, &root) == 0 else {
      let status = ReadStatus.error(errno)
      return try failure(status, status.rawValue + " • " + path)
    }
    guard root.st_mode & S_IFMT == S_IFDIR else {
      return try failure(.missing, "To nie jest folder • " + path)
    }
    let uuid: String
    do { uuid = try volume(path) } catch {
      let code = (error as NSError).code
      let status: ReadStatus =
        code == NSFileReadNoPermissionError
        ? .denied
        : [NSFileReadNoSuchFileError, NSFileNoSuchFileError].contains(code)
          ? .missing : .unavailable
      return try failure(status, error.localizedDescription)
    }
    if let expectedVolume, expectedVolume.caseInsensitiveCompare(uuid) != .orderedSame {
      throw Problem("Dysk został zmieniony. Wybierz folder ponownie.")
    }
    var report = Report(path: path, volume: uuid, scopeKey: scope?.key)
    var excluded = Set<String>()
    // Infer a disappeared probe from this traversal only. Never open it again in the background.
    let origin = AccessScope.normalized(path)
    var pending = [String: Area]()
    var scopeDepth = 0
    if let scope {
      for area in Area.allCases {
        let probe = AccessScope.normalized(area.probe(in: scope.home))
        if probe == origin || probe.hasPrefix(origin == "/" ? "/" : origin + "/") {
          scopeDepth = max(
            scopeDepth, probe.split(separator: "/").count - origin.split(separator: "/").count)
          if scope.enabled.contains(area) { pending[probe] = area }
        }
      }
    }
    var projects = DevIndex()
    var recovery = development && !archive ? scope.map(RecoveryIndex.init) : nil
    var groups = [String: Entry]()
    var seen = Set<ino_t>()
    var items = [Proposal]()
    var conflicts = [String: Int]()
    let base = path == "/" ? "/" : path + "/"
    let buffer = strdup(path)
    defer { free(buffer) }
    var paths: [UnsafeMutablePointer<CChar>?] = [buffer, nil]
    guard let stream = fts_open(&paths, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else {
      return try failure(.error(errno), "Nie można rozpocząć skanu.")
    }
    defer { fts_close(stream) }
    var n = 0
    var top = ""
    // Keep only names of directories we actually enter. A skipped directory also emits FTS_DP.
    var ancestors = [String]()
    func leaveFolder(_ depth: Int) {
      guard let folder, depth >= 0, depth < ancestors.count else { return }
      ancestors.removeSubrange(depth...)
      if let parent = ancestors.last { folder(parent) }
    }
    func skip(_ reason: String) {
      report.skipped += 1
      if report.errors.count < 8 { report.errors.append(reason) }
    }
    while true {
      errno = 0
      guard let ptr = fts_read(stream) else {
        if errno != 0 {
          return try failure(
            .error(errno), "Odczyt przerwany • " + String(cString: strerror(errno)))
        }
        break
      }
      n += 1
      if n % 512 == 0 { try Task.checkCancellation() }
      if n % 50000 == 0 { progress(n) }
      let node = ptr.pointee
      let kind = Int32(node.fts_info)
      let depth = Int(node.fts_level)
      if recovery != nil && kind != FTS_DP && node.fts_namelen == 4 {
        let name = node.fts_path.advanced(by: Int(node.fts_pathlen) - 4)
        if strcasecmp(name, ".git") == 0 { recovery?.markRepository(depth) }
      }
      if kind == FTS_DP {
        leaveFolder(depth)
        if development {
          projects.leave(depth, path: node.fts_path, bytes: report.bytes, files: report.files)
          recovery?.leave(depth, path: node.fts_path)
        }
        continue
      }
      if [FTS_DNR, FTS_ERR, FTS_NS, FTS_DC].contains(kind) {
        leaveFolder(depth)
        let status = ReadStatus.error(node.fts_errno)
        let reason =
          String(cString: node.fts_path) + " • " + String(cString: strerror(node.fts_errno))
        if node.fts_level == 0 { return try failure(status, reason) }
        if node.fts_errno == EIO { throw Problem(reason) }
        if let scope, depth <= scopeDepth {
          for area in scope.affected(by: String(cString: node.fts_path)) {
            report.recordFailure(status, area: area)
          }
        }
        skip(reason)
        continue
      }
      guard let info = node.fts_statp?.pointee else {
        skip("Brak metadanych")
        continue
      }
      if node.fts_level == 1 { top = String(cString: node.fts_path) }
      let name = node.fts_path.advanced(by: Int(node.fts_pathlen) - Int(node.fts_namelen))
      let outside = info.st_dev != root.st_dev || info.st_flags & UInt32(SF_DATALESS) != 0
      if kind == FTS_D, development || scope != nil || folder != nil {
        let directory = String(cString: name)
        if development {
          projects.enter(depth, name: directory, bytes: report.bytes, files: report.files)
          recovery?.enter(depth, name: directory, path: node.fts_path)
        }
        if let scope {
          let package = AccessScope.mediaPackage(directory)
          let candidate = depth <= scopeDepth ? String(cString: node.fts_path) : nil
          let area = candidate.flatMap(scope.excluded)
          if package != nil || area != nil {
            fts_set(stream, ptr, FTS_SKIP)
            let label = area?.rawValue ?? package ?? "Multimedia"
            if excluded.insert(label).inserted {
              skip("Poza zakresem • " + (area?.title ?? label) + " • zobacz Dostępy")
            }
            continue
          }
          if let candidate, !pending.isEmpty {
            pending.removeValue(forKey: AccessScope.normalized(candidate))
          }
        }
        if let folder, !outside, !archive {
          let home = depth == 0 && scope.map { AccessScope.normalized($0.home) == origin } == true
          let current = home ? "Katalog domowy" : directory
          ancestors.append(current)
          folder(current)
        }
      }
      if outside {
        if kind == FTS_D { fts_set(stream, ptr, FTS_SKIP) }
        skip("Inny wolumen lub dane zdalne • " + String(cString: node.fts_path))
        continue
      }
      if archive && items.count >= 100000 {
        throw Problem("Ponad 100 000 elementów planu. Wybierz mniejszy folder.")
      }
      if archive && (kind == FTS_D || kind == FTS_F || kind == FTS_SL || kind == FTS_SLNONE) {
        let full = String(cString: node.fts_path)
        let relative = String(full.dropFirst(base.count))
        if kind == FTS_D {
          if protected(full) {
            fts_set(stream, ptr, FTS_SKIP)
            items.append(
              Proposal(
                source: relative.isEmpty ? "." : relative, target: nil,
                reason: "Chroniony zbiór • zostaw w całości"))
          }
        } else if kind != FTS_F {
          items.append(Proposal(source: relative, target: nil, reason: "Dowiązanie • zostaw"))
        } else if info.st_nlink > 1 {
          items.append(
            Proposal(source: relative, target: nil, reason: "Do sprawdzenia • dowiązanie twarde"))
        } else {
          var p = proposal(relative)
          p.allocated = Int64(info.st_blocks) * 512
          if let target = p.target {
            let key = target.precomposedStringWithCanonicalMapping.lowercased()
            if let index = conflicts[key] {
              items[index] = items[index].excluding("Konflikt nazw")
              items.append(p.excluding("Konflikt nazw"))
            } else {
              conflicts[key] = items.count
              items.append(p)
            }
          } else {
            items.append(p)
          }
        }
      }
      guard kind == FTS_F else { continue }
      if info.st_nlink > 1 && !seen.insert(info.st_ino).inserted { continue }
      if development { projects.file(depth, path: node.fts_path, name: name, info: info) }
      let bytes = Int64(info.st_blocks) * 512
      if info.st_nlink == 1 { recovery?.file(depth, name: name, bytes: bytes) }
      report.bytes += bytes
      report.files += 1
      groups[top, default: Entry(path: top, bytes: 0, files: 0)].bytes += bytes
      groups[top]?.files += 1
    }
    try Task.checkCancellation()
    var end = stat()
    guard lstat(path, &end) == 0 else {
      return try failure(.error(errno), "Folder przestał być dostępny • " + path)
    }
    guard end.st_dev == root.st_dev, end.st_ino == root.st_ino,
      try volume(path) == uuid
    else { return try failure(.unavailable, "Nośnik odłączono lub zmienił się folder.") }
    report.entries = Array(
      groups.values.sorted { $0.bytes == $1.bytes ? $0.path < $1.path : $0.bytes > $1.bytes }
        .prefix(100))
    if development { report.development = projects.result() }
    report.recovery = recovery?.result()
    if !excluded.isEmpty { report.excluded = excluded.sorted() }
    for area in pending.values where report.accessFailures?[area.rawValue] == nil {
      report.recordFailure(.missing, area: area)
      skip("Brak folderu • " + area.title)
    }
    if expectedVolume != nil {
      let current = try volume(path)
      guard current == uuid else { throw Problem("Dysk został odłączony lub zmieniony.") }
    }
    guard archive else { return (report, nil) }
    var photos = Set<String>()
    var sidecars = Set<String>()
    var blocked = Set<String>()
    for item in items {
      guard let key = item.photoIdentity else { continue }
      if key.sidecar { sidecars.insert(key.stem) } else { photos.insert(key.stem) }
      if item.target == nil { blocked.insert(key.stem) }
    }
    blocked.formIntersection(sidecars)
    for i in items.indices {
      guard let key = items[i].photoKey else { continue }
      if key.sidecar && !photos.contains(key.stem) {
        items[i] = items[i].excluding("Do sprawdzenia • brak pary zdjęcia")
      } else if blocked.contains(key.stem) {
        items[i] = items[i].excluding("Do sprawdzenia • niepełny zestaw zdjęć i metadanych")
      }
    }
    let values = try? URL(fileURLWithPath: path).resourceValues(forKeys: [
      .volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey,
    ])
    let plan = Archive(
      root: path, volume: uuid,
      rows: items.sorted { $0.source.utf8.lexicographicallyPrecedes($1.source.utf8) },
      skipped: report.skipped, errors: report.errors,
      totalBytes: values?.volumeTotalCapacity.map { Int64($0) },
      freeBytes: values?.volumeAvailableCapacity.map { Int64($0) },
      measuredAt: Date(), volumeName: values?.volumeName)
    return (report, plan)
  }

  static func proposal(_ source: String) -> Proposal {
    let ext = (source as NSString).pathExtension.lowercased()
    let category: String
    switch ext {
    case "jpg", "jpeg", "png", "heic", "mov", "cr2", "cr3", "nef", "arw", "dng", "raf", "rw2",
      "orf", "xmp", "aae", "mp4", "m4v", "srt", "avi", "mkv", "tiff", "tif", "webp", "gif":
      category = "Zdjęcia i filmy"
    case "pdf", "doc", "docx", "xls", "xlsx", "csv", "odt", "pptx", "rtf", "txt":
      category = "Dokumenty"
    case "mp3", "wav", "flac", "m4a", "aac": category = "Muzyka"
    case "zip", "7z", "rar", "tar", "gz": category = "Archiwa"
    default: return Proposal(source: source, target: nil, reason: "Do sprawdzenia")
    }
    return Proposal(
      source: source, target: category + "/" + source,
      reason: category + " • wg rozszerzenia")
  }
}
