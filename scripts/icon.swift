import AppKit

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let n = size * scale
    let image = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)!
    NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(n) / 1024, y: CGFloat(n) / 1024)
    let bounds = NSRect(x: 100, y: 100, width: 824, height: 824)
    let path = NSBezierPath(roundedRect: bounds, xRadius: 185, yRadius: 185)
    NSGradient(
      starting: NSColor(srgbRed: 0.19, green: 0.24, blue: 0.31, alpha: 1),
      ending: NSColor(srgbRed: 0.055, green: 0.07, blue: 0.095, alpha: 1))!.draw(
        in: path, angle: -75)
    NSColor.white.withAlphaComponent(0.13).setStroke()
    path.lineWidth = 6
    path.stroke()
    func arc(_ from: CGFloat, _ to: CGFloat, _ color: NSColor) {
      let p = NSBezierPath()
      p.appendArc(
        withCenter: NSPoint(x: 512, y: 512), radius: 270, startAngle: from, endAngle: to,
        clockwise: true)
      color.setStroke()
      p.lineWidth = 86
      p.lineCapStyle = .round
      p.stroke()
    }
    arc(90, -180, NSColor(srgbRed: 0.96, green: 0.77, blue: 0.095, alpha: 1))
    arc(153, 129, NSColor(srgbRed: 0.47, green: 0.77, blue: 0.86, alpha: 1))
    let pulse = NSBezierPath()
    pulse.move(to: NSPoint(x: 365, y: 510))
    for (x, y) in [(443, 510), (495, 630), (548, 400), (592, 510), (667, 510)] {
      pulse.line(to: NSPoint(x: x, y: y))
    }
    pulse.lineWidth = 44
    pulse.lineJoinStyle = .round
    pulse.lineCapStyle = .round
    NSColor.white.setStroke()
    pulse.stroke()
    let suffix = scale == 2 ? "@2x" : ""
    try image.representation(using: .png, properties: [:])!.write(
      to: dir.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
  }
}
