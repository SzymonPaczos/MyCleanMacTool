import SwiftUI

struct AutoCareGraphic: View {
  let result: RecoveryEstimate?

  private var ringColors: [Color] {
    [
      CarePalette.glow, Color.adaptive(0xD18B09, 0xEAB308), Color(0xBF7FFF),
      Color(0xEF80BB), Color(0x7B76E2), Color(0xFFAD6C), Color(0xCB67E4), Color(0x799AE8),
    ]
  }

  var body: some View {
    ZStack {
      swirl.mask(
        LinearGradient(
          stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.3)],
          startPoint: .leading, endPoint: .trailing))
      ZStack {
        Circle().stroke(CarePalette.secondary.opacity(0.18), lineWidth: 9)
        if let result {
          segments(result).padding(-5)
          VStack(spacing: 2) {
            let count = result.groups.count
            Text("\(count)").font(face(20, .semibold)).tracking(-0.5)
            Text(count == 1 ? "kategoria" : (2...4).contains(count) ? "kategorie" : "kategorii")
              .font(face(11)).foregroundStyle(CarePalette.secondary)
          }
        } else {
          Image(systemName: "sparkles").font(.system(size: 30)).foregroundStyle(CarePalette.glow)
        }
      }.frame(width: 119, height: 119)
    }
  }

  private func segments(_ result: RecoveryEstimate) -> some View {
    Canvas { context, size in
      guard result.bytes > 0 else { return }
      let colors = ringColors
      let center = CGPoint(x: size.width / 2, y: size.height / 2)
      let radius = size.width / 2 - 5
      var start = -90.0
      for (index, group) in result.groups.enumerated() {
        let arc = 360 * Double(group.bytes) / Double(result.bytes)
        let inset = result.groups.count == 1 ? 0 : min(2, arc / 8)
        var path = Path()
        path.addArc(
          center: center, radius: radius, startAngle: .degrees(start + inset),
          endAngle: .degrees(start + arc - inset), clockwise: false)
        context.stroke(path, with: .color(colors[index % colors.count]), lineWidth: 9)
        start += arc
      }
    }.shadow(color: CarePalette.glow.opacity(0.55), radius: 9)
  }

  // Draw the light ribbons locally so that the scan never depends on a network image.
  private var swirl: some View {
    Canvas { context, size in
      let color = CarePalette.glow
      let center = CGPoint(x: size.width * 0.54, y: size.height / 2)
      context.fill(
        Path(CGRect(origin: .zero, size: size)),
        with: .radialGradient(
          Gradient(colors: [color.opacity(0.1), color.opacity(0.26), .clear]),
          center: center, startRadius: 40, endRadius: size.width * 0.7))
      context.translateBy(x: size.width / 2, y: size.height / 2)
      context.rotate(by: .degrees(-28))
      for side in [1.0, -1.0] {
        for step in 0..<42 {
          let t = Double(step) / 41
          var path = Path()
          path.move(to: CGPoint(x: side * -360, y: side * (40 - 160 * t)))
          path.addCurve(
            to: CGPoint(x: side * 115, y: side * (26 - 30 * t)),
            control1: CGPoint(x: -105 * side, y: side * (268 - 52 * t)),
            control2: CGPoint(x: side * (112 + 80 * t), y: side * (63 + 95 * t)))
          let hue = side > 0 ? Color(0xB745D4) : Color(0x9256FF)
          if step == 20 {
            context.drawLayer { layer in
              layer.addFilter(.blur(radius: 16))
              layer.stroke(path, with: .color(hue.opacity(0.45)), lineWidth: 24)
            }
          }
          context.stroke(path, with: .color(hue.opacity(0.08 + 0.16 * sin(.pi * t))), lineWidth: 1)
        }
      }
    }.drawingGroup()
  }
}
