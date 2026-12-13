// Standalone experiment 0A. Default build uses only a private temporary directory.
import Darwin
import Foundation

enum ProbeError: String, Error {
  case setup = "Nie udało się przygotować próby."
  case unavailable = "Brak początkowego pomiaru wolumenu."
  case identity = "Nie potwierdzono tożsamości lub zawartości pliku."
  case refused = "Nie potwierdzono przeniesienia."
  case conflict = "Miejsce docelowe jest zajęte."
  case cleanup = "Nie udało się posprzątać danych próby."
}

struct Reading {
  let volume: String
  let free: Int64
  let important: Int64?
  let opportunistic: Int64?

  init?(_ directory: URL) {
    // Fresh URL each time, so Foundation cannot reuse the previous capacity values.
    let url = URL(fileURLWithPath: directory.path, isDirectory: true)
    guard
      let values = try? url.resourceValues(forKeys: [
        .volumeUUIDStringKey, .volumeAvailableCapacityKey,
      ]), let id = values.volumeUUIDString, !id.isEmpty,
      let available = values.volumeAvailableCapacity, available >= 0
    else { return nil }
    volume = id
    free = Int64(available)
    important = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
      .volumeAvailableCapacityForImportantUsage
    opportunistic = try? url.resourceValues(forKeys: [
      .volumeAvailableCapacityForOpportunisticUsageKey
    ])
    .volumeAvailableCapacityForOpportunisticUsage
  }

  func report(_ stage: String, _ reading: Reading?) {
    guard let reading, reading.volume == volume else {
      print("\(stage) · Nie ustalono")
      return
    }
    func difference(_ initial: Int64?, _ final: Int64?) -> String {
      guard let initial, let final, initial >= 0, final >= 0 else { return "Nie ustalono" }
      return "\(final - initial) B"
    }
    print("\(stage) · saldo wolumenu od początku · \(difference(free, reading.free))")
    print("  Szacunek dla ważnych zapisów · \(difference(important, reading.important))")
    print(
      "  Szacunek dla opcjonalnych zapisów · \(difference(opportunistic, reading.opportunistic))")
  }
}

func moveExclusively(_ source: URL, to destination: URL) throws {
  guard renamex_np(source.path, destination.path, UInt32(RENAME_EXCL)) == 0 else {
    throw errno == EEXIST ? ProbeError.conflict : ProbeError.refused
  }
}

// Never list the Trash, infer the destination from a name, or retry an ambiguous operation.
func relocate(_ source: URL, simulation: URL) throws -> URL {
  #if ISOLATED_TRASH_ACCOUNT
    var result: NSURL?
    do {
      try FileManager.default.trashItem(at: source, resultingItemURL: &result)
    } catch {
      throw ProbeError.refused
    }
    guard let result, result.isFileURL else { throw ProbeError.refused }
    print("Tryb · Kosz systemowy na koncie testowym")
    return result as URL
  #else
    let destination = simulation.appendingPathComponent(source.lastPathComponent)
    try moveExclusively(source, to: destination)
    print("Tryb · symulacja w katalogu tymczasowym")
    return destination
  #endif
}

final class Fixture {
  let source: URL
  private let fd: Int32
  private let payload: Data
  var size: Int { payload.count }

  init(in root: URL, size: Int) throws {
    let path = root.appendingPathComponent("probe-\(UUID().uuidString).bin")
    let descriptor = open(path.path, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
    guard descriptor >= 0 else { throw ProbeError.setup }
    source = path
    fd = descriptor
    var data = Data(count: size)
    data.withUnsafeMutableBytes { arc4random_buf($0.baseAddress!, $0.count) }
    payload = data
    let written = data.withUnsafeBytes { write(descriptor, $0.baseAddress!, $0.count) }
    guard written == size, fsync(descriptor) == 0 else { throw ProbeError.setup }
    try verify(path)
  }

  deinit { close(fd) }

  // Keep the original descriptor open across both renames to pin the inode.
  func verify(_ url: URL) throws {
    var original = stat()
    var current = stat()
    guard fstat(fd, &original) == 0, lstat(url.path, &current) == 0,
      current.st_dev == original.st_dev, current.st_ino == original.st_ino,
      current.st_nlink == 1, current.st_size == size
    else { throw ProbeError.identity }
    var data = Data(count: size)
    let count = data.withUnsafeMutableBytes { pread(fd, $0.baseAddress!, $0.count, 0) }
    guard count == size, data == payload else { throw ProbeError.identity }
  }

  func cleanup() throws {
    try verify(source)
    guard unlink(source.path) == 0 else { throw ProbeError.cleanup }
  }
}

func run() throws {
  guard CommandLine.arguments.count == 1 else { throw ProbeError.setup }
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(
    "probe-\(UUID().uuidString)", isDirectory: true)
  guard mkdir(root.path, 0o700) == 0 else { throw ProbeError.setup }
  defer { rmdir(root.path) }  // Nonrecursive, only if empty.
  let staging = root.appendingPathComponent("simulation", isDirectory: true)
  guard mkdir(staging.path, 0o700) == 0 else { throw ProbeError.setup }
  defer { rmdir(staging.path) }

  let file = try Fixture(in: root, size: 4 * 1024 * 1024)
  let occupied = try Fixture(in: root, size: 256)
  do {
    try moveExclusively(file.source, to: occupied.source)
    throw ProbeError.identity
  } catch ProbeError.conflict {
    try file.verify(file.source)
    try occupied.cleanup()
    print("Zajęta nazwa · ruch zablokowany, obie treści zachowane.")
  }

  guard let before = Reading(root) else {
    try file.cleanup()
    throw ProbeError.unavailable
  }
  let moved = try relocate(file.source, simulation: staging)
  try file.verify(moved)
  print("Przeniesiono i rozpoznano w miejscu docelowym · \(file.size) B")
  before.report("Po przeniesieniu", Reading(root))
  try file.verify(moved)
  try moveExclusively(moved, to: file.source)
  try file.verify(file.source)
  print("Przywrócono plik i potwierdzono zgodność treści.")
  before.report("Po przywróceniu", Reading(root))
  try file.cleanup()
}

do {
  try run()
} catch {
  if let reason = error as? ProbeError { print(reason.rawValue) }
  print("Próba zatrzymana. Nie ustalono pełnego wyniku. Plik próbny może pozostać na dysku.")
  exit(1)
}
