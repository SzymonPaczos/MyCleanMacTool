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

enum NPMOperation: Sendable, Equatable {
  case move([NPMBlob])
  case restore(TrashReceipt)

  var request: CleanupReviewRequest {
    switch self {
    case .move(let files):
      return CleanupReviewRequest(
        restoring: false, count: files.count,
        bytes: files.reduce(0) { $0 + $1.bytes }, largest: files.lazy.map(\.bytes).max() ?? 0,
        interrupted: false, category: files.first?.category ?? .npm)
    case .restore(let entry):
      return CleanupReviewRequest(
        restoring: true, count: entry.count, bytes: entry.remainingBytes,
        largest: entry.largestBlob, interrupted: !entry.inTrash, category: entry.category)
    }
  }
}

enum ReviewStatus: Equatable {
  case idle, waiting
  case accepted(String)
  case blocked(String)
  case failed(String)
}

/// One explicit user selection. Only the dedicated inventory can create a plan.
/// Neither old scan entries nor model responses are accepted as file operations.
@MainActor
final class NPMCleanup: ObservableObject {
  let journal: DecisionJournal
  @Published private(set) var category: CleanupCategory = .npm
  @Published private(set) var files: [NPMBlob] = []
  @Published private(set) var receipts: [TrashReceipt] = []
  @Published private(set) var working: String?
  @Published private(set) var error: String?
  @Published private(set) var outcome: CleanupOutcome?
  @Published private(set) var allowed = false
  @Published private(set) var canCancel = false
  var busy: Bool { working != nil }

  typealias SendReview = @Sendable (CleanupReviewer, String) async throws -> String
  private struct Approval {
    let id: UUID
    let action: NPMOperation
    let scope: Scope
    let reviewer: CleanupReviewer
  }
  @Published private(set) var reviewStatus: ReviewStatus = .idle
  private var approval: Approval?
  @Published private var yarnAcknowledgement: [NPMBlob]?
  var yarnAcknowledged: Bool { yarnAcknowledgement != nil }

  func acknowledgeYarnRisk(_ files: [NPMBlob], accepted: Bool) {
    guard !busy, category == .yarn, reviewStatus == .idle else { return }
    yarnAcknowledgement = accepted && !files.isEmpty ? files : nil
  }

