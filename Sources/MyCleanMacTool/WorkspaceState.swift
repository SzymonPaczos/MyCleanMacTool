import SwiftUI

/// Transient state owned by one Shell. Queries, paths and snapshots never go to defaults.
@Observable
final class WorkspaceState {
  private var swingIDs: [Int: DiskSwing.ID] = [:]
  var diagnosticEnd: Double?
  var startupQuery = ""
  var startupID: String?
  var watchedSelection: String?

  func visibleReport(
    _ report: Report, external: String?, home: String?, mount: ExternalVolume? = nil
  ) -> Report? {
    if let external {
      guard !external.isEmpty, report.volume.caseInsensitiveCompare(external) == .orderedSame
      else { return nil }
      if let mount, !mount.matches(report.volume, path: report.path) { return nil }
      return report
    }
    // A failed observation of a home folder may have no volume ID. Show its
    // status, but never let that substitute for an ID during a subsequent read.
    if report.volume.isEmpty { return report.rootStatus == nil ? nil : report }
    return report.volume.uppercased() == home?.uppercased() ? report : nil
  }

  func selectSwing(_ id: DiskSwing.ID, hours: Int) {
    swingIDs[hours] = id
  }

  func selection(in swings: [DiskSwing], hours: Int) -> Int? {
    guard let id = swingIDs[hours] else { return swings.indices.first }
    return swings.firstIndex { $0.id == id } ?? swings.indices.first
  }

  func visibleStartupID(in items: [StartupItem]) -> String? {
    if let startupID, items.contains(where: { $0.id == startupID }) { return startupID }
    return items.first?.id
  }

  // Keep the latest report by volume, not a second history of scans.
  private var reports: [String: Report] = [:]

  func remember(_ report: Report) {
    guard report.hasMeasurement else { return }
    reports[report.volume.uppercased()] = report
  }

  func recall(volume: String?) -> Report? {
    guard let volume, !volume.isEmpty else { return nil }
    return reports[volume.uppercased()]
  }

  func forget(volume: String?) {
    if let volume { reports.removeValue(forKey: volume.uppercased()) }
  }

  private struct FolderKey: Hashable {
    let volume: String
    let path: String

    init(_ report: Report) {
      volume = report.volume.uppercased()
      path = report.path
    }
  }

  struct FolderState: Equatable {
    var query = ""
    var selected: String?
  }

  private var folders: [FolderKey: FolderState] = [:]

  subscript(folder report: Report) -> FolderState {
    get { folders[FolderKey(report)] ?? FolderState() }
    set {
      guard report.hasMeasurement else { return }
      folders[FolderKey(report)] = newValue == FolderState() ? nil : newValue
    }
  }
}

/// Direct previews of a single screen can run without the parent Shell.
@propertyWrapper
struct SessionWorkspace: DynamicProperty {
  @Environment(WorkspaceState.self) private var shared: WorkspaceState?
  @State private var local = WorkspaceState()

  var wrappedValue: WorkspaceState { shared ?? local }
}
