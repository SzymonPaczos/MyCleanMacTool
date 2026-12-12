import SwiftUI

private enum ScanPalette {
  static let ink = Color.adaptive(0x1D1E20, 0xF6F6F8)
  static let secondary = Color.adaptive(0x868689, 0xC5C5CE)
  static let muted = Color.adaptive(0x999999, 0xABABB4)
  static let line = Color.adaptive(0xEEEEEE, 0x414148)
  static let hover = Color.adaptive(0xFAFAFC, 0x323236)
  static let track = Color.adaptive(0xEFEFF2, 0x414148)
  static let shades = [0x0A60C8, 0x4A8FE0, 0x8BB8EC, 0xC4DBF6].map { Color($0) }
  static func source(_ index: Int) -> Color { shades[index % shades.count] }
}

extension View {
  fileprivate func scanSurface(radius: CGFloat = 18, subtle: Bool = false) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    return background(Color.panel, in: shape).clipShape(shape)
      .overlay(shape.strokeBorder(ScanPalette.line).allowsHitTesting(false))
      .shadow(color: .black.opacity(subtle ? 0.03 : 0.04), radius: subtle ? 3 : 4, y: 2)
  }
}

struct RecoveryScreen: View {
  @EnvironmentObject private var m: Monitor
  @Binding var page: Page
  @State private var hovering = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let snapshot = m.snapshots.last
    let result = snapshot?.recovery
    VStack(alignment: .leading, spacing: 20) {
      header(result == nil ? nil : snapshot?.sample)
      if let error = m.recoveryError {
        Label(error, systemImage: "info.circle").font(face(13)).foregroundStyle(Color.amber)
      }
      if let result {
        summary(result)
        if result.bytes > 0 {
          VStack(spacing: 0) {
            ForEach(Array(result.groups.enumerated()), id: \.element.id) { index, group in
              if index > 0 { ScanPalette.line.frame(height: 1) }
              RecoverySource(group: group, tint: ScanPalette.source(index))
            }
          }.scanSurface()
        } else {
          empty(
            "Brak pamięci podręcznej i plików kompilacji do przejrzenia.", showLink: false)
        }
      } else {
        empty(
          m.paths.isEmpty
            ? "Wybierz foldery do skanowania."
            : m.running == .watch
              ? "Szukam pamięci podręcznej i plików kompilacji…"
              : "Sprawdź, ile miejsca możesz odzyskać.")
      }
      usageLink
    }.foregroundStyle(ScanPalette.ink)
  }

  private func header(_ sample: Sample?) -> some View {
    HStack(spacing: 16) {
      VStack(alignment: .leading, spacing: 4) {
        Text("Przegląd").font(face(28, .semibold)).tracking(-0.8)
        HStack(spacing: 6) {
          Image(systemName: "sparkle").foregroundStyle(Color.actionTint)
          Text(scanLabel(sample)).foregroundStyle(ScanPalette.secondary)
        }.font(face(13)).frame(minHeight: 18)
      }
      Spacer()
      if m.recoveryScanning {
        ProgressView().controlSize(.small)
        Button("Anuluj") { m.cancelRecovery() }
      } else {
        Button {
          if m.paths.isEmpty { page = .settings } else { m.scanForRecovery() }
        } label: {
          HStack(spacing: 9) {
            Image(systemName: "arrow.clockwise").font(.system(size: 16, weight: .medium))
            Text(m.paths.isEmpty ? "Wybierz foldery" : "Skanuj Maca").font(face(14, .semibold))
              .tracking(-0.1)
          }.padding(.leading, 18).padding(.trailing, 22).frame(height: 42)
            .foregroundStyle(.white)
            .background(hovering ? Color(0x0850A8) : Color(0x0A60C8), in: Capsule())
            .shadow(
              color: Color(0x0A60C8).opacity(hovering ? 0.28 : 0.22), radius: hovering ? 6 : 4, y: 2
            )
        }.buttonStyle(.plain)
          .disabled(m.running == .archive || m.running == .browse)
          .onHover { hovering = $0 }
          .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: hovering)
          .keyboardShortcut("s", modifiers: [.command, .shift])
          .help("Sprawdź, ile miejsca możesz odzyskać w wybranych folderach")
      }
    }
  }

  private func scanLabel(_ sample: Sample?) -> String {
    if m.recoveryScanning { return "Sprawdzam, ile miejsca możesz odzyskać…" }
    if m.running == .archive || m.running == .browse {
      return "Poczekaj na zakończenie bieżącego skanu."
    }
    guard let sample else {
      return m.running == .watch
        ? "Trwa pierwszy skan · tylko podgląd" : "Tylko podgląd · niczego nie usuwamy"
    }
    let time = sample.date.formatted(
      .dateTime.day().month().hour().minute().locale(Locale(identifier: "pl_PL")))
    return "Ostatni skan · " + time
  }

  private func summary(_ result: RecoveryEstimate) -> some View {
    HStack(spacing: 24) {
      VStack(alignment: .leading, spacing: 4) {
        Text(
          m.recoveryScanning || m.recoveryError != nil
            ? "Poprzedni szacunek" : "Potencjalnie do odzyskania"
        ).font(face(13, .medium)).foregroundStyle(
          ScanPalette.secondary)
        Text(bytes(result.bytes)).font(face(48, .semibold)).tracking(-1.6)
          .monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
      }
      Spacer(minLength: 0)
      VStack(alignment: .trailing, spacing: 10) {
        if result.bytes > 0 {
          GeometryReader { geo in
            let usable = max(0, geo.size.width - CGFloat(max(0, result.groups.count - 1)) * 2)
            HStack(spacing: 2) {
              ForEach(Array(result.groups.enumerated()), id: \.element.id) { i, group in
                RoundedRectangle(cornerRadius: 2).fill(ScanPalette.source(i))
                  .frame(width: usable * CGFloat(group.bytes) / CGFloat(result.bytes))
              }
            }.background(ScanPalette.track).clipShape(Capsule())
          }.frame(height: 8).accessibilityHidden(true)
        }
        Text("Szacunek · aplikacja niczego nie usuwa").foregroundStyle(ScanPalette.muted)
        if result.partial || m.paths != [Monitor.home] {
          Button {
            page = m.paths == [Monitor.home] ? .access : .settings
          } label: {
            Label(
              result.partial ? "Wynik częściowy · sprawdź zakres" : "Tylko wybrane foldery",
              systemImage: "hand.raised")
          }.buttonStyle(.plain).foregroundStyle(Color.actionTint)
        }
      }.font(face(12)).frame(width: 340)
    }.padding(.horizontal, 30).padding(.vertical, 26).scanSurface()
      .help(
        "Suma miejsca zajmowanego przez rozpoznane dane. Faktycznie zwolnione miejsce może być mniejsze."
      )
  }

  private func empty(_ message: String, showLink: Bool = true) -> some View {
    VStack(spacing: 12) {
      Text(message).font(face(18, .medium))
      if showLink && m.running != .watch {
        Button("Sprawdź zakres skanu") { page = m.paths == [Monitor.home] ? .access : .settings }
          .buttonStyle(.plain).foregroundStyle(Color.actionTint)
      }
    }.frame(maxWidth: .infinity, minHeight: 140).scanSurface()
  }

  private var usageLink: some View {
    Button {
      page = .usage
    } label: {
      HStack(spacing: 12) {
        Image(systemName: "chart.xyaxis.line").font(.system(size: 18)).foregroundStyle(
          Color.actionTint)
        Text("Szczegóły zajętości i wykres").font(face(14, .medium)).tracking(-0.1)
        Spacer()
        if let sample = m.live {
          Text("Zajęte " + decimal(sample.percent) + "%").font(face(12)).foregroundStyle(
            ScanPalette.secondary)
        }
        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
          .frame(width: 28, height: 28).background(Color.adaptive(0xE8E8E8, 0x414148), in: Circle())
      }.padding(.leading, 24).padding(.trailing, 20).padding(.vertical, 14)
        .contentShape(Rectangle()).scanSurface(radius: 14, subtle: true)
    }.buttonStyle(.plain)
  }
}

