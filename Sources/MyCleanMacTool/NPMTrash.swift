import Darwin
import Foundation

/// A manifest is a write-ahead record for one private directory of content-addressed blobs.
/// No arbitrary source or destination paths are decoded from disk.
struct TrashReceipt: Identifiable, Codable, Equatable, Sendable {
  fileprivate enum State: String, Codable {
    case preparing, handingOff, inTrash, restoring, restored
  }

  fileprivate let version: Int
  let id: UUID
  let date: Date
  fileprivate let device: dev_t
  fileprivate let inode: ino_t
  fileprivate let blobs: [NPMBlob]
  fileprivate var state: State = .preparing
  fileprivate var trashName: String?
  fileprivate var outstanding: Int64?
  fileprivate var note: String?

  var lookupName: String { trashName ?? folder }
  var category: CleanupCategory { blobs.first?.category ?? .npm }
  var folder: String { "MyCleanMacTool-" + category.rawValue + "-" + id.uuidString }
  fileprivate var filename: String { id.uuidString + ".json" }
  fileprivate var total: Int64 { blobs.reduce(0) { $0 + $1.bytes } }
  var movedBytes: Int64 { trashName == nil ? 0 : total }
  var remainingBytes: Int64 { canRestore ? outstanding ?? total : 0 }
  var count: Int { blobs.count }
  var largestBlob: Int64 { blobs.lazy.map(\.bytes).max() ?? 0 }
  var inTrash: Bool { state == .inTrash }
  var canRestore: Bool { state != .restored }

  var warning: String? {
    if let note { return note }
    switch state {
    case .preparing, .handingOff, .restoring:
      return "Przerwano operację. Sprawdź pliki i przywróć je przed następnymi porządkami."
    default: return nil
    }
  }
}

struct NPMTrash: Sendable {
  typealias Transport = @Sendable (URL) throws -> URL
  private let home: URL
  private let directory: URL
  private let trashRoot: URL
  private let transport: Transport
  private let beforeRename: @Sendable () throws -> Void

  init(
    home: URL, directory: URL, trashRoot: URL? = nil,
    transport: Transport? = nil,
    beforeRename: @escaping @Sendable () throws -> Void = {}
  ) {
    self.home = home
    self.directory = directory
    self.trashRoot = trashRoot ?? home.appendingPathComponent(".Trash", isDirectory: true)
    self.transport =
      transport ?? { source in
        var destination: NSURL?
        try FileManager.default.trashItem(at: source, resultingItemURL: &destination)
        guard let destination else { throw Self.unavailable }
        return destination as URL
      }
    self.beforeRename = beforeRename
  }

  private static var unavailable: Problem {
    Problem("Kosz jest niedostępny. Nie można potwierdzić przeniesienia.")
  }
  private static var changed: Problem {
    Problem("Pliki lub katalog pamięci podręcznej uległy zmianie. Sprawdź je ponownie.")
  }
  private static var journalError: Problem {
    Problem("Nie można bezpiecznie odczytać lub zapisać dziennika porządków.")
  }
  private static var conflict: Problem {
    Problem("Miejsce docelowe jest zajęte lub niedostępne. Nie nadpisano pliku.")
  }
  private static var restoreError: Problem {
    Problem(
      "Brak dostępu do partii. Jeśli jest w Koszu, wybierz Odłóż w Finderze i ponów przywracanie.")
  }

  func history() throws -> [TrashReceipt] {
    if access(directory.path, F_OK) != 0 && errno == ENOENT { return [] }
    return try withJournal { _ in try receipts() }
  }

