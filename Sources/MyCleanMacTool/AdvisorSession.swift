import CryptoKit
import SwiftUI

struct AdvisorReply: Equatable {
  let text: String
  let page: Page?

  // Only an exact final line can create a button. It never triggers navigation.
  init(_ output: String) {
    var lines = output.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n")
    let target: Page? =
      switch lines.last {
      case "[[auto]]": .overview
      case "[[dysk]]": .usage
      case "[[projekty]]": .development
      case "[[monitoring]]": .monitor
      default: nil
      }
    if target != nil { lines.removeLast() }
    text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    page = text.isEmpty ? nil : target
  }
}

struct AdvisorTurn: Identifiable {
  let id = UUID()
  let date = Date()
  let question: String
  let reply: AdvisorReply
}

// Only used for equality on this Mac. Never interpolate this into a message.
struct AdvisorScope: Equatable {
  private let paths: [String]
  private let key: String
  private let disk: String?
  private let historyGeneration: Int
  var digest: String {
    let identity = ["codex-v1", disk ?? "", key] + paths
    return Data(SHA256.hash(data: Data(identity.joined(separator: "\u{0}").utf8)))
      .base64EncodedString()
  }

  @MainActor init(_ model: Monitor) {
    historyGeneration = model.historyGeneration
    paths = model.paths
    key = model.access.scope.key
    disk = model.live?.disk ?? model.snapshots.last?.sample.disk
  }
}

@MainActor final class AdvisorSession: ObservableObject {
  typealias Send = @Sendable (String) async throws -> String
  static let review = AdvisorPrompt.question
  private let send: Send
  private var request: Task<Void, Never>?
  private var db: History?
  private weak var owner: Monitor?
  private var consent: AdvisorScope?
  private var queue: [AdvisorAnalysis] = []
  private var worker: Task<Void, Never>?
  private static let pageSize = 50
  private var loadedLimit = pageSize
  @Published private(set) var watching = false
  @Published private(set) var analyzing = false
  @Published private(set) var analyses: [AdvisorAnalysis] = []
  @Published private(set) var hasMore = false
  @Published private(set) var history: [AdvisorTurn] = []
  @Published private(set) var pending: String?
  @Published private(set) var notice: String?
  @Published var draft = ""
  @Published var unread = false
  var busy: Bool { request != nil }

  init(send: @escaping Send = { try await AdvisorClient.codex.ask($0) }) {
    self.send = send
  }

  func prompt(_ question: String, report: AdvisorReport) -> String {
    var parts = [
      """
      Jesteś asystentem MyCleanMacTool. Odpowiadaj po polsku, zwykłym tekstem, do czterech zdań.
      Wyjaśnij wynik i jego ograniczenia. Nie zgaduj przyczyny. Nie wykonuj działań, nie podawaj komend, linków ani zaleceń usuwania plików.
      Jeśli pomocne, w ostatnim osobnym wierszu dodaj jeden znacznik widoku: [[auto]] dla Auto Care, [[dysk]] dla zmian zajętości, [[projekty]] dla narzędzi programistycznych lub [[monitoring]] dla historii.
      """
    ]
    if let last = history.last {
      parts.append(
        "Poprzednie pytanie\n\(last.question.prefix(400))\nOdpowiedź\n\(last.reply.text.prefix(900))"
      )
    }
    parts.append(report.text)
    parts.append(question)
    return parts.joined(separator: "\n\n")
  }

  func cancelChat() {
    request?.cancel()
    request = nil
    pending = nil
    notice = nil
  }

  func clearChat() {
    cancelChat()
    history = []
    draft = ""
  }

  func ask(_ question: String, report: AdvisorReport) {
    guard !busy, !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
    let input = prompt(question, report: report)
    pending = question
    notice = nil
    request = Task { [weak self, send] in
      do {
        try Task.checkCancellation()
        let reply = AdvisorReply(try await send(input))
        try Task.checkCancellation()
        guard !reply.text.isEmpty else { throw AdvisorClient.Failure.response("Codex") }
        self?.history.append(AdvisorTurn(question: question, reply: reply))
        if let self, self.history.count > 12 { self.history.removeFirst() }
        if self?.draft == question { self?.draft = "" }
      } catch {
        guard !Task.isCancelled else { return }
        self?.notice = error.localizedDescription
      }
      self?.pending = nil
      self?.request = nil
    }
  }
}

extension AdvisorSession {
  // Owned by Monitor, including while the main window is closed.
  func restore(_ model: Monitor, store: History?) {
    owner = model
    db = store
    guard let store else { return }
    do {
      try readPage(before: nil)
      let scope = AdvisorScope(model)
      let saved = try store.analysisConsent()
      let pending = try store.pendingAnalyses()
      if saved == scope.digest && !model.prefs.bool(forKey: Self.revoked) {
        consent = scope
        watching = true
      } else if saved != nil {
        try store.setAnalysisConsent(nil)
        notice = "Zmieniono zakres pomiarów. Włącz analizy ponownie, aby wznowić wysyłanie."
      }
      for record in pending {
        if watching && record.scope == scope.digest {
          queue.append(record)
        } else {
          try save(record.finished(failure: "Przerwano przed zakończeniem analizy."))
        }
      }
      processNext()
    } catch { storageFailure() }
  }

  private func readPage(before: Double?) throws {
    guard let db else { return }
    let records = try db.analyses(before: before, limit: Self.pageSize + 1)
    hasMore = records.count > Self.pageSize
    if before == nil {
      analyses = []
      loadedLimit = Self.pageSize
    } else {
      loadedLimit += Self.pageSize
    }
    analyses.append(contentsOf: records.prefix(Self.pageSize))
  }

