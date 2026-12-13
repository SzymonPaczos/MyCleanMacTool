import SwiftUI

struct AutoCareDetails {
  struct Row: Identifiable {
    let entry: Entry
    let category: String
    let detail: String
    var id: String { entry.path }
  }
  let rows: [Row]
  let totalBytes: Int64
  let count: Int

  init(groups: [RecoveryGroup]) {
    totalBytes = groups.reduce(0) { $0 + $1.bytes }
    count = groups.reduce(0) { $0 + $1.count }
    // A snapshot stores only the largest entries per category, even if the total covers more.
    let entries: [Row] = groups.flatMap { group in
      group.largest.map { Row(entry: $0, category: group.title, detail: group.detail) }
    }
    rows = entries.sorted { a, b in
      if a.entry.bytes == b.entry.bytes { return a.entry.path < b.entry.path }
      return a.entry.bytes > b.entry.bytes
    }
  }
}

struct AutoCareInspector: View {
  @EnvironmentObject private var model: Monitor
  @State private var review: AutoCareDetails.Row?
  let groups: [RecoveryGroup]
  let category: String?
  let partial: Bool
  let previous: Bool
  let close: () -> Void
  @FocusState private var closeFocused: Bool
  @AccessibilityFocusState private var closeSpoken: Bool

  var body: some View {
    let details = AutoCareDetails(groups: groups)
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text(category ?? "Wszystkie foldery").font(face(16, .semibold))
        Spacer()
        Button(action: close) {
          Image(systemName: "xmark").font(.system(size: 13)).frame(width: 28, height: 28)
            .box(CarePalette.pill, radius: 7)
        }.buttonStyle(.plain).keyboardShortcut(.cancelAction)
          .help("Zamknij podgląd").accessibilityLabel("Zamknij podgląd")
          .focused($closeFocused).accessibilityFocused($closeSpoken)
      }
      Divider()
      HStack(alignment: .firstTextBaseline) {
        Text(bytes(details.totalBytes)).font(face(32, .light)).tracking(-1.2)
          .lineLimit(1).minimumScaleFactor(0.65)
        Spacer()
        Text("Tylko podgląd").font(face(12, .medium)).foregroundStyle(Color.good)
      }
      if previous || partial {
        Text(
          [previous ? "Poprzedni szacunek" : nil, partial ? "Wynik częściowy" : nil]
            .compactMap { $0 }.joined(separator: " · ")
        ).font(face(12)).foregroundStyle(Color.amber)
      }
      if category != nil, let detail = groups.first?.detail {
        Text(detail).font(face(13)).foregroundStyle(CarePalette.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if details.rows.count < details.count {
        Text(
          "Pokazano \(details.rows.count) z \(details.count) folderów. Skan zapisuje największe w każdej kategorii."
        )
        .font(face(12)).foregroundStyle(CarePalette.secondary)
      }
      ScrollView {
        LazyVStack(spacing: 0) {
          Divider()
          ForEach(details.rows) { row in
            HStack(spacing: 10) {
              VStack(alignment: .leading, spacing: 4) {
                if category == nil {
                  DisclosureGroup {
                    Text(row.detail).font(face(12)).foregroundStyle(CarePalette.secondary)
                      .fixedSize(horizontal: false, vertical: true).padding(.vertical, 4)
                  } label: {
                    Text(row.category).font(face(12, .medium))
                  }
                  .help("Co trzeba będzie odtworzyć?")
                  .accessibilityHint("Co trzeba będzie odtworzyć?")
                }
                Text(short(row.entry.path)).font(face(13))
                  .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                  .help(row.entry.path)
                if let cache = CleanupCategory.matching(row.category),
                  cache.includesScanFolder(row.entry.path, home: model.access.home)
                {
                  Button("Posprzątaj \(cache.title)…") {
                    close()
                    model.openCleanup(cache)
                  }.buttonStyle(.link).font(face(12)).padding(.top, 3)
                    .disabled(model.running != nil)
                }
                if row.category == RecoveryIndex.swiftTitle,
                  SwiftProductReview.canInspect(row.entry.path, scope: model.access.scope)
                {
                  Button("Sprawdź przed porządkami") { review = row }
                    .buttonStyle(.link).font(face(12)).padding(.top, 3)
                }
              }
              Spacer(minLength: 0)
              Text(bytes(row.entry.bytes)).font(face(13, .medium)).monospacedDigit().fixedSize()
              Button {
                NSWorkspace.shared.activateFileViewerSelecting([
                  URL(fileURLWithPath: row.entry.path)
                ])
              } label: {
                Image(systemName: "folder").frame(width: 30, height: 30)
                  .box(CarePalette.pill, radius: 8)
              }
              .buttonStyle(.plain).help("Pokaż w Finderze")
              .accessibilityLabel("Pokaż w Finderze " + short(row.entry.path))
            }.padding(.vertical, 13)
            Divider()
          }
        }
      }
    }
    .foregroundStyle(CarePalette.ink).padding(.horizontal, 24).padding(.vertical, 22)
    .background(Color.adaptive(0xFFFFFF, 0x080508))
    .sheet(item: $review) { row in
      SwiftReviewPanel(path: row.entry.path, scope: model.access.scope)
    }
    .onAppear {
      closeFocused = true
      closeSpoken = true
    }
  }
}

private struct SwiftReviewPanel: View {
  let path: String
  let scope: AccessScope
  @Environment(\.dismiss) private var dismiss
  @State private var review: SwiftProductReview?
  @State private var problem: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Pliki kompilacji Swift").font(face(19, .semibold))
      Text(verbatim: short(path)).font(face(13)).foregroundStyle(Color.sub)
        .lineLimit(3).truncationMode(.middle).textSelection(.enabled)
      Divider()
      if let review {
        Label(review.summary, systemImage: "lock").font(face(15, .semibold))
        ForEach(review.details, id: \.self) {
          Text($0).fixedSize(horizontal: false, vertical: true)
        }
      } else if let problem {
        Text(problem)
      } else {
        HStack {
          ProgressView().controlSize(.small)
          Text("Sprawdzam zawartość folderu…")
        }
      }
      HStack {
        Text("Tylko odczyt").foregroundStyle(Color.good).font(face(12))
        Spacer()
        Button(problem == nil && review == nil ? "Anuluj" : "Zamknij") { dismiss() }
          .keyboardShortcut(.cancelAction)
      }
    }.padding(24).frame(width: 455).background(Color.canvas)
      .task(id: scope.key) {
        review = nil
        problem = nil
        let worker = Task.detached(priority: .userInitiated) { [path, scope] in
          try SwiftProductReview.inspect(path, scope: scope)
        }
        do {
          let result = try await withTaskCancellationHandler {
            try await worker.value
          } onCancel: {
            worker.cancel()
          }
          if !Task.isCancelled { review = result }
        } catch {
          if !Task.isCancelled { problem = error.localizedDescription }
        }
      }
  }
}