  private var pendingReview: Task<Void, Never>?
  private var reviewID: UUID?
  private let sendReview: SendReview?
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
    home: URL, trash: NPMTrash?, journal: DecisionJournal? = nil, sendReview: SendReview? = nil,
    measure: @escaping @Sendable () throws -> Sample = { try Sample.measure() }
  ) {
    self.home = home
    self.trash = trash
    self.journal = journal ?? DecisionJournal(directory: nil)
    self.sendReview = sendReview
    self.measure = measure
  }

  static func coversCache(home: String, paths: [String], category: CleanupCategory = .npm) -> Bool {
    let chain = category.root.reduce(into: [home]) { paths, component in
      paths.append((paths.last ?? home) + "/" + component)
    }
    return chain.contains { path in paths.contains(path) || paths.contains(path + "/") }
  }

  private func hasAccess(_ category: CleanupCategory, _ model: Monitor) -> Bool {
    model.access.home == home.path
      && model.access.scope.excluded(home.path + "/" + category.root.joined(separator: "/")) == nil
  }

  private func permitted(_ model: Monitor) -> Bool {
    hasAccess(category, model)
      && Self.coversCache(home: home.path, paths: model.paths, category: category)
  }

  func choose(_ category: CleanupCategory) {
    guard !busy else { return }
    discardReview()
    self.category = category
    files = []
    plan = nil
  }

  func prepare(_ model: Monitor, historyOnly: Bool, category selection: CleanupCategory? = nil) {
    guard !busy else { return }
    choose(selection ?? category)
    let target = category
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
      if !hasAccess(target, model) {
        error = "Do sprawdzenia pip włącz „Pamięć podręczna” w zakładce Dostępy."
      } else {
        error =
          allowed
          ? "Zaczekaj na zakończenie skanu i odśwież listę."
          : "Pamięć \(target.title) jest poza zakresem. W Ustawieniach wybierz katalog domowy lub folder tej pamięci."
      }
    }
    working = listFiles ? "Sprawdzam pliki \(target.title)…" : "Odczytuję historię…"
    canCancel = listFiles
    let worker = Task.detached(priority: .userInitiated) { [home] in
      let history = try trash.history()
      let items = listFiles ? try NPMCache.inventory(home: home, category: target) : []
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

  private func valid(_ action: NPMOperation, _ model: Monitor) -> Bool {
    guard !busy, trash != nil, model.running == nil, model.access.home == home.path else {
      return false
    }
    switch action {
    case .move(let selected):
      return plan == Scope(model) && permitted(model) && !selected.isEmpty
        && (category != .yarn || yarnAcknowledgement == selected)
        && selected.allSatisfy { $0.category == category }
        && Set(selected.map(\.id)).count == selected.count && Set(selected).isSubset(of: Set(files))
    case .restore(let receipt):
      return receipt.canRestore && hasAccess(receipt.category, model) && receipts.contains(receipt)
    }
  }

  func discardReview() {
    yarnAcknowledgement = nil
    if let id = reviewID { try? journal.update(id: id, state: .cancelled) }
    if let approval { try? journal.update(id: approval.id, state: .abandoned) }
    reviewID = nil
    pendingReview?.cancel()
    pendingReview = nil
    approval = nil
    reviewStatus = .idle
  }

  func askForReview(_ action: NPMOperation, model: Monitor) {
    guard reviewStatus == .idle || canRetry else { return }
    let reviewer = model.cleanupReviewer
    guard reviewer != .off, model.cleanupSheet != nil, valid(action, model) else {
      reviewStatus = .blocked("Plan jest nieaktualny. Odśwież listę i ponów wybór.")
      return
    }
    let scope = Scope(model)
    let id = UUID()
    let request = action.request
    do {
      try journal.begin(id: id, reviewer: reviewer, category: request.category, request: request)
    } catch {
      reviewStatus = .failed(Self.reason(error))
      return
    }
    reviewID = id
    reviewStatus = .waiting
    pendingReview = Task { [sendReview] in
      defer {
        if reviewID == id {
          pendingReview = nil
          reviewID = nil
        }
      }
      do {
        try Task.checkCancellation()
        let answer: String
        if let sendReview {
          answer = try await sendReview(reviewer, request.prompt)
        } else {
          guard !model.isPreview, !Monitor.isQA else {
            throw Problem("Ocena niedostępna w podglądzie.")
          }
          switch reviewer {
          case .codex: answer = try await AdvisorClient.codex.ask(request.prompt)
          case .claude: answer = try await ClaudeReviewClient.ask(request.prompt)
          case .off: throw Problem("Wybierz asystenta w Ustawieniach.")
          }
        }
        guard !Task.isCancelled, reviewID == id else { return }
        guard model.cleanupSheet != nil, model.cleanupReviewer == reviewer,
          Scope(model) == scope, valid(action, model)
        else {
          try journal.update(id: id, state: .cancelled)
          reviewStatus = .blocked("Plan zmienił się podczas oceny. Sprawdź go ponownie.")
          return
        }
        switch try request.verdict(from: answer) {
        case .allow(let message):
          try journal.update(id: id, state: .approved)
          approval = Approval(id: id, action: action, scope: scope, reviewer: reviewer)
          reviewStatus = .accepted(message)
        case .block(let message):
          let reason: DecisionBlock
          switch answer {
          case "BLOCK RISK": reason = .risk
          case "BLOCK INVALID": reason = .invalid
          default: reason = .uncertain
          }
          try journal.update(id: id, state: .blocked(reason))
          reviewStatus = .blocked(message)
        }
      } catch {
        guard reviewID == id else { return }
        try? journal.update(id: id, state: .failed)
        reviewStatus = .failed(Self.reason(error))
      }
    }
  }

  private var canRetry: Bool {
    if case .failed = reviewStatus { return true }
    return false
  }

  func move(_ selected: [NPMBlob], model: Monitor) {
    execute(.move(selected), model: model)
  }

  func restore(_ receipt: TrashReceipt, model: Monitor) {
    execute(.restore(receipt), model: model)
  }

  // The checked intent is the only input to the write path. Neither an aggregate match
  // nor a model response can substitute another selection or start an operation.
  private func execute(_ action: NPMOperation, model: Monitor) {
    guard !busy else { return }
    var decisionID: UUID?
    guard let trash, valid(action, model) else {
      discardReview()
      error = "Nie można potwierdzić wyboru. Po zakończeniu skanu odśwież listę i ponów wybór."
      return
    }
    if model.cleanupReviewer != .off {
      guard model.cleanupSheet != nil, let accepted = approval,
        accepted.reviewer == model.cleanupReviewer, accepted.scope == Scope(model),
        accepted.action == action
      else {
        discardReview()
        error = "Potrzebna jest pozytywna ocena tego planu. Sprawdź go ponownie."
        return
      }
      do {
        try journal.update(id: accepted.id, state: .executing)
      } catch {
        discardReview()
        self.error = Self.reason(error)
        return
      }
      decisionID = accepted.id
      approval = nil
    }
    discardReview()
    switch action {
    case .move(let selected):
      perform(trash, restoring: nil, model: model, decisionID: decisionID) {
        try trash.move(selected)
      }
    case .restore(let saved):
      perform(trash, restoring: saved, model: model, decisionID: decisionID) {
        try trash.restore(saved)
      }
    }
  }

  private func perform(
    _ trash: NPMTrash, restoring previous: TrashReceipt?, model: Monitor, decisionID: UUID?,
    action: @escaping @Sendable () throws -> TrashReceipt
  ) {
    let expectedDisk = model.live?.disk
    working = previous == nil ? "Sprawdzam wybór i przenoszę do Kosza…" : "Przywracam pliki…"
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
      let state: DecisionState
      do {
        let result = try await worker.value
        outcome = result
        state =
          result.warning == nil
          ? .completed(bytes: result.bytes, change: result.change) : .uncertain
      } catch {
        self.error = Self.reason(error)
        state = .executionFailed
      }
      if let decisionID {
        do { try journal.update(id: decisionID, state: state) } catch {
          self.error = "Nie zapisano wyniku w dzienniku AI. Sprawdź historię porządków."
        }
      }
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
    discardReview()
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
