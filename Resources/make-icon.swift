// Draws AppIcon.icns. Run: swift Resources/make-icon.swift Resources/AppIcon.icns
import AppKit

func png(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform()
    t.scale(by: CGFloat(px) / 1024)
    t.concat()

    let body = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSColor(srgbRed: 0.05, green: 0.42, blue: 0.95, alpha: 1).setFill()
    body.fill()

    // Two click ripples centred on the pointer tip.
    let tip = NSPoint(x: 430, y: 610)
    for (r, a) in [(130.0, 0.95), (230.0, 0.45)] {
        let ring = NSBezierPath()
        ring.appendArc(withCenter: tip, radius: r, startAngle: 5, endAngle: 265)
        ring.lineWidth = 44
        ring.lineCapStyle = .round
        NSColor.white.withAlphaComponent(a).setStroke()
        ring.stroke()
    }

    let arrow = NSBezierPath()
    arrow.move(to: tip)
    for (x, y) in [(0, -390), (92, -302), (154, -446), (226, -414), (164, -274), (290, -270)] {
        arrow.line(to: NSPoint(x: tip.x + CGFloat(x), y: tip.y + CGFloat(y)))
    }
    arrow.close()
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 36
    NSColor.white.set()
    arrow.fill()
    arrow.stroke()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let set = FileManager.default.temporaryDirectory.appending(path: "AutoClick-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
    try png(s).write(to: set.appending(path: "icon_\(s)x\(s).png"))
    try png(s * 2).write(to: set.appending(path: "icon_\(s)x\(s)@2x.png"))
}
let p = Process()
p.executableURL = URL(filePath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set.path, "-o", CommandLine.arguments[1]]
try p.run()
p.waitUntilExit()
exit(p.terminationStatus)