  func move(_ blobs: [NPMBlob]) throws -> TrashReceipt {
    try Task.checkCancellation()
    guard Self.valid(blobs) else { throw Self.changed }
    return try withJournal { root in
      let selection = Set(blobs.map(\.inode))
      guard
        try !receipts().contains(where: {
          $0.canRestore && !$0.inTrash && $0.device == blobs.first?.device
            && !selection.isDisjoint(with: $0.blobs.map(\.inode))
        })
      else {
        throw Problem("Najpierw przywróć pliki z przerwanej operacji.")
      }
      let id = UUID()
      let category = blobs[0].category
      let name = "MyCleanMacTool-" + category.rawValue + "-" + id.uuidString
      guard mkdirat(root, name, 0o700) == 0 else { throw Self.journalError }
      let stage = openat(root, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
      guard stage >= 0 else { throw Self.journalError }
      defer { close(stage) }
      var info = stat()
      guard fstat(stage, &info) == 0, info.st_dev == blobs.first?.device else { throw Self.changed }
      let url = directory.appendingPathComponent(name, isDirectory: true)
      var receipt = TrashReceipt(
        version: category == .npm ? 1 : 2, id: id, date: Date(), device: info.st_dev,
        inode: info.st_ino, blobs: blobs)
      try save(receipt, root: root)
      var prepared = [NPMBlob]()
      do {
        for blob in blobs {
          try Task.checkCancellation()
          try NPMCache.withVerifiedSource(blob, home: home) { parent, leaf in
            try relocate(blob, from: parent, leaf, to: stage, blob.stageName)
          }
          prepared.append(blob)
        }
        try Self.verifyFolder(receipt, url: url)
        let stamps = try blobs.map { blob in
          try NPMCache.withVerifiedMoved(
            blob, at: url.appendingPathComponent(blob.stageName, isDirectory: false)
          ) { fd, name in
            try Self.timestamp(blob, fd, name)
          }
        }
        receipt.state = .handingOff
        try save(receipt, root: root)
        try Task.checkCancellation()
        try Self.verifyFolder(receipt, url: url)
        let names = try FileManager.default.contentsOfDirectory(atPath: url.path)
        guard Set(names) == Set(blobs.map(\.stageName)) else { throw Self.changed }
        for (blob, stamp) in zip(blobs, stamps) {
          guard try Self.timestamp(blob, stage, blob.stageName) == stamp else { throw Self.changed }
        }
        try Self.verifyFolder(receipt, url: url)
        try Task.checkCancellation()
        let result = try transport(url)
        // Do not open or enumerate Trash to record a successful handoff.
        guard result.isFileURL,
          result.deletingLastPathComponent().path == trashRoot.path,
          Self.validName(result.lastPathComponent, for: receipt)
        else { throw Self.unavailable }
        receipt.trashName = result.lastPathComponent
        receipt.state = .inTrash
      } catch {
        // An exception from the transport can occur *after* macOS moved the folder.
        // Never repeat the move. Resolve that ambiguity only on explicit restoration.
        guard (try? Self.verifyFolder(receipt, url: url)) != nil else {
          receipt.note = "Nie potwierdzono położenia partii. Sprawdź Kosz i przywróć pliki."
          try save(receipt, root: root)
          return receipt
        }
        do {
          receipt.outstanding = prepared.reduce(0) { $0 + $1.bytes }
          for blob in prepared.reversed() {
            try returnBlob(blob, from: url, rollback: true)
            receipt.outstanding = (receipt.outstanding ?? 0) - blob.bytes
          }
          guard try FileManager.default.contentsOfDirectory(atPath: url.path).isEmpty else {
            throw Self.changed
          }
          receipt.state = .restored
          receipt.note = "Nie przekazano plików do Kosza. Przygotowanie wycofane."
          Self.removeEmpty(receipt, at: url)
        } catch {
          receipt.note = "Nie udało się wycofać całej partii. Użyj przywracania."
          try save(receipt, root: root)
          return receipt
        }
        try save(receipt, root: root)
        if error is CancellationError { throw error }
        throw (error as? Problem) ?? Self.unavailable
      }
      try save(receipt, root: root)
      return receipt
    }
  }

  func restore(_ receipt: TrashReceipt) throws -> TrashReceipt {
    try withJournal { root in
      // Compare the entire reviewed entry under the journal lock.
      var current = try read(directory.appendingPathComponent(receipt.filename))
      guard current.canRestore else { return current }
      guard current == receipt else {
        throw Problem("Wpis zmienił się od podglądu. Odśwież historię i sprawdź plan ponownie.")
      }
      let stage = directory.appendingPathComponent(current.folder, isDirectory: true)
      let url: URL
      if (try? Self.verifyFolder(current, url: stage)) != nil {
        // Includes a folder put back by Finder, without requesting access to Trash.
        url = stage
      } else {
        let name = current.trashName ?? current.folder
        url = trashRoot.appendingPathComponent(name, isDirectory: true)
        do { try Self.verifyFolder(current, url: url) } catch {
          // A crash may have occurred after the final rename and directory removal.
          guard current.state == .restoring,
            current.blobs.allSatisfy({ alreadyRestored($0) })
          else { throw Self.restoreError }
          current.state = .restored
          current.note = nil
          try save(current, root: root)
          return current
        }
      }
      var todo = [NPMBlob]()
      for blob in current.blobs {
        try Task.checkCancellation()
        let path = url.appendingPathComponent(blob.stageName)
        var info = stat()
        if lstat(path.path, &info) != 0 {
          guard errno == ENOENT, alreadyRestored(blob) else { throw Self.changed }
        } else {
          try NPMCache.validateMoved(blob, at: path)
          try NPMCache.withOriginalParent(blob, home: home) { parent, leaf in
            guard fstatat(parent, leaf, &info, AT_SYMLINK_NOFOLLOW) != 0, errno == ENOENT
            else { throw Self.conflict }
          }
          todo.append(blob)
        }
      }
      current.state = .restoring
      current.note = nil
      current.outstanding = todo.reduce(0) { $0 + $1.bytes }
      try save(current, root: root)
      do {
        for blob in todo {
          try Task.checkCancellation()
          try Self.verifyFolder(current, url: url)
          try returnBlob(blob, from: url, rollback: false)
          current.outstanding = (current.outstanding ?? 0) - blob.bytes
        }
      } catch {
        current.note = "Przywracanie przerwane. Pozostałe pliki można sprawdzić ponownie."
        try save(current, root: root)
        throw error
      }
      current.state = .restored
      try save(current, root: root)
      Self.removeEmpty(current, at: url)
      return current
    }
  }

  private func alreadyRestored(_ blob: NPMBlob) -> Bool {
    let source = home.appendingPathComponent(blob.relativePath, isDirectory: false)
    return (try? NPMCache.validateMoved(blob, at: source)) != nil
  }

  private func returnBlob(_ blob: NPMBlob, from url: URL, rollback: Bool) throws {
    let file = url.appendingPathComponent(blob.stageName, isDirectory: false)
    try NPMCache.withVerifiedMoved(blob, at: file, checkingCancellation: !rollback) { stage, name in
      try NPMCache.withOriginalParent(blob, home: home, checkingCancellation: !rollback) {
        parent, leaf in
        try relocate(blob, from: stage, name, to: parent, leaf, rollback: rollback)
      }
    }
  }

  private static func timestamp(_ blob: NPMBlob, _ folder: Int32, _ name: String) throws -> (
    Int, Int
  ) {
    var info = stat()
    guard fstatat(folder, name, &info, AT_SYMLINK_NOFOLLOW) == 0,
      info.st_dev == blob.device, info.st_ino == blob.inode, info.st_nlink == 1,
      info.st_size == blob.bytes, info.st_mode & S_IFMT == S_IFREG
    else { throw changed }
    return (info.st_ctimespec.tv_sec, info.st_ctimespec.tv_nsec)
  }

  private func relocate(
    _ blob: NPMBlob, from source: Int32, _ oldName: String, to target: Int32,
    _ newName: String, rollback: Bool = false
  ) throws {
    let stamp = try Self.timestamp(blob, source, oldName)
    if !rollback {
      try beforeRename()
      try Task.checkCancellation()
      guard try Self.timestamp(blob, source, oldName) == stamp else { throw Self.changed }
    }
    guard renameatx_np(source, oldName, target, newName, UInt32(RENAME_EXCL)) == 0 else {
      throw Self.conflict
    }
    // A name can still be replaced between fstatat and renameatx_np.
    do { _ = try Self.timestamp(blob, target, newName) } catch {
      _ = renameatx_np(target, newName, source, oldName, UInt32(RENAME_EXCL))
      throw Self.changed
    }
  }

  private static func valid(_ blobs: [NPMBlob]) -> Bool {
    var seen = Set<String>()
    var total: Int64 = 0
    guard !blobs.isEmpty else { return false }
    for blob in blobs {
      guard blob.category == blobs.first?.category, !blob.relativePath.isEmpty,
        NPMCache.isHex(blob.stageName, count: 128),
        seen.insert(blob.stageName).inserted, blob.bytes > 0,
        blob.device == blobs.first?.device, total <= Int64.max - blob.bytes
      else { return false }
      total += blob.bytes
    }
    return true
  }

  private static func validName(_ name: String, for receipt: TrashReceipt) -> Bool {
    name.hasPrefix(receipt.folder) && !name.contains("/") && !name.utf8.contains(0)
  }

  private static func verifyFolder(_ receipt: TrashReceipt, url: URL) throws {
    let fd = open(url.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)
    guard fd >= 0 else { throw changed }
    defer { close(fd) }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_uid == geteuid(), info.st_dev == receipt.device,
      info.st_ino == receipt.inode
    else { throw changed }
  }

  private static func removeEmpty(_ receipt: TrashReceipt, at url: URL) {
    // Only the app-created packaging directory. Never recursively remove anything.
    if (try? verifyFolder(receipt, url: url)) != nil { _ = rmdir(url.path) }
  }

  private func withJournal<T>(_ operation: (Int32) throws -> T) throws -> T {
    guard home.isFileURL, directory.isFileURL, trashRoot.isFileURL else { throw Self.journalError }
    let parent = open(
      directory.deletingLastPathComponent().path,
      O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)
    guard parent >= 0 else { throw Self.journalError }
    defer { close(parent) }
    let leaf = directory.lastPathComponent
    guard !leaf.isEmpty, leaf != ".", leaf != "..", !leaf.contains("/"),
      mkdirat(parent, leaf, 0o700) == 0 || errno == EEXIST
    else { throw Self.journalError }
    let fd = openat(parent, leaf, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
    guard fd >= 0 else { throw Self.journalError }
    defer { close(fd) }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_uid == geteuid(), info.st_mode & 0o077 == 0,
      flock(fd, LOCK_EX | LOCK_NB) == 0
    else { throw Self.journalError }
    return try operation(fd)
  }

  private func receipts() throws -> [TrashReceipt] {
    try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
      .filter { $0.pathExtension == "json" }.map(read).sorted { $0.date > $1.date }
  }

  private func read(_ url: URL) throws -> TrashReceipt {
    let fd = open(url.path, O_RDONLY | O_NOFOLLOW_ANY | O_NONBLOCK | O_CLOEXEC)
    guard fd >= 0 else { throw Self.journalError }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_uid == geteuid(),
      info.st_nlink == 1,
      let data = try? handle.readToEnd(),
      let receipt = try? JSONDecoder().decode(TrashReceipt.self, from: data),
      receipt.version == (receipt.category == .npm ? 1 : 2),
      receipt.filename == url.lastPathComponent,
      Self.valid(receipt.blobs), receipt.blobs.first?.device == receipt.device,
      receipt.outstanding.map({ (0...receipt.total).contains($0) }) ?? true,
      receipt.trashName.map({ Self.validName($0, for: receipt) }) ?? true
    else { throw Self.journalError }
    return receipt
  }

  // Commit an entire manifest only at phase transitions, never after every file.
  private func save(_ receipt: TrashReceipt, root: Int32) throws {
    let data = try JSONEncoder().encode(receipt)
    let name = UUID().uuidString + ".tmp"
    let fd = openat(root, name, O_WRONLY | O_CLOEXEC | O_NOFOLLOW | O_CREAT | O_EXCL, 0o600)
    guard fd >= 0 else { throw Self.journalError }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    try file.write(contentsOf: data)
    try file.synchronize()
    try file.close()
    guard renameat(root, name, root, receipt.filename) == 0 else { throw Self.journalError }
    _ = fsync(root)
  }
}
