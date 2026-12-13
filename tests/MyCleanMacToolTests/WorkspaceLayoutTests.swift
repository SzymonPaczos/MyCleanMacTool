import CoreText
import SwiftUI
import XCTest

@testable import MyCleanMacTool

/// Isolated sample data for layout tests. Never read a real project, archive or launchd entry.
@MainActor
struct WorkspaceFixture {
  let prefs: UserDefaults
  let model: Monitor
  let catalog: StartupCatalog

  init(_ prefs: UserDefaults, populated: Bool) {
    self.prefs = prefs
    let model = Monitor(previewPreferences: prefs, home: "/fixture")
    self.model = model
    model.access.photos = .notDetermined
    model.paths = ["/fixture/Projekty"]
    guard populated else {
      catalog = StartupCatalog(items: [], skipped: 0)
      return
    }
    let names = ["nightly-e2e", "sync", "export"]
    let labels = ["Testy całego procesu (E2E)", "Synchronizacja dokumentów", "Eksport raportów"]
    catalog = StartupCatalog(
      items: names.enumerated().map { index, name in
        StartupItem(
          id: "/fixture/\(name).plist", label: "org.example." + name,
          scope: "Agent użytkownika", executable: "runner", trigger: "Codziennie 01:30",
          suggestedName: labels[index])
      }, skipped: 1)
    model.access.set(.denied, for: .desktop)
    model.access.set(.enabled, for: .documents)
    model.access.set(.skipped, for: .music)
    model.access.diskOK = true
    model.recording = true
    let now = Date().timeIntervalSince1970
    let gb: Int64 = 1_000_000_000
    let usage: [Int64] = [383, 384, 385, 385, 391, 396, 395, 395, 391, 391, 394, 395]
    model.history = usage.enumerated().map { index, used in
      let minutes = 11 - index + (index < 3 ? 5 : 0)
      return Sample(
        time: now - Double(minutes * 60), disk: "example",
        total: 500 * gb, free: (500 - used) * gb, important: 115 * gb, swap: 2 * gb)
    }
    model.live = model.history.last
    model.snapshots = [3, 11].map { i in
      let files: [Entry] = [
        Entry(path: "/fixture/Projekty/Sklep/node_modules", bytes: Int64(i + 2) * gb, files: 3600),
        Entry(path: "/fixture/Projekty/Docker.raw", bytes: 8 * gb, files: 1),
        Entry(
          path: "/fixture/Projekty/Aplikacja/Podgląd wydania ze szczególnie długą nazwą katalogu",
          bytes: 3 * gb, files: 1200),
      ]
      let groups = zip(["Node • node_modules", DevIndex.docker, DevIndex.trees], files).map {
        DevGroup(name: $0.0, bytes: $0.1.bytes, count: 1, largest: [$0.1])
      }
      let report = Report(
        path: "/fixture/Projekty", volume: "example", bytes: files.reduce(0) { $0 + $1.bytes },
        files: 4801, entries: files, development: groups, scopeKey: "same")
      return Snapshot(sample: model.history[i], reports: [report])
    }
    model.explorer = model.snapshots.last?.reports.first
    model.explorer?.skipped = 1
    model.archive = ArchiveSelection(
      plan: Archive(
        root: "/fixture/Archiwum", volume: "external",
        rows: [
          Proposal(
            source: "Aparat/Wakacje.jpg", target: "Zdjęcia/Wakacje.jpg", reason: "Zdjęcie",
            allocated: 8_000_000),
          Proposal(
            source: "Aparat/Wakacje.xmp", target: "Zdjęcia/Wakacje.xmp", reason: "Metadane",
            allocated: 4000),
          Proposal(
            source: "Kopie/Poprzednie wydania/Album/Załącznik z bardzo długą nazwą dokumentu.pdf",
            target: "Dokumenty/Załącznik z bardzo długą nazwą dokumentu.pdf", reason: "PDF",
            allocated: 5_000_000),
          Proposal(
            source: "Kopie/Archiwum.zip", target: nil, reason: "Konflikt nazw", allocated: 42_000),
        ], skipped: 1, errors: [], totalBytes: 1000 * gb, freeBytes: 200 * gb,
        volumeName: "Archiwum"))
  }

  func shell(_ page: Page, scheme: ColorScheme, setup: Bool = false) -> some View {
    Shell(page: page, setup: setup, startupFixture: catalog)
      .environmentObject(model).defaultAppStorage(prefs)
      .environment(\.locale, Locale(identifier: "pl_PL")).environment(\.colorScheme, scheme)
  }
}

final class WorkspaceLayoutTests: XCTestCase {
  @MainActor
  func testEveryTabFitsTheMinimumWindowWithAndWithoutData() throws {
    let suite = UUID().uuidString
    let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { prefs.removePersistentDomain(forName: suite) }
    let font = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(
        "Resources/Inter.ttf")
    CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
    for populated in [false, true] {
      let fixture = WorkspaceFixture(prefs, populated: populated)
      for scheme in [ColorScheme.light, .dark] {
        for destination in Page.allCases {
          autoreleasepool {
            let view = NSHostingController(rootView: fixture.shell(destination, scheme: scheme))
            let size = view.sizeThatFits(in: CGSize(width: 1050, height: 660))
            let label = "\(destination) / \(scheme) / populated=\(populated)"
            XCTAssertLessThanOrEqual(size.width, 1051, label)
            XCTAssertLessThanOrEqual(size.height, 661, label)
            XCTAssertGreaterThan(size.height, 600, label)
            XCTAssertNil(view.view.window)
          }
        }
      }
      XCTAssertNil(fixture.model.running)
      XCTAssertEqual(fixture.model.history.count, populated ? 12 : 0)
    }
  }
}
