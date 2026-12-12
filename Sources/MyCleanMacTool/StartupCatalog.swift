import Darwin
import Foundation

struct StartupItem: Identifiable, Hashable, Sendable {
  let id: String
  let label: String
  let scope: String
  let executable: String?
  let trigger: String
  let suggestedName: String
}

struct StartupCatalog: Sendable {
  let items: [StartupItem]
  let skipped: Int

  static func read() -> Self {
    read(home: FileManager.default.homeDirectoryForCurrentUser.path, library: "/Library")
  }

  // Inject the two roots in tests. No search in app bundles, /System or subdirectories.
  static func read(home: String, library: String) -> Self {
    var items = [StartupItem]()
    var skipped = 0
    for (directory, scope) in [
      (home + "/Library/LaunchAgents", "Agent użytkownika"),
      (library + "/LaunchAgents", "Agent wszystkich użytkowników"),
      (library + "/LaunchDaemons", "Demon systemowy"),
    ] {
      guard !Task.isCancelled else { break }
      guard let stream = openDirectory(directory) else {
        if errno != ENOENT { skipped += 1 }
        continue
      }
      defer { closedir(stream) }
      while !Task.isCancelled {
        errno = 0
        guard let entry = readdir(stream) else {
          if errno != 0 { skipped += 1 }
          break
        }
        let name = withUnsafePointer(to: &entry.pointee.d_name) {
          $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) {
            String(validatingUTF8: $0)
          }
        }
        guard let name, candidate(name) else { continue }
        guard let job = parse(directory: dirfd(stream), name: name) else {
          skipped += 1
          continue
        }
        items.append(
          StartupItem(
            id: directory + "/" + name, label: job.label, scope: scope,
            executable: job.executable, trigger: job.trigger, suggestedName: job.suggestedName))
      }
    }
    items.sort { $0.label == $1.label ? $0.id < $1.id : $0.label < $1.label }
    return Self(items: items, skipped: skipped)
  }

  // O_NOFOLLOW applies only to the last component, so open each directory separately.
  private static func openDirectory(_ path: String) -> UnsafeMutablePointer<DIR>? {
    guard path.hasPrefix("/") else {
      errno = EINVAL
      return nil
    }
    let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
    var fd = open("/", flags)
    guard fd >= 0 else { return nil }
    for component in path.split(separator: "/") {
      let next = openat(fd, String(component), flags)
      let error = errno
      close(fd)
      guard next >= 0 else {
        errno = error
        return nil
      }
      fd = next
    }
    guard let stream = fdopendir(fd) else {
      let error = errno
      close(fd)
      errno = error
      return nil
    }
    return stream
  }

  private static func candidate(_ name: String) -> Bool {
    guard !name.hasPrefix("."), name.hasSuffix(".plist") else { return false }
    let stem = name.dropLast(6).lowercased()
    return !stem.isEmpty && !stem.hasSuffix("~")
      && ![".bak", "-bak", "_bak", ".plist.backup", ".disabled", ".orig", ".tmp", ".old"].contains(
        where: stem.hasSuffix)
  }

  private static func parse(directory: Int32, name: String) -> Job? {
    var before = stat()
    guard fstatat(directory, name, &before, AT_SYMLINK_NOFOLLOW) == 0,
      before.st_mode & S_IFMT == S_IFREG, before.st_nlink == 1,
      before.st_flags & UInt32(SF_DATALESS) == 0
    else { return nil }
    let fd = openat(directory, name, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
    guard fd >= 0 else { return nil }
    defer { close(fd) }
    var metadata = stat()
    guard fstat(fd, &metadata) == 0, metadata.st_mode & S_IFMT == S_IFREG,
      before.st_dev == metadata.st_dev, before.st_ino == metadata.st_ino,
      metadata.st_nlink == 1, metadata.st_size > 0, metadata.st_size <= 512 * 1024,
      metadata.st_flags & UInt32(SF_DATALESS) == 0
    else { return nil }
    var data = Data(count: Int(metadata.st_size))
    let complete = data.withUnsafeMutableBytes { raw -> Bool in
      guard let start = raw.baseAddress else { return false }
      var offset = 0
      while offset < raw.count {
        let n = Darwin.read(fd, start.advanced(by: offset), raw.count - offset)
        if n < 0 && errno == EINTR { continue }
        guard n > 0 else { return false }
        offset += n
      }
      return true
    }
    var end = stat()
    guard complete, fstat(fd, &end) == 0, end.st_size == metadata.st_size,
      end.st_mtimespec.tv_sec == metadata.st_mtimespec.tv_sec,
      end.st_mtimespec.tv_nsec == metadata.st_mtimespec.tv_nsec
    else { return nil }
    return try? PropertyListDecoder().decode(Job.self, from: data)
  }

  // Decode only the display fields. Never expose the full command, arguments or environment.
  private struct Job: Decodable {
    let label: String
    let executable: String?
    let trigger: String

    private enum Key: String, CodingKey {
      case label = "Label"
      case program = "Program"
      case arguments = "ProgramArguments"
      case run = "RunAtLoad"
      case keep = "KeepAlive"
      case interval = "StartInterval"
      case calendar = "StartCalendarInterval"
      case watch = "WatchPaths"
      case queue = "QueueDirectories"
    }

    init(from decoder: Decoder) throws {
      let values = try decoder.container(keyedBy: Key.self)
      let identifier = try values.decode(String.self, forKey: .label)
      guard identifier.wholeMatch(of: #/[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,199}/#) != nil else {
        throw Problem("Nieprawidłowy identyfikator usługi.")
      }
      label = identifier
      var path = try values.decodeIfPresent(String.self, forKey: .program)
      if path == nil, var arguments = try? values.nestedUnkeyedContainer(forKey: .arguments) {
        path = try? arguments.decode(String.self)
      }
      executable = path.flatMap(Self.basename)
      var conditions = [String]()
      if try values.decodeIfPresent(Bool.self, forKey: .run) == true {
        conditions.append("Po załadowaniu")
      }
      if let keep = try? values.decode(Bool.self, forKey: .keep) {
        if keep { conditions.append("Utrzymywanie działania") }
      } else if (try? values.nestedContainer(keyedBy: Key.self, forKey: .keep)) != nil {
        conditions.append("Warunkowe wznawianie")
      }
      if let seconds = try? values.decode(Int.self, forKey: .interval), seconds > 0 {
        if seconds % 3600 == 0 {
          conditions.append("Co \(seconds / 3600) godz.")
        } else if seconds % 60 == 0 {
          conditions.append("Co \(seconds / 60) min")
        } else {
          conditions.append("Co \(seconds) s")
        }
      }
      if let date = try? values.decode([String: Int].self, forKey: .calendar) {
        conditions.append(Self.calendar(date))
      } else if let dates = try? values.nestedUnkeyedContainer(forKey: .calendar), !dates.isAtEnd {
        conditions.append("Według kalendarza")
      }
      if values.contains(.watch) { conditions.append("Zmiana plików") }
      if values.contains(.queue) { conditions.append("Niepusty katalog") }
      trigger =
        conditions.isEmpty ? "Brak stałego harmonogramu" : conditions.joined(separator: " · ")
    }

    private static func calendar(_ date: [String: Int]) -> String {
      guard let hour = date["Hour"], let minute = date["Minute"], (0...23).contains(hour),
        (0...59).contains(minute)
      else { return "Według kalendarza" }
      let time = String(format: "%02d:%02d", hour, minute)
      if date.count == 2 { return "Codziennie " + time }
      guard date.count == 3, let day = date["Weekday"], (0...7).contains(day) else {
        return "Według kalendarza"
      }
      let days = ["Niedziela", "Poniedziałek", "Wtorek", "Środa", "Czwartek", "Piątek", "Sobota"]
      return days[day % 7] + " " + time
    }

    private static func basename(_ path: String) -> String? {
      guard !path.hasSuffix("/"), !path.hasPrefix("-"), !path.contains(" -"),
        !path.contains("="), !path.contains("://"), !path.contains(where: { $0.isNewline }),
        let name = path.split(separator: "/").last,
        name.wholeMatch(of: #/[A-Za-z0-9_][A-Za-z0-9_.+-]{0,79}/#) != nil
      else { return nil }
      return String(name)
    }

    var suggestedName: String {
      let tokens = Set(
        (label + "." + (executable ?? "")).lowercased().split { !$0.isLetter && !$0.isNumber })
      if tokens.contains("ocr") { return "Rozpoznawanie tekstu (OCR)" }
      if tokens.contains("e2e") { return "Testy całego procesu (E2E)" }
      if !tokens.isDisjoint(with: ["snapshot", "snapshots"]) && tokens.contains("pull") {
        return "Pobieranie migawek"
      }
      if tokens.contains("llm") { return "Obsługa modelu językowego (LLM)" }
      if !tokens.isDisjoint(with: ["update", "updater"]) { return "Sprawdzanie aktualizacji" }
      if tokens.contains("sync") { return "Synchronizacja danych" }
      if tokens.contains("backup") { return "Tworzenie kopii zapasowych" }
      return "Usługa w tle · " + (label.split(separator: ".").last.map(String.init) ?? label)
    }
  }
}
