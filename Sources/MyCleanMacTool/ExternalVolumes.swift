import AppKit
import Combine
import DiskArbitration

struct ExternalVolume: Identifiable, Hashable {
  let id: String
  let name: String
  let url: URL

  // Comparing saved results must not touch the drive, even after it was unplugged.
  func matches(_ volume: String, path: String) -> Bool {
    guard !id.isEmpty, id.caseInsensitiveCompare(volume) == .orderedSame,
      url.isFileURL, path.hasPrefix("/")
    else { return false }
    let root = url.standardized.path
    let candidate = URL(fileURLWithPath: path, isDirectory: true).standardized.path
    return root != "/" && (candidate == root || candidate.hasPrefix(root + "/"))
  }

  func accepts(_ folder: URL, mounted: [Self]) -> Bool {
    folder.isFileURL && mounted.contains(self) && matches(id, path: folder.path)
  }

  static func fromDescription(_ info: NSDictionary) -> Self? {
    guard info[kDADiskDescriptionVolumeNetworkKey] as? Bool != true,
      info[kDADiskDescriptionDeviceInternalKey] as? Bool == false
        || info[kDADiskDescriptionMediaRemovableKey] as? Bool == true,
      info[kDADiskDescriptionDeviceProtocolKey] as? String != "Disk Image",
      let url = info[kDADiskDescriptionVolumePathKey] as? URL,
      url.isFileURL, url.path != "/",
      let raw = info[kDADiskDescriptionVolumeUUIDKey],
      CFGetTypeID(raw as CFTypeRef) == CFUUIDGetTypeID()
    else { return nil }
    let id = CFUUIDCreateString(nil, (raw as! CFUUID)) as String
    guard id != "00000000-0000-0000-0000-000000000000" else { return nil }
    let title = info[kDADiskDescriptionVolumeNameKey] as? String ?? ""
    return Self(id: id, name: title.isEmpty ? url.lastPathComponent : title, url: url)
  }

  static func unambiguous(_ volumes: [Self]) -> [Self] {
    // Two attached copies of a drive can report the same UUID.
    let byID = Dictionary(grouping: volumes) { $0.id.uppercased() }
    let byPath = Dictionary(grouping: volumes) { $0.url.standardized.path }
    return volumes.filter {
      byID[$0.id.uppercased()]?.count == 1 && byPath[$0.url.standardized.path]?.count == 1
    }.sorted {
      let order = $0.name.localizedStandardCompare($1.name)
      return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
    }
  }

  // Read only the kernel mount table and Disk Arbitration's cached descriptions.
  // Never enumerate a directory or request access during discovery.
  static func mounted() -> [Self] {
    var mounts: UnsafeMutablePointer<statfs>?
    let count = getmntinfo_r_np(&mounts, MNT_NOWAIT)
    guard let mounts else { return [] }
    defer { free(mounts) }
    guard count > 0, let session = DASessionCreate(nil) else { return [] }
    var volumes: [Self] = []
    for index in 0..<Int(count) {
      let flags = mounts[index].f_flags
      guard flags & UInt32(MNT_LOCAL) != 0, flags & UInt32(MNT_DONTBROWSE | MNT_ROOTFS) == 0 else {
        continue
      }
      let disk = withUnsafeBytes(of: &mounts[index].f_mntfromname) { buffer -> DADisk? in
        guard let device = buffer.bindMemory(to: CChar.self).baseAddress,
          String(cString: device).hasPrefix("/dev/disk")
        else { return nil }
        // Disk Arbitration takes the BSD name, for example disk4s1.
        return DADiskCreateFromBSDName(nil, session, device.advanced(by: "/dev/".utf8.count))
      }
      guard let disk, let info = DADiskCopyDescription(disk),
        let volume = fromDescription(info as NSDictionary)
      else { continue }
      volumes.append(volume)
    }
    return unambiguous(volumes)
  }
}

@MainActor
final class ExternalVolumes: ObservableObject {
  @Published var items: [ExternalVolume] = []
  private var events: AnyCancellable?
  private var refresh: Task<Void, Never>?

  func start() {
    guard events == nil else { return }
    let center = NSWorkspace.shared.notificationCenter
    observe(center: center) { ExternalVolume.mounted() }
  }

  func observe(center: NotificationCenter, read: @escaping @Sendable () -> [ExternalVolume]) {
    guard events == nil else { return }
    let names = [
      NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification,
      NSWorkspace.didRenameVolumeNotification,
    ]
    events = Publishers.MergeMany(names.map { center.publisher(for: $0) })
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in self?.reload(read) }
    reload(read)
  }

  private func reload(_ read: @escaping @Sendable () -> [ExternalVolume]) {
    refresh?.cancel()
    refresh = Task { [weak self] in
      let next = await Task.detached(priority: .utility, operation: read).value
      guard !Task.isCancelled else { return }
      if self?.items != next { self?.items = next }
    }
  }
}
