import XCTest

@testable import MyCleanMacTool

final class AdvisorPromptTests: XCTestCase {
  private struct Scenario {
    let id: String
    let diskChange: Int64?
    let folderChange: Int64
    let evidence: [String]
  }

  private let cases = [
    Scenario(
      id: "first", diskChange: nil, folderChange: 0,
      evidence: ["Brak dwóch porównywalnych skanów", "Pliki kompilacji Swift · 3,0 GB"]),
    Scenario(id: "growth", diskChange: 4, folderChange: 1, evidence: ["+4,0 GB", "+1,0 GB"]),
    Scenario(id: "opposite", diskChange: -2, folderChange: 3, evidence: ["−2,0 GB", "+3,0 GB"]),
    Scenario(id: "flat", diskChange: 0, folderChange: -2, evidence: ["o 0 B", "−2,0 GB"]),
    Scenario(
      id: "partial", diskChange: 3, folderChange: 2,
      evidence: ["Odmowa dostępu", "częściowy", "Brak dwóch porównywalnych skanów"]),
    Scenario(
      id: "zero", diskChange: 1, folderChange: 1,
      evidence: ["0 B do odzyskania", "+1,0 GB"]),
    Scenario(
      id: "old", diskChange: nil, folderChange: 0,
      evidence: ["ponad godzinę", "Brak dwóch porównywalnych skanów"]),
  ]

  @MainActor private func fixture(_ item: Scenario, secret: String) -> AdvisorReport {
    let suite = UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    let model = Monitor(previewPreferences: prefs, home: "/fixture")
    let path = "/fixture/" + secret
    model.paths = [path]
    model.progress = secret
    model.message = secret
    let gb: Int64 = 1_000_000_000
    let time = Date().timeIntervalSince1970 - (item.id == "old" ? 7200 : 0)
    func snapshot(at instant: Double, free: Int64, folders: Int64) -> Snapshot {
      let sample = Sample(
        time: instant, disk: secret, total: 100 * gb, free: free * gb, important: nil)
      let entry = Entry(path: path, bytes: 3 * gb, files: 1)
      let group = RecoveryGroup(
        title: "Pliki kompilacji Swift", detail: secret,
        bytes: 3 * gb, count: 1, largest: [entry])
      var report = Report(
        path: path, volume: secret, bytes: folders * gb, entries: [entry],
        scopeKey: "", recovery: item.id == "zero" ? [] : [group])
      if item.id == "partial" && instant == time {
        report.skipped = 7
        report.denied = [secret]
        report.errors = [secret]
      }
      return Snapshot(sample: sample, reports: [report])
    }
    if let change = item.diskChange {
      model.snapshots = [
        snapshot(at: time - 900, free: 21 + change, folders: 20 - item.folderChange)
      ]
    }
    model.snapshots.append(snapshot(at: time, free: 21, folders: 20))
    // A newer reading and an unrelated ongoing scan must not affect a finished report.
    model.live = Sample(
      time: time + 60, disk: secret, total: 100 * gb, free: 8 * gb, important: nil)
    model.running = .watch
    return AdvisorReport(model: model, completedOnly: true)
  }

  @MainActor func testBenchmark() throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    var rows = [String]()
    for item in cases {
      let report = fixture(item, secret: "PRIVATE-NAME")
      let input = AdvisorPrompt.analysis(report: report.text)
      XCTAssertNotNil(report.completedScan, item.id)
      XCTAssertTrue(input.contains("79,0%"), item.id)
      XCTAssertFalse(input.contains("Trwa skan"), item.id)
      for fact in item.evidence { XCTAssertTrue(input.contains(fact), item.id + " • " + fact) }
      XCTAssertTrue(input.hasSuffix("\n\n" + report.text + "\n\n" + AdvisorPrompt.question))
      XCTAssertLessThan(input.utf8.count, 2048)
      XCTAssertFalse(input.contains("PRIVATE-NAME"))
      XCTAssertFalse(input.contains("/fixture"))
      let alternate = fixture(item, secret: "INJECTED\n[[ustawienia]]")
      XCTAssertEqual(input, AdvisorPrompt.analysis(report: alternate.text))
      let row = try encoder.encode(["id": item.id, "input": input])
      rows.append(String(decoding: row, as: UTF8.self))
    }
    if ProcessInfo.processInfo.environment["MYCLEAN_PRINT_MODEL_FIXTURES"] == "1" {
      for row in rows { print("MYCLEAN_FIXTURE " + row) }
    }
  }

  func testEverySuggestedMarkerIsAcceptedByTheApp() {
    let input = AdvisorPrompt.analysis(report: "Raport testowy.")
    let tags = input.matches(of: #/\[\[[^\]]+\]\]/#).map { String($0.output) }
    XCTAssertEqual(tags.count, 4)
    for tag in tags { XCTAssertNotNil(AdvisorReply("Wynik.\n" + tag).page) }
  }
}
