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
  let automatic: Bool
}

// Only used for equality on this Mac. Never interpolate this into a message.
struct AdvisorScope: Equatable {
  private let paths: [String]
  private let key: String
  private let disk: String?
  private let historyGeneration: Int
  @MainActor init(_ model: Monitor) {
    historyGeneration = model.historyGeneration
    paths = model.paths
    key = model.access.scope.key
    disk = model.live?.disk ?? model.snapshots.last?.sample.disk
  }
}

@MainActor final class AdvisorSession: ObservableObject {
  typealias Send = @Sendable (String) async throws -> String
  static let review = "Co się zmieniło i co warto teraz sprawdzić?"
  private let send: Send
  private var request: Task<Void, Never>?
  private var expiry: Task<Void, Never>?
  private var lastScan: Double?
  private var consent: AdvisorScope?
  private var pendingAutomatic = false
  private var deadline: ContinuousClock.Instant?
  @Published private(set) var remaining = 0
  @Published private(set) var history: [AdvisorTurn] = []
  @Published private(set) var pending: String?
  @Published private(set) var notice: String?
  @Published var draft = ""
  @Published var unread = false
  var watching: Bool { remaining > 0 }
  var busy: Bool { request != nil }

  init(send: @escaping Send = { try await AdvisorClient.codex.ask($0) }) {
    self.send = send
  }

  func prompt(_ question: String, report: AdvisorReport, automatic: Bool = false) -> String {
    var parts = [
      """
      Jesteś asystentem MyCleanMacTool. Odpowiadaj po polsku, zwykłym tekstem, do czterech zdań.
      Wyjaśnij wynik i jego ograniczenia. Nie zgaduj przyczyny. Nie wykonuj działań, nie podawaj komend, linków ani zaleceń usuwania plików.
      Jeśli pomocne, w ostatnim osobnym wierszu dodaj jeden znacznik widoku: [[auto]] dla Auto Care, [[dysk]] dla zmian zajętości, [[projekty]] dla narzędzi programistycznych lub [[monitoring]] dla historii.
      """
    ]
    if !automatic, let last = history.last {
      parts.append(
        "Poprzednie pytanie\n\(last.question.prefix(400))\nOdpowiedź\n\(last.reply.text.prefix(900))"
      )
    }
    parts.append(report.text)
    parts.append(question)
    return parts.joined(separator: "\n\n")
  }

  func startWatching(_ model: Monitor, now: ContinuousClock.Instant = .now) {
    guard !busy, !watching else { return }
    lastScan = model.snapshots.last?.sample.time
    consent = AdvisorScope(model)
    notice = nil
    remaining = 3
    deadline = now.advanced(by: .seconds(1800))
    expiry = Task { [weak self] in
      do { try await Task.sleep(for: .seconds(1800)) } catch { return }
      self?.endWatch()
    }
  }

  func pauseWatching() {
    if pendingAutomatic { stop() } else { endWatch() }
  }

  func scanned(_ model: Monitor, now: ContinuousClock.Instant = .now) {
    guard watching, let deadline else { return }
    guard now < deadline else {
      endWatch()
      return
    }
    guard consent == AdvisorScope(model) else {
      pauseWatching()
      return
    }
    guard model.recoveryError == nil, model.running != .watch else { return }
    let report = AdvisorReport(model: model)
    guard let scan = report.completedScan, scan > (lastScan ?? -.infinity) else { return }
    lastScan = scan
    guard !busy else { return }
    remaining -= 1
    if remaining == 0 { endWatch() }
    ask(Self.review, report: report, automatic: true)
  }

  private func endWatch() {
    expiry?.cancel()
    expiry = nil
    remaining = 0
    consent = nil
    deadline = nil
  }

  func stop() {
    endWatch()
    request?.cancel()
    request = nil
    pendingAutomatic = false
    pending = nil
    notice = nil
  }

  func clear() {
    stop()
    history = []
    draft = ""
    unread = false
  }

  func ask(_ question: String, report: AdvisorReport, automatic: Bool = false) {
    guard !busy, !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
    let input = prompt(question, report: report, automatic: automatic)
    pendingAutomatic = automatic
    pending = question
    notice = nil
    request = Task { [weak self, send] in
      do {
        try Task.checkCancellation()
        let reply = AdvisorReply(try await send(input))
        try Task.checkCancellation()
        guard !reply.text.isEmpty else { throw AdvisorClient.Failure.response("Codex") }
        self?.history.append(AdvisorTurn(question: question, reply: reply, automatic: automatic))
        if let self, self.history.count > 12 { self.history.removeFirst() }
        if !automatic, self?.draft == question { self?.draft = "" }
      } catch {
        guard !Task.isCancelled else { return }
        self?.notice = error.localizedDescription
        self?.endWatch()
      }
      self?.pendingAutomatic = false
      self?.pending = nil
      self?.request = nil
      self?.unread = true
    }
  }
}
