import AppKit
import SwiftUI
import os

enum Job { case watch, browse, archive, cloud }

// Directory visits can arrive in bursts. Buffer only the newest name so a large flat
// folder stays visible even when there are no subsequent directory events.
struct ScanActivity: Sendable {
  private let pending = OSAllocatedUnfairLock(initialState: String?.none)
  private let feed = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))

  func visit(_ name: String) {
    // One wakeup per display interval, regardless of how many folders we visit in between.
    let notify = pending.withLock { current in
      defer { current = name }
      return current == nil
    }
    if notify { feed.continuation.yield(()) }
  }
  func finish() { feed.continuation.finish() }

  @MainActor
  func display(_ update: (String) -> Void) async {
    var previous: String?
    for await _ in feed.stream {
      guard !Task.isCancelled else { return }
      let name = pending.withLock { current in
        defer { current = nil }
        return current
      }
      guard let name else { continue }
      let label = Self.label(name)
      if label != previous {
        update(label)
        previous = label
      }
      do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
    }
  }

  static func label(_ name: String) -> String {
    guard let last = name.split(separator: "/").last else { return "Katalog główny" }
    let separators = CharacterSet.controlCharacters.union(.whitespacesAndNewlines)
    let words = last.components(separatedBy: separators).filter { !$0.isEmpty }
    let clean = words.joined(separator: " ")
    guard !clean.isEmpty else { return "Folder" }
    return clean.count > 60 ? String(clean.prefix(59)) + "…" : clean
  }
}

// A custom root may have no corresponding permission row. A failed automatic
// read must not be retried on each tick, even when other roots are healthy.
struct WatchFailures {
  private var paused = [String: ReadStatus]()
  private let key = "pausedWatchRoots"
  init(prefs: UserDefaults) {
    let saved = prefs.dictionary(forKey: key) as? [String: String] ?? [:]
    paused = saved.compactMapValues(ReadStatus.init(rawValue:))
  }
  mutating func update(_ reports: [Report], paths: [String], prefs: UserDefaults) {
    paused = paused.filter { paths.contains($0.key) }
    for r in reports {
      if r.hasMeasurement {
        paused[r.path] = nil
      } else if let status = r.rootStatus, status != .skipped,
        r.excluded == nil, r.accessFailures == nil
      {
        paused[r.path] = status
      }
    }
    prefs.set(paused.mapValues(\.rawValue), forKey: key)
  }
  func placeholder(_ path: String, scope: AccessScope) -> Report? {
    guard let state = paused[path] else { return nil }
    return .unreadable(
      path, scope: scope, status: state,
      reason: state.rawValue
        + " • po przywróceniu folderu wybierz „Zmierz foldery” w Zajętości dysku.",
      observe: false)
  }
}

@MainActor
final class Monitor: ObservableObject {
  let advisor: AdvisorSession
  let cleanup: NPMCleanup
  @Published var cleanupSheet: CleanupSheet?
  @Published private(set) var cleanupReviewer: CleanupReviewer = .off

  private static let reviewKey = "cleanupReviewer"
  private static func reviewer(in prefs: UserDefaults) -> CleanupReviewer {
    guard prefs.object(forKey: reviewKey) != nil else { return .off }
    // A corrupted preference must never silently remove the review step.
    return CleanupReviewer(rawValue: prefs.string(forKey: reviewKey) ?? "") ?? .codex
  }

  func openCleanup(_ category: CleanupCategory) {
    guard running == nil, !cleanup.busy, cleanupSheet == nil else { return }
    cleanup.choose(category)
    cleanupSheet = .files
  }

  func setCleanupReviewer(_ reviewer: CleanupReviewer) {
    guard cleanupSheet == nil, !cleanup.busy else { return }
    cleanup.discardReview()
    prefs.set(reviewer.rawValue, forKey: Self.reviewKey)
    cleanupReviewer = reviewer
  }

  @Published var showAdvisor = false
  @Published var configured = false
  @Published var recording = false
  @Published var live: Sample?
  @Published var history: [Sample] = []
  @Published var snapshots: [Snapshot] = []
  @Published private(set) var historyGeneration = 0
  @Published var paths = [String]()
  @Published var running: Job?
  @Published var progress = ""
  @Published private(set) var scanFolder: String?
  var stoppingScan: Bool { running != nil && scanID == nil }
  @Published private(set) var recoveryScanning = false
  @Published private(set) var recoveryError: String?
  @Published var message: String?
  @Published var explorer: Report?
  @Published var cloudReport: Report?
  @Published var cloudMeasuredAt: Date?
  @Published var cloudError: String?
  private(set) var scanVolume: String?
  @Published var archive: ArchiveSelection?
  @Published private(set) var exporting = false
  @Published var storageError: String?
  @Published var interval = 15
  @Published var lastError: String?
  private var db: History?
  private var worker: Task<([Report], ArchiveSelection?), Error>?
  private var scanID: UUID?
  private var timer: Timer?
  private var due = Date.distantPast
  private var nextPrune = Date().addingTimeInterval(86400)
  let isPreview: Bool
  let prefs: UserDefaults
  let access: AccessCenter
  private var failures: WatchFailures
  static let isQA = Bundle.main.bundleIdentifier == "pl.szymonpaczos.MyCleanPreview"
  static let home = FileManager.default.homeDirectoryForCurrentUser.path

