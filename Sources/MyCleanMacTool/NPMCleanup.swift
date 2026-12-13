import Foundation
import SwiftUI

enum CleanupSheet: Int, Identifiable {
  case files, history
  var id: Int { rawValue }
}

struct CleanupOutcome: Equatable {
  let id: UUID
  let restored: Bool
  let bytes: Int64
  let change: Int64?
  let warning: String?

  static func balance(before: Sample, after: Sample?) -> Int64? {
    guard let after, after.disk == before.disk, !before.disk.isEmpty,
      after.time >= before.time, before.total > 0, after.total > 0,
      (0...before.total).contains(before.free), (0...after.total).contains(after.free)
    else { return nil }
    return after.free - before.free
  }
}

/// One explicit user selection. Only the dedicated inventory can create a plan.
/// Neither old scan entries nor model responses are accepted as file operations.
@MainActor
final class NPMCleanup: ObservableObject {
  @Published private(set) var files: [NPMBlob] = []
  @Published private(set) var receipts: [TrashReceipt] = []
  @Published private(set) var working: String?
  @Published private(set) var error: String?
  @Published private(set) var outcome: CleanupOutcome?
  @Published private(set) var allowed = false
  @Published private(set) var canCancel = false
  var busy: Bool { working != nil }

  private let home: URL
  private let trash: NPMTrash?
  private let measure: @Sendable () throws -> Sample
  private var plan: Scope?
  private var cancelWork: (() -> Void)?
  private var needsScan = false
  private struct Scope: Equatable {
    let roots: [String]
    let access: String
    let disk: String?
    @MainActor init(_ model: Monitor) {
      roots = model.paths
      access = model.access.scope.key
      disk = model.live?.disk
    }
  }

  init(
    home: URL, trash: NPMTrash?,
    measure: @escaping @Sendable () throws -> Sample = { try Sample.measure() }
  ) {
    self.home = home
    self.trash = trash
    self.measure = measure
  }

  static func coversCache(home: String, paths: [String]) -> Bool {
    let roots = [
      "", "/.npm", "/.npm/_cacache", "/.npm/_cacache/content-v2",
      "/.npm/_cacache/content-v2/sha512",
    ]
    return roots.contains { suffix in
      paths.contains(home + suffix) || paths.contains(home + suffix + "/")
    }
  }

  private func permitted(_ model: Monitor) -> Bool {
    model.access.home == home.path && Self.coversCache(home: home.path, paths: model.paths)
      && model.access.scope.excluded(home.path + "/.npm/_cacache") == nil
  }

  func prepare(_ model: Monitor, historyOnly: Bool) {
    guard !busy else { return }
    files = []
    plan = nil
    outcome = nil
    error = nil
    allowed = permitted(model)
    guard let trash else {
      error = "Porządki są wyłączone w podglądzie aplikacji."
      return
    }
    let scope = Scope(model)
    let listFiles = !historyOnly && allowed && model.running == nil
    if !historyOnly && !listFiles {
      error =
        allowed
        ? "Zaczekaj na zakończenie skanu i odśwież listę."
        : "Pamięć npm jest poza zakresem. W ustawieniach skanu wybierz katalog domowy lub folder ~/.npm."
    }
    working = listFiles ? "Sprawdzam pliki npm…" : "Odczytuję historię…"
    canCancel = listFiles
    let worker = Task.detached(priority: .userInitiated) { [home] in
      let history = try trash.history()
      let items = listFiles ? try NPMCache.inventory(home: home) : []
      try Task.checkCancellation()
      return (history, items)
    }
    cancelWork = { worker.cancel() }
    Task {
      defer { finish() }
      do {
        let (history, items) = try await worker.value
        receipts = history
        guard listFiles else { return }
        guard !worker.isCancelled, scope == Scope(model), permitted(model) else {
          error = "Sprawdzanie przerwane. Odśwież listę."
          return
        }
        files = items
        plan = scope
      } catch {
        self.error = Self.reason(error)
      }
    }
  }

  func move(_ selected: [NPMBlob], model: Monitor) {
    guard !busy else { return }
    guard let trash, let plan, plan == Scope(model), permitted(model),
      model.running == nil, !selected.isEmpty, Set(selected.map(\.id)).count == selected.count,
      Set(selected).isSubset(of: Set(files))
    else {
      error =
        "Nie można potwierdzić wyboru. Po zakończeniu skanu odśwież listę i zaznacz pliki ponownie."
      return
    }
    perform(trash, restoring: nil, model: model) { try trash.move(selected) }
  }

  func restore(_ receipt: TrashReceipt, model: Monitor) {
    guard !busy else { return }
    guard let trash, model.running == nil, model.access.home == home.path,
      let saved = receipts.first(where: { $0.id == receipt.id && $0.canRestore })
    else {
      error = "Nie można przywrócić tej pozycji. Po zakończeniu skanu odśwież historię."
      return
    }
    perform(trash, restoring: saved, model: model) { try trash.restore(saved) }
  }

  private func perform(
    _ trash: NPMTrash, restoring previous: TrashReceipt?, model: Monitor,
    action: @escaping @Sendable () throws -> TrashReceipt
  ) {
    let expectedDisk = model.live?.disk
    working = previous == nil ? "Sprawdzam wybór i przenoszę do Kosza…" : "Przywracam pliki npm…"
    error = nil
    outcome = nil
    plan = nil
    canCancel = true
    let worker = Task.detached(priority: .userInitiated) { [measure] in
      let before = try measure()
      guard expectedDisk == nil || before.disk == expectedDisk else {
        throw Problem("Dysk zmienił się od ostatniego skanu. Ponów pomiar.")
      }
      try Task.checkCancellation()
      let receipt = try action()
      let change = CleanupOutcome.balance(before: before, after: try? measure())
      let amount =
        previous.map { max(0, $0.remainingBytes - receipt.remainingBytes) } ?? receipt.movedBytes
      return CleanupOutcome(
        id: receipt.id, restored: previous != nil, bytes: amount, change: change,
        warning: receipt.warning)
    }
    cancelWork = { worker.cancel() }
    Task {
      defer {
        files = []
        needsScan = true
        finish()
        if model.cleanupSheet == nil { close(model) }
      }
      do { outcome = try await worker.value } catch { self.error = Self.reason(error) }
      canCancel = false
      do { receipts = try await Task.detached { try trash.history() }.value } catch {
        self.error = Self.reason(error)
      }
    }
  }

  private static func reason(_ issue: Error) -> String {
    if issue is CancellationError { return "Przerwano. Sprawdź stan plików w historii porządków." }
    return issue.localizedDescription
  }

  func cancel() {
    guard canCancel else { return }
    canCancel = false
    working = "Zatrzymuję…"
    cancelWork?()
  }

  private func finish() {
    cancelWork = nil
    canCancel = false
    working = nil
  }

  func close(_ model: Monitor) {
    guard !busy else {
      cancel()
      return
    }
    files = []
    plan = nil
    receipts = []
    if needsScan {
      needsScan = false
      model.refreshAfterCleanup()
    }
  }
}
