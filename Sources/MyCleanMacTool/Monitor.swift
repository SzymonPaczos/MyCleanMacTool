import AppKit
import SwiftUI

enum Job { case watch, browse, archive }

@MainActor
final class Monitor: ObservableObject {
  @Published var configured = false
  @Published var recording = false
  @Published var live: Sample?
  @Published var history: [Sample] = []
  @Published var snapshots: [Snapshot] = []
  @Published var paths = [String]()
  @Published var running: Job?
  @Published var progress = ""
  @Published var message: String?
  @Published var explorer: Report?
  @Published var archive: Archive?
  @Published var storageError: String?
  @Published var interval = 15
  @Published var lastError: String?
  private var db: History?
  private var worker: Task<([Report], Archive?), Error>?
  private var timer: Timer?
  private var due = Date.distantPast
  private var nextPrune = Date().addingTimeInterval(86400)
  let prefs: UserDefaults
  let access: AccessCenter
  static let isQA = Bundle.main.bundleIdentifier == "pl.szymonpaczos.MyCleanPreview"
  static let home = FileManager.default.homeDirectoryForCurrentUser.path

  init() {
    prefs = Self.isQA ? UserDefaults(suiteName: "local.myclean.preview")! : .standard
    access = AccessCenter(prefs: prefs, home: Self.home)
    let folder =
      Self.isQA
      ? FileManager.default.temporaryDirectory.appendingPathComponent("MyCleanPreview")
      : FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("MyCleanMacTool")
    if !prefs.bool(forKey: "configured") {
      prefs.set([Self.home], forKey: "roots")
      prefs.set(true, forKey: "recording")
      prefs.set(true, forKey: "configured")
    }
    configured = prefs.bool(forKey: "configured")
    recording = prefs.bool(forKey: "recording") && configured
    paths = prefs.stringArray(forKey: "roots") ?? []
    interval = max(
      1, prefs.integer(forKey: "interval") == 0 ? 15 : prefs.integer(forKey: "interval"))
    do {
      let store = try History(url: folder.appendingPathComponent("measurements.sqlite"))
      db = store
      try store.prune()
      let now = Date().timeIntervalSince1970
      history = try store.load(Sample.self, kind: "disk", since: now - 90 * 86400, limit: 140000)
      snapshots = try store.load(Snapshot.self, kind: "folders", since: now - 8 * 86400, limit: 200)
        .filter { $0.reports.map(\.path) == paths }
      access.updateEvidence(snapshots.last?.reports ?? [])
      let key = access.scope.key
      snapshots.removeAll { $0.reports.contains { $0.scopeKey != key } }
    } catch { storageError = error.localizedDescription }
    if configured { tick() }
    timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
      Task { @MainActor in
        guard let self, self.recording else { return }
        self.tick()
      }
    }
  }

  var suggestions: [String] {
    [
      "Library/Caches", "Library/Logs", "Library/Developer", ".cache", ".npm", ".ollama/models",
      ".cargo/registry",
      "Library/Containers/com.docker.docker/Data/vms",
    ].map { Self.home + "/" + $0 }
      .filter { access.scope.excluded($0) == nil && FileManager.default.fileExists(atPath: $0) }
  }
  func configure(_ sources: [String], record: Bool) {
    if sources != paths { snapshots.removeAll() }
    paths = sources
    prefs.set(paths, forKey: "roots")
    configured = true
    prefs.set(true, forKey: "configured")
    setRecording(record)
    if !record { tick() }
  }
  func setRecording(_ enabled: Bool) {
    recording = enabled
    prefs.set(enabled, forKey: "recording")
    if enabled {
      due = .distantPast
      tick()
    } else if running == .watch {
      cancel()
    }
  }

  func tick() {
    do {
      let sample = try Sample.measure()
      live = sample
      lastError = nil
      if recording {
        if history.last.map({ $0.disk != sample.disk || $0.time > sample.time }) == true {
          history.removeAll()
          snapshots.removeAll()
        }
        if let previous = history.last, sample.time - previous.time <= 105,
          abs(sample.used - previous.used) >= 2_147_483_648
        {
          due = .distantPast
        }
        try storeSample(sample)
        if sample.date >= nextPrune {
          try db?.prune()
          history.removeAll { $0.time < sample.time - 90 * 86400 }
          snapshots.removeAll { $0.sample.time < sample.time - 8 * 86400 }
          nextPrune = sample.date.addingTimeInterval(86400)
        }
        if due.timeIntervalSinceNow <= 1 && running == nil && !paths.isEmpty {
          scan(.watch, roots: paths)
        }
      }
    } catch { lastError = error.localizedDescription }
  }

  private func storeSample(_ sample: Sample) throws {
    try db?.save(sample, kind: "disk", time: sample.time)
    history.append(sample)
  }

  func setInterval(_ value: Int) {
    prefs.set(value, forKey: "interval")
    due = Date().addingTimeInterval(Double(value * 60))
  }

  func updateRoots(_ roots: [String]) {
    paths = roots
    prefs.set(paths, forKey: "roots")
    snapshots.removeAll()
    due = .distantPast
    if recording && !paths.isEmpty { scan(.watch, roots: paths) }
  }

  func scopeChanged() {
    if running == .watch { cancel() }
    snapshots.removeAll()
    due = .distantPast
  }
  func scan(_ job: Job, roots: [String]) {
    guard running == nil, !roots.isEmpty else { return }
    if job == .watch { due = Date().addingTimeInterval(Double(interval * 60)) }
    running = job
    progress = "Rozpoczynam odczyt…"
    if job == .browse { explorer = nil }
    if job == .archive { archive = nil }
    let scope = job == .watch ? access.scope : nil
    let task = Task.detached(priority: .utility) { [weak self] () throws -> ([Report], Archive?) in
      var reports = [Report]()
      var plan: Archive?
      for path in roots {
        try Task.checkCancellation()
        let label = (path as NSString).lastPathComponent
        let progress: (Int) -> Void = { [weak self] n in
          Task { @MainActor in self?.progress = "\(label) · \(n.formatted()) wpisów" }
        }
        progress(0)
        do {
          let result = try Scanner.scan(
            path, archive: job == .archive, development: job == .watch, scope: scope,
            progress: progress)
          reports.append(result.0)
          plan = result.1
        } catch {
          if job != .watch || Task.isCancelled { throw error }
          reports.append(
            Report(
              path: path, volume: "", skipped: 1, errors: [error.localizedDescription],
              scopeKey: scope?.key))
        }
      }
      return (reports, plan)
    }
    worker = task
    Task {
      defer {
        running = nil
        progress = ""
        worker = nil
      }
      do {
        let (reports, plan) = try await task.value
        guard !task.isCancelled else { return }
        switch job {
        case .watch:
          guard scope?.key == access.scope.key else { return }
          access.updateEvidence(reports)
          for key in reports.flatMap({ $0.denied ?? [] }) {
            if let area = Area(rawValue: key) { access.set(.denied, for: area) }
          }
          if scope?.key != access.scope.key {
            snapshots.removeAll()
            due = .distantPast
            return
          }
          let point = try Sample.measure()
          live = point
          let snap = Snapshot(sample: point, reports: reports)
          if recording {
            try db?.save(snap, kind: "folders", time: point.time)
            try storeSample(point)
          }
          snapshots.append(snap)
          snapshots = Array(snapshots.suffix(200))
        case .archive: archive = plan
        case .browse: explorer = reports.first
        }
      } catch {
        if !task.isCancelled { message = error.localizedDescription }
      }
    }
  }
  func cancel() {
    worker?.cancel()
    progress = "Zatrzymywanie…"
  }
  func clear() {
    do {
      try db?.clear()
      snapshots.removeAll()
      history.removeAll()
      if recording { tick() }
    } catch { message = error.localizedDescription }
  }
  func choose() -> String? {
    let picker = NSOpenPanel()
    picker.canChooseFiles = false
    picker.canChooseDirectories = true
    picker.prompt = "Wybierz folder"
    picker.message = "Odczyt metadanych. Aplikacja nie zmieni plików w tym folderze."
    guard picker.runModal() == .OK else { return nil }
    return picker.url?.resolvingSymlinksInPath().standardizedFileURL.path
  }
  func exportPlan() {
    guard let archive else { return }
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.json]
    panel.nameFieldStringValue = "Plan archiwum.json"
    panel.message = "Plan zawiera nazwy plików. Zapisz go na Macu poza skanowanym folderem."
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      guard !Scanner.overlaps(archive.root, url.resolvingSymlinksInPath().path),
        try Scanner.volume(url.deletingLastPathComponent().path) == live?.disk
      else {
        throw Problem("Zapisz raport poza źródłem, na dysku domowym.")
      }
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
      try encoder.encode(archive).write(to: url, options: .withoutOverwriting)
    } catch { message = error.localizedDescription }
  }
}