  // Isolated state for tests. No timer, automatic startup scan or user database.
  init(
    previewPreferences: UserDefaults, home: String, advisor: AdvisorSession? = nil,
    cleanup: NPMCleanup? = nil
  ) {
    self.cleanup = cleanup ?? NPMCleanup(home: URL(fileURLWithPath: home), trash: nil)
    self.advisor =
      advisor ?? AdvisorSession(send: { _ in throw AdvisorClient.Failure.missing("Codex") })
    isPreview = true
    prefs = previewPreferences
    cleanupReviewer = Self.reviewer(in: prefs)
    failures = WatchFailures(prefs: prefs)
    access = AccessCenter(prefs: prefs, home: home)
    configured = true
  }

  init() {
    advisor = AdvisorSession()
    isPreview = false
    prefs = Self.isQA ? UserDefaults(suiteName: "local.myclean.preview")! : .standard
    failures = WatchFailures(prefs: prefs)
    access = AccessCenter(prefs: prefs, home: Self.home)
    let folder =
      Self.isQA
      ? FileManager.default.temporaryDirectory.appendingPathComponent("MyCleanPreview")
      : FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("MyCleanMacTool")
    let home = URL(fileURLWithPath: Self.home, isDirectory: true)
    let target = NPMTrash(
      home: home, directory: folder.appendingPathComponent("npm-trash", isDirectory: true))
    let journal = DecisionJournal(
      directory: Self.isQA ? nil : folder.appendingPathComponent("ai-decisions", isDirectory: true))
    cleanup = NPMCleanup(home: home, trash: Self.isQA ? nil : target, journal: journal)
    cleanupReviewer = Self.reviewer(in: prefs)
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
    advisor.restore(self, store: db)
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
    if sources != paths { scopeChanged() }
    paths = sources
    failures.update([], paths: paths, prefs: prefs)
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
      if let live, live.disk != sample.disk {
        advisor.scopeChanged()
        cleanup.discardReview()
      }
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
          scan(.watch, roots: paths, automatic: true)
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
    scopeChanged()
    paths = roots
    failures.update([], paths: paths, prefs: prefs)
    prefs.set(paths, forKey: "roots")
    if recording && !paths.isEmpty { scan(.watch, roots: paths, automatic: true) }
  }

  func clearCloudIfNeeded() {
    guard !access.scope.enabled.contains(.icloud) else { return }
    if running == .cloud { cancel() }
    cloudReport = nil
    cloudMeasuredAt = nil
    cloudError = nil
  }

  func scopeChanged() {
    advisor.scopeChanged()
    cleanup.discardReview()
    cleanup.cancel()
    clearCloudIfNeeded()
    if running == .watch { cancel() }
    recoveryError = recoveryScanning ? Self.changedScope : nil
    snapshots.removeAll()
    due = .distantPast
  }
  private static let changedScope = "Zakres pomiarów się zmienił. Uruchom skan ponownie."

  func refreshAfterCleanup() {
    guard !isPreview, !Self.isQA else { return }
    // Refresh on dismissal so the previous estimate is not presented as the outcome.
    if running == nil, !paths.isEmpty {
      scan(.watch, roots: paths, automatic: true)
    } else {
      due = .distantPast
    }
  }

  func scanForRecovery() {
    guard !recoveryScanning, cleanupSheet == nil, !cleanup.busy else { return }
    guard running == nil || (running == .watch && scanID != nil) else {
      recoveryError = "Zaczekaj na zakończenie bieżącego skanu."
      return
    }
    guard !paths.isEmpty else {
      recoveryError = "Wybierz obserwowane foldery w ustawieniach skanu."
      return
    }
    recoveryError = nil
    recoveryScanning = true
    // Every watch already collects the estimate. A new one must respect paused roots.
    if running == nil { scan(.watch, roots: paths, automatic: true) }
  }

  func cancelRecovery() {
    guard running == .watch, !stoppingScan else { return }
    cancel()
    if !recoveryScanning { recoveryError = "Anulowano skan." }
  }

