import SwiftUI

enum CareStage: Equatable {
  case start, scanning, result

  init(watching: Bool, requested: Bool, hasResult: Bool) {
    // Background refreshes must not interrupt someone reading an existing estimate.
    if watching && (requested || !hasResult) {
      self = .scanning
    } else {
      self = hasResult ? .result : .start
    }
  }
}

extension Monitor {
  var careStage: CareStage {
    CareStage(
      watching: running == .watch, requested: recoveryScanning,
      hasResult: snapshots.last?.recovery != nil)
  }
}

struct CareScanView: View {
  let folder: String?
  let background: Bool
  let previous: RecoveryEstimate?
  let stopping: Bool
  let cancel: () -> Void
  let reduceMotion: Bool

  private var heading: String {
    if stopping { return "Zatrzymuję skan…" }
    return background ? "Skanuję w tle…" : "Skanuję Twojego Maca…"
  }

  var body: some View {
    VStack(spacing: 0) {
      Spacer(minLength: 0)
      let moving = !reduceMotion && !stopping
      ScanEmblem(moving: moving)
        .frame(width: 112, height: 112).padding(.bottom, 24)
      Text(heading).font(face(24, .bold)).tracking(-0.6)
        .accessibilityAddTraits(.isHeader)
      Text("Sprawdzam, ile miejsca możesz odzyskać w pamięci podręcznej i plikach kompilacji.")
        .font(face(14)).lineSpacing(4).foregroundStyle(CarePalette.secondary)
        .multilineTextAlignment(.center).frame(maxWidth: 400).fixedSize(
          horizontal: false, vertical: true
        )
        .padding(.top, 8).padding(.bottom, 28)
      ScanSweep(moving: moving).frame(width: 380, height: 6).padding(.bottom, 18)
      directory
      Group {
        if let previous {
          Text(
            "Poprzedni szacunek · " + bytes(previous.bytes)
              + (previous.partial ? " · Wynik częściowy" : "")
          )
          .font(face(13, .medium)).monospacedDigit()
        }
      }.foregroundStyle(CarePalette.secondary).padding(.top, 20)
      Spacer(minLength: 12)
      Divider()
      HStack {
        Text("Możesz przejść do innej zakładki.").font(face(12))
          .foregroundStyle(CarePalette.secondary)
        Spacer()
        Button("Anuluj", action: cancel)
          .buttonStyle(CancelScanStyle()).keyboardShortcut(.cancelAction)
          .accessibilityLabel("Anuluj skan").help("Anuluj skan (Esc)").disabled(stopping)
      }.padding(.top, 18)
    }
    .foregroundStyle(CarePalette.ink)
    .padding(.horizontal, 44).padding(.top, 32).padding(.bottom, 28)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var directory: some View {
    let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
    return HStack(spacing: 10) {
      Image(systemName: "folder").font(.system(size: 16)).foregroundStyle(CarePalette.blue)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text("Przeglądany katalog").textCase(.uppercase).tracking(0.4)
          .font(face(10, .semibold)).foregroundStyle(CarePalette.secondary)
        Text(verbatim: stopping ? "Zatrzymywanie…" : folder ?? "Rozpoczynam odczyt…")
          .font(face(13, .medium)).lineLimit(1).truncationMode(.middle)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }.padding(.horizontal, 14).frame(width: 420, height: 54)
      .background(CarePalette.sidebar, in: shape)
      .overlay(shape.strokeBorder(CarePalette.line))
      .accessibilityElement(children: .combine)
  }
}

private struct CancelScanStyle: ButtonStyle {
  @State private var hovered = false
  @Environment(\.isEnabled) private var enabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(face(14, .medium)).padding(.horizontal, 22).frame(height: 38)
      .foregroundStyle(hovered ? Color.adaptive(0xB42222, 0xFF928D) : CarePalette.secondary)
      .background(hovered ? Color.red.opacity(0.05) : Color.clear, in: Capsule())
      .overlay(
        Capsule(style: .circular).strokeBorder(hovered ? Color.red.opacity(0.4) : CarePalette.line)
      )
      .opacity(!enabled || configuration.isPressed ? 0.6 : 1)
      .contentShape(Capsule()).onHover { hovered = $0 }
  }
}

// Only the two decorative layers tick. Filesystem activity and folder labels
// are driven by the scanner, independent of the animation clock.
private struct ScanEmblem: View {
  let moving: Bool
  var body: some View {
    ZStack {
      TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moving)) { context in
        let t = moving ? context.date.timeIntervalSinceReferenceDate : 0
        ZStack {
          ForEach(0..<2, id: \.self) { i in
            let phase = (t / 2.4 + Double(i) / 2).truncatingRemainder(dividingBy: 1)
            let remaining = pow(1 - phase, 3)
            Circle().strokeBorder(CarePalette.blue.opacity(0.22), lineWidth: 1.5)
              .scaleEffect(moving ? 1.24 - 0.48 * remaining : 1)
              .opacity(moving ? 0.75 * remaining : 0)
          }
          Circle().strokeBorder(CarePalette.tile, lineWidth: 2)
            .overlay {
              Circle().trim(from: 0, to: 0.5)
                .stroke(
                  AngularGradient(
                    colors: [CarePalette.blue, CarePalette.blue.opacity(0.35), .clear],
                    center: .center, startAngle: .zero, endAngle: .degrees(180)), lineWidth: 2
                )
                .padding(1).rotationEffect(
                  .degrees(360 * (t / 1.35).truncatingRemainder(dividingBy: 1) - 135))
            }.padding(10)
        }
      }
      Image(systemName: "magnifyingglass").font(.system(size: 28, weight: .medium))
        .foregroundStyle(CarePalette.blue).frame(width: 64, height: 64)
        .background(CarePalette.tile, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: CarePalette.blue.opacity(0.08), radius: 10, y: 6)
    }.accessibilityHidden(true)
  }
}

private struct ScanSweep: View {
  let moving: Bool
  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moving)) { context in
      let phase = (context.date.timeIntervalSinceReferenceDate / 1.5).truncatingRemainder(
        dividingBy: 1)
      let position = (1 - cos(.pi * phase)) / 2
      GeometryReader { geo in
        if moving {
          let width = geo.size.width * (0.34 + 0.10 * sin(.pi * position))
          Capsule().fill(CarePalette.blue).frame(width: width)
            .offset(x: (geo.size.width + width) * position - width)
        } else {
          // A static, centred accent avoids implying a completed fraction.
          Capsule().fill(CarePalette.blue.opacity(0.65)).padding(.horizontal, geo.size.width * 0.25)
        }
      }.background(CarePalette.line).clipShape(Capsule())
    }.accessibilityHidden(true)
  }
}
