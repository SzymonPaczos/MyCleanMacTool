import Foundation

enum LocalTools {
  static func output(_ path: String, _ args: [String], timeout: Double = 12) -> Data? {
    let p = Process()
    let pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    p.environment = [
      "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
      "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "LC_ALL": "C",
    ]
    do { try p.run() } catch { return nil }
    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
      if p.isRunning { p.terminate() }
    }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return p.terminationStatus == 0 ? data : nil
  }

  static func dictionary(_ path: String, _ args: [String]) -> [String: Any]? {
    guard let data = output(path, args) else { return nil }
    return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
  }

  static func backups() -> [BackupSource] {
    var result = [BackupSource]()
    let local = output("/usr/bin/tmutil", ["listlocalsnapshots", "/"])
    let names = local.map { String(decoding: $0, as: UTF8.self).components(separatedBy: .newlines) }
    result.append(BackupSource(name: "Migawki lokalne", names: names, suffix: "local"))
    guard
      let destinations = dictionary("/usr/bin/tmutil", ["destinationinfo", "-X"])?["Destinations"]
        as? [[String: Any]]
    else { return result }
    for dest in destinations where dest["Kind"] as? String == "Local" {
      let title = dest["Name"] as? String ?? "Dysk Time Machine"
      var names: [String]?
      if let mount = dest["MountPoint"] as? String, mount.hasPrefix("/Volumes/"),
        let entries = dictionary(
          "/usr/sbin/diskutil", ["apfs", "listSnapshots", mount, "-plist"])?["Snapshots"]
          as? [[String: Any]]
      {
        names = entries.compactMap { $0["SnapshotName"] as? String }
      }
      result.append(BackupSource(name: title, names: names, suffix: "backup"))
    }
    return result
  }

  static func docker() -> [DockerRow]? {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    let socket = home + "/.docker/run/docker.sock"
    var info = stat()
    guard lstat(socket, &info) == 0, info.st_mode & S_IFMT == S_IFSOCK,
      let data = output(
        "/Applications/Docker.app/Contents/Resources/bin/docker",
        [
          "--host", "unix://" + socket, "system", "df", "--format",
          "{{.Type}}|{{.TotalCount}}|{{.Active}}|{{.Size}}|{{.Reclaimable}}",
        ], timeout: 30)
    else { return nil }
    let rows = String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap {
      DockerRow(String($0))
    }
    return rows.isEmpty ? nil : rows
  }
}

struct DockerRow: Identifiable {
  let title: String, count: String, active: String, size: String, potential: String
  var id: String { title }
  init?(_ line: String) {
    let parts = line.components(separatedBy: "|")
    guard parts.count == 5 else { return nil }
    title =
      [
        "Images": "Obrazy", "Containers": "Kontenery", "Local Volumes": "Wolumeny lokalne",
        "Build Cache": "Cache kompilacji",
      ][parts[0]] ?? parts[0]
    count = parts[1]
    active = parts[2]
    size = parts[3]
    potential = parts[4]
  }
}

struct BackupSource {
  let name: String
  let dates: [String]?
  init(name: String, names: [String]?, suffix: String) {
    self.name = name
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd-HHmmss"
    dates = names?.compactMap { value -> String? in
      let parts = value.split(separator: ".")
      guard parts.count == 5, parts.prefix(3) == ["com", "apple", "TimeMachine"],
        String(parts[4]) == suffix, let date = formatter.date(from: String(parts[3])),
        formatter.string(from: date) == parts[3]
      else { return nil }
      let raw = String(parts[3])
      return
        "\(raw.prefix(10))   \(raw.suffix(6).prefix(2)):\(raw.suffix(4).prefix(2)):\(raw.suffix(2))"
    }.sorted(by: >)
  }
}