  func scan(_ job: Job, roots: [String], automatic: Bool = false, expectedVolume: String? = nil) {
    guard running == nil, !roots.isEmpty, cleanupSheet == nil, !cleanup.busy else { return }
    if job == .cloud {
      guard access.scope.enabled.contains(.icloud),
        roots == [CloudSpace.drive(in: access.scope.home)]
      else {
        clearCloudIfNeeded()
        cloudError = "Sprawdź dostęp do iCloud Drive."
        return
      }
      cloudError = nil
    }
    scanVolume = expectedVolume
    let id = UUID()
    scanID = id
    if job == .watch { due = Date().addingTimeInterval(Double(interval * 60)) }
    running = job
    progress = "Rozpoczynam odczyt…"
    if job == .browse { explorer = nil }
    let scope = job == .watch || job == .cloud ? access.scope : nil
    let started = Date()
    let previousFailures = failures
    let activity = job == .watch ? ScanActivity() : nil
    let display = activity.map { activity in
      Task { @MainActor [weak self] in
        await activity.display { name in
          guard let self, self.scanID == id else { return }
          self.scanFolder = name
        }
      }
    }
    let task = Task.detached(priority: .utility) {
      [weak self] () throws -> ([Report], ArchiveSelection?) in
      var reports = [Report]()
      var plan: Archive?
      for path in roots {
        try Task.checkCancellation()
        if automatic, let scope, let paused = previousFailures.placeholder(path, scope: scope) {
          reports.append(paused)
          continue
        }
        let label = (path as NSString).lastPathComponent
        let progress: (Int) -> Void = { [weak self] n in
          Task { @MainActor in
            guard let self, self.scanID == id else { return }
            self.progress = "\(label) · \(n.formatted()) wpisów"
          }
        }
        progress(0)
        do {
          let result = try Scanner.scan(
            path, archive: job == .archive, development: job == .watch, scope: scope,
            expectedVolume: expectedVolume, folder: activity?.visit, progress: progress)
          reports.append(result.0)
          plan = result.1
        } catch {
          guard job == .watch, let scope, !Task.isCancelled else { throw error }
          reports.append(
            .unreadable(
              path, scope: scope, status: .unavailable,
              reason: error.localizedDescription, observe: false))
        }
      }
      return (reports, plan.map(ArchiveSelection.init(plan:)))
    }
    worker = task
    Task {
      var completed = false
      defer {
        scanID = nil
        display?.cancel()
        activity?.finish()
        scanFolder = nil
        if recoveryScanning { recoveryScanning = false }
        scanVolume = nil
        running = nil
        progress = ""
        worker = nil
        if completed { advisor.scanned(self) }
      }
      do {
        let (reports, plan) = try await task.value
        guard scanID == id else { return }
        switch job {
        case .watch:
          guard scope?.key == access.scope.key, paths == roots else {
            if recoveryScanning { recoveryError = Self.changedScope }
            return
          }
          access.applyFailures(reports, started: started)
          if cloudReport != nil { clearCloudIfNeeded() }
          failures.update(reports, paths: paths, prefs: prefs)
          guard scope?.key == access.scope.key else {
            advisor.scopeChanged()
            snapshots.removeAll()
            recoveryError = "Utracono dostęp do części folderów. Sprawdź Dostępy i ponów skan."
            return
          }
          let point = try Sample.measure()
          live = point
          let snap = Snapshot(sample: point, reports: reports)
          let measured = snap.recovery != nil
          if !measured {
            recoveryError =
              "Brak odczytu folderów. Sprawdź Dostępy i wybierz „Zmierz foldery” na ekranie „Zajętość dysku”."
            // A failed read is not a zero-byte estimate. Keep the last valid measurement.
            if recoveryScanning || snapshots.last?.recovery != nil { return }
          }
          if recording {
            try db?.save(snap, kind: "folders", time: point.time)
            try storeSample(point)
          }
          if measured { recoveryError = nil }
          access.updateEvidence(reports)
          snapshots.append(snap)
          snapshots = Array(snapshots.suffix(200))
          completed = measured
        case .cloud:
          guard access.scope.enabled.contains(.icloud) else {
            clearCloudIfNeeded()
            return
          }
          guard let report = reports.first, report.hasMeasurement else {
            cloudError =
              "Nie udało się odczytać lokalnego folderu iCloud Drive. Sprawdź Dostępy i ustawienia iCloud."
            return
          }
          cloudReport = report
          cloudMeasuredAt = Date()
        case .archive: archive = plan
        case .browse: explorer = reports.first
        }
      } catch {
        guard scanID == id else { return }
        if recoveryScanning {
          recoveryError = error.localizedDescription
        } else if job == .cloud {
          cloudError = error.localizedDescription
        } else {
          message = error.localizedDescription
        }
      }
    }
  }
  func cancel() {
    guard let worker, scanID != nil else { return }
    // Reject queued progress and results even if the worker has already finished.
    scanID = nil
    scanFolder = nil
    worker.cancel()
    if running == .cloud { cloudError = "Anulowano odczyt iCloud Drive." }
    if recoveryScanning { recoveryError = "Anulowano skan." }
    progress = "Zatrzymywanie…"
  }
  func clear() {
    do {
      try db?.clear()
      advisor.clearChat()
      advisor.clearAnalyses()
      historyGeneration += 1
      recoveryError = nil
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
    guard !exporting, let selection = archive, let homeVolume = live?.disk else { return }
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.json]
    panel.nameFieldStringValue = "Plan archiwum.json"
    panel.message =
      "Plan zawiera ścieżki wszystkich pozycji, również pominiętych. Zapisz go na Macu poza skanowanym folderem."
    guard panel.runModal() == .OK, let url = panel.url else { return }
    exporting = true
    Task {
      defer { exporting = false }
      do {
        try await Task.detached(priority: .userInitiated) {
          try selection.save(to: url, homeVolume: homeVolume)
        }.value
      } catch { message = error.localizedDescription }
    }
  }
}