  func loadMore() {
    guard hasMore, let end = analyses.last?.time else { return }
    do { try readPage(before: end) } catch { notice = "Nie udało się odczytać starszych analiz." }
  }

  func isCurrent(_ record: AdvisorAnalysis, model: Monitor) -> Bool {
    record.scope == AdvisorScope(model).digest
  }

  // Also record a local veto if SQLite becomes unavailable during revocation.
  private static let revoked = "codexAnalysisRevoked"
  func startWatching(_ model: Monitor) {
    guard !watching else { return }
    guard model.isPreview || db != nil else {
      storageFailure()
      return
    }
    guard model.live != nil || model.snapshots.last != nil else {
      notice = "Brak pomiaru dysku. Odśwież pomiar i spróbuj ponownie."
      return
    }
    owner = model
    let scope = AdvisorScope(model)
    do { try db?.setAnalysisConsent(scope.digest) } catch {
      storageFailure()
      return
    }
    model.prefs.removeObject(forKey: Self.revoked)
    consent = scope
    watching = true
    notice = nil
    enqueueLatest(model)
  }

  func scanned(_ model: Monitor) {
    guard watching else { return }
    guard consent == AdvisorScope(model) else {
      scopeChanged()
      return
    }
    guard model.recoveryError == nil, model.running != .watch else { return }
    enqueueLatest(model)
  }

  private func enqueueLatest(_ model: Monitor) {
    let report = AdvisorReport(model: model, completedOnly: true)
    guard let time = report.completedScan, let consent,
      !analyses.contains(where: { $0.time == time })
    else { return }
    do {
      if hasMore, try db?.hasAnalysis(at: time) == true { return }
    } catch {
      storageFailure()
      return
    }
    let record = AdvisorAnalysis(
      time: time, scope: consent.digest, report: report.text,
      answer: nil, failure: nil)
    enqueue(record)
  }

  func canRetry(_ record: AdvisorAnalysis, model: Monitor) -> Bool {
    record.failure != nil && consent == AdvisorScope(model) && isCurrent(record, model: model)
      && analyses.contains(record)
  }

  func retry(_ record: AdvisorAnalysis, model: Monitor) {
    guard watching && canRetry(record, model: model) else { return }
    enqueue(record.finished())
  }

  private func enqueue(_ record: AdvisorAnalysis) {
    do {
      try save(record)
      queue.append(record)
      processNext()
    } catch { storageFailure() }
  }

  private func save(_ record: AdvisorAnalysis) throws {
    try db?.saveAnalysis(record)
    if let index = analyses.firstIndex(where: { $0.id == record.id }) {
      analyses[index] = record
    } else if analyses.last.map({ $0.time < record.time }) ?? true || !hasMore {
      let position = analyses.firstIndex(where: { $0.time < record.time }) ?? analyses.endIndex
      analyses.insert(record, at: position)
      if db != nil && analyses.count > loadedLimit {
        analyses.removeLast()
        hasMore = true
      }
    }
  }

  private func processNext() {
    guard watching, worker == nil, let record = queue.first else { return }
    guard let owner, consent == AdvisorScope(owner), record.scope == consent?.digest else {
      scopeChanged()
      return
    }
    analyzing = true
    worker = Task { [weak self, send] in
      let result: AdvisorAnalysis
      do {
        try Task.checkCancellation()
        let text = try await send(AdvisorPrompt.analysis(report: record.report))
        guard !AdvisorReply(text).text.isEmpty else {
          throw AdvisorClient.Failure.response("Codex")
        }
        result = record.finished(answer: text)
      } catch {
        let reason =
          (error as? AdvisorClient.Failure)?.errorDescription ?? "Nie udało się ocenić skanu."
        result = record.finished(failure: reason)
      }
      guard !Task.isCancelled, let self else { return }
      guard let model = self.owner, self.consent == AdvisorScope(model) else {
        self.scopeChanged()
        return
      }
      self.worker = nil
      do { try self.save(result) } catch {
        self.storageFailure()
        return
      }
      self.queue.removeFirst()
      self.unread = true
      self.analyzing = !self.queue.isEmpty
      self.processNext()
    }
  }

  private func resetWorker() {
    worker?.cancel()
    worker = nil
    watching = false
    analyzing = false
    consent = nil
    queue = []
  }

  private func storageFailure() {
    owner?.prefs.set(true, forKey: Self.revoked)
    resetWorker()
    notice = "Błąd lokalnej historii analiz. Wysyłanie wstrzymane. Sprawdź wolne miejsce."
    unread = true
  }

  func pauseWatching() {
    guard watching else { return }
    owner?.prefs.set(true, forKey: Self.revoked)
    let interrupted = queue
    resetWorker()
    do {
      try db?.setAnalysisConsent(nil)
      for record in interrupted {
        try save(record.finished(failure: "Analiza zatrzymana."))
      }
    } catch { storageFailure() }
  }

  func stop() {
    cancelChat()
    pauseWatching()
  }

  func scopeChanged() {
    clearChat()
    if watching {
      pauseWatching()
      if notice == nil { notice = "Zmieniono zakres pomiarów. Włącz analizy ponownie." }
      unread = true
    }
  }

  func clearAnalyses() {
    owner?.prefs.set(true, forKey: Self.revoked)
    resetWorker()
    do {
      try db?.clearAnalyses()
      analyses = []
      loadedLimit = Self.pageSize
      unread = false
      hasMore = false
      notice = nil
    } catch { storageFailure() }
  }
}

extension AdvisorAnalysis {
  fileprivate func finished(answer: String? = nil, failure: String? = nil) -> Self {
    Self(time: time, scope: scope, report: report, answer: answer, failure: failure)
  }
}