private struct RecoverySource: View {
  let group: RecoveryGroup
  let tint: Color
  @State private var expanded = false
  @State private var hovering = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { expanded.toggle() }
      } label: {
        HStack(spacing: 14) {
          Circle().fill(tint).frame(width: 8, height: 8)
          Text(group.title).font(face(15, .medium)).tracking(-0.2)
          Spacer()
          Text(bytes(group.bytes)).font(face(14, .semibold)).monospacedDigit()
          Image(systemName: "chevron.right").frame(width: 20, height: 20)
            .foregroundStyle(expanded ? ScanPalette.ink : ScanPalette.muted)
            .rotationEffect(.degrees(expanded ? 90 : 0))
        }.padding(.horizontal, 24).padding(.vertical, 18)
          .background(hovering ? ScanPalette.hover : Color.panel)
          .contentShape(Rectangle())
      }.buttonStyle(.plain).onHover { hovering = $0 }
        .accessibilityValue(expanded ? "Rozwinięte" : "Zwinięte")
      if expanded {
        VStack(alignment: .leading, spacing: 8) {
          Text(group.detail).foregroundStyle(Color.sub).padding(.vertical, 6)
          ForEach(group.largest) { item in
            HStack(spacing: 12) {
              Text(short(item.path)).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                .help(item.path)
              Spacer()
              Text(bytes(item.bytes)).monospacedDigit()
              Button {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.path)])
              } label: {
                Image(systemName: "folder").frame(width: 20, height: 18)
              }.buttonStyle(.plain).foregroundStyle(Color.actionTint)
                .help("Pokaż w Finderze").accessibilityLabel("Pokaż w Finderze " + item.name)
            }
          }
          if group.count > group.largest.count {
            Text("Największe foldery · pokazano \(group.largest.count) z \(group.count)").small()
          }
        }.font(face(13)).padding(.leading, 46).padding(.trailing, 24).padding(.bottom, 16)
          .frame(maxWidth: .infinity, alignment: .leading).background(ScanPalette.hover)
      }
    }
  }
}
