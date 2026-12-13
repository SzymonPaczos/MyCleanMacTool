import Combine
import Darwin
import Foundation

enum DecisionBlock: String, Codable, Sendable {
  case risk, invalid, uncertain
}

/// Only a successful review can enter the second part of the state machine.
/// Model replies, user paths, file identities and raw errors have no fields here.
enum DecisionState: Codable, Equatable, Sendable {
  case waiting, approved
  case blocked(DecisionBlock)
  case failed, cancelled
  case abandoned, executing
  case completed(bytes: Int64, change: Int64?)
  case uncertain, executionFailed

  var onRestart: Self {
    switch self {
    case .waiting: .cancelled
    case .approved: .abandoned
    case .executing: .uncertain
    default: self
    }
  }

  fileprivate func accepts(_ next: Self) -> Bool {
    switch (self, next) {
    case (.waiting, .approved), (.waiting, .blocked), (.waiting, .failed),
      (.waiting, .cancelled), (.approved, .abandoned), (.approved, .executing),
      (.executing, .completed), (.executing, .uncertain), (.executing, .executionFailed):
      true
    default: false
    }
  }
}

struct DecisionEntry: Codable, Equatable, Identifiable, Sendable {
  let id: UUID
  let date: Date
  fileprivate let provider: String
  let category: CleanupCategory
  let restoring: Bool
  let count: Int
  let bytes: Int64
  let largest: Int64
  let interrupted: Bool
  fileprivate(set) var state: DecisionState

  var reviewer: CleanupReviewer { CleanupReviewer(rawValue: provider) ?? .off }

  fileprivate var valid: Bool {
    guard reviewer != .off, count > 0, bytes >= 0, largest > 0, !interrupted || restoring,
      date.timeIntervalSinceReferenceDate.isFinite
    else { return false }
    if case .completed(let amount, _) = state { return amount >= 0 && amount <= bytes }
    return true
  }
}

/// One bounded, private snapshot independent of the manifest needed to restore files.
/// Nothing here is an authorization token. Loading the journal can never restart work.
@MainActor
final class DecisionJournal: ObservableObject {
  static let limit = 200
  @Published private(set) var entries: [DecisionEntry] = []
  @Published private(set) var error: String?
  private let directory: URL?
  private var revision: UUID?
  private static let filename = "decisions.json"
  private static var unavailable: Problem {
    Problem(
      "Dziennik ocen AI jest niedostępny. Sprawdź dostęp do danych aplikacji i uruchom ją ponownie."
    )
  }

  private struct Snapshot: Codable {
    let version: Int
    let revision: UUID
    let entries: [DecisionEntry]
  }

  init(directory: URL?) {
    self.directory = directory
    guard let directory else { return }
    do {
      // No new file or folder for a user who has never asked for a review.
      var info = stat()
      if lstat(directory.path, &info) == -1 && errno == ENOENT { return }
      guard let saved = try Self.locked(directory, Self.read) else { return }
      revision = saved.revision
      entries = saved.entries.map { item in
        var item = item
        item.state = item.state.onRestart
        return item
      }
    } catch { self.error = Self.unavailable.localizedDescription }
  }

  func begin(
    id: UUID, reviewer: CleanupReviewer, category: CleanupCategory, request: CleanupReviewRequest
  ) throws {
    let item = DecisionEntry(
      id: id, date: Date(), provider: reviewer.rawValue, category: category,
      restoring: request.restoring, count: request.count, bytes: request.bytes,
      largest: request.largest, interrupted: request.interrupted, state: .waiting)
    guard category == request.category, item.valid, !entries.contains(where: { $0.id == id }) else {
      throw Problem("Nie można dodać tej oceny do dziennika.")
    }
    var next = entries
    if next.count == Self.limit {
      guard let index = next.lastIndex(where: { $0.state == $0.state.onRestart }) else {
        throw Problem("Zakończ trwające oceny i spróbuj ponownie.")
      }
      next.remove(at: index)
    }
    next.insert(item, at: 0)
    try commit(next)
  }

  func update(id: UUID, state: DecisionState) throws {
    guard let index = entries.firstIndex(where: { $0.id == id }),
      entries[index].state.accepts(state)
    else {
      throw Problem("Ocena nie jest już aktualna. Sprawdź plan ponownie.")
    }
    var next = entries
    next[index].state = state
    guard next[index].valid else { throw Problem("Wynik nie pasuje do ocenionego planu.") }
    try commit(next)
  }

  var canClear: Bool {
    !entries.isEmpty && entries.allSatisfy { $0.state == $0.state.onRestart }
  }

  func clear() throws {
    guard canClear else { throw Problem("Zakończ ocenę przed wyczyszczeniem dziennika.") }
    try commit([])
  }

  private func commit(_ updated: [DecisionEntry]) throws {
    if let directory {
      do {
        let next = Snapshot(version: 1, revision: UUID(), entries: updated)
        try Self.locked(directory) { fd in
          // Do not overwrite another process's entries, a corrupt file or a newer format.
          guard try Self.read(fd)?.revision == revision else { throw Self.unavailable }
          try Self.write(next, to: fd)
        }
        revision = next.revision
      } catch {
        self.error = Self.unavailable.localizedDescription
        throw Self.unavailable
      }
    }
    entries = updated
    error = nil
  }

  private static func locked<T>(_ url: URL, _ body: (Int32) throws -> T) throws -> T {
    let name = url.lastPathComponent
    guard url.isFileURL, !name.isEmpty, ![".", "..", "/"].contains(name) else { throw unavailable }
    let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC
    let parent = open(url.deletingLastPathComponent().path, flags)
    guard parent >= 0 else { throw unavailable }
    defer { close(parent) }
    guard mkdirat(parent, name, 0o700) == 0 || errno == EEXIST else { throw unavailable }
    let fd = openat(parent, name, flags)
    guard fd >= 0 else { throw unavailable }
    defer { close(fd) }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_uid == geteuid(), info.st_mode & 0o077 == 0,
      flock(fd, LOCK_EX | LOCK_NB) == 0
    else { throw unavailable }
    return try body(fd)
  }

  private static func read(_ root: Int32) throws -> Snapshot? {
    let fd = openat(root, filename, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
    if fd < 0 && errno == ENOENT { return nil }
    guard fd >= 0 else { throw unavailable }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
      info.st_uid == geteuid(), info.st_mode & 0o077 == 0, info.st_nlink == 1,
      info.st_size > 0, info.st_size <= 262144,
      let data = try file.read(upToCount: Int(info.st_size)), data.count == info.st_size,
      let saved = try? JSONDecoder().decode(Snapshot.self, from: data),
      saved.version == 1, saved.entries.count <= limit, saved.entries.allSatisfy(\.valid),
      Set(saved.entries.map(\.id)).count == saved.entries.count
    else { throw unavailable }
    return saved
  }

  private static func write(_ value: Snapshot, to root: Int32) throws {
    let data = try JSONEncoder().encode(value)
    let name = UUID().uuidString + ".tmp"
    let fd = openat(root, name, O_WRONLY | O_CLOEXEC | O_NOFOLLOW | O_CREAT | O_EXCL, 0o600)
    guard fd >= 0 else { throw unavailable }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    do {
      try file.write(contentsOf: data)
      try file.synchronize()
      try file.close()
      guard renameat(root, name, root, filename) == 0 else { throw unavailable }
      _ = fsync(root)
    } catch {
      _ = unlinkat(root, name, 0)
      throw unavailable
    }
  }
}
