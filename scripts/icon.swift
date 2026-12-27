// Draws the app icon: swift scripts/icon.swift   (writes Resources/icon.icns and site/icon.png)
import AppKit

func draw(_ px: Int) -> Data {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    let t = NSAffineTransform(); t.scale(by: CGFloat(px) / 1024); t.concat()
    func c(_ v: Int, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: CGFloat(v >> 16) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: a) }
    func pill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ f: NSColor) { f.setFill(); NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: h / 2, yRadius: h / 2).fill() }
    NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186).addClip()
    NSGradient(colors: [c(0xe3c897), c(0xf2ecdc)])!.draw(in: NSRect(x: 100, y: 100, width: 824, height: 824), angle: -90)
    // The steps of a cornice, seen from the side, in the blues of the Great Wave.
    for (i, v) in [0x9cc3dd, 0x4f7fae, 0x2c4a7c, 0x1b2748].enumerated() {
        let top = 560 - CGFloat(i) * 118, p = NSBezierPath()
        p.move(to: NSPoint(x: 100, y: top - 60)); p.curve(to: NSPoint(x: 512, y: top), controlPoint1: NSPoint(x: 230, y: top + 70), controlPoint2: NSPoint(x: 380, y: top + 70))
        p.curve(to: NSPoint(x: 924, y: top + 40), controlPoint1: NSPoint(x: 660, y: top - 80), controlPoint2: NSPoint(x: 800, y: top - 60))
        p.line(to: NSPoint(x: 924, y: 100)); p.line(to: NSPoint(x: 100, y: 100)); p.close(); c(v).setFill(); p.fill()
    }
    pill(180, 706, 664, 134, c(0x1b2748, 0.92)); pill(204, 730, 200, 86, c(0xf2ecdc))
    for x in [470, 580, 690] as [CGFloat] { pill(x, 744, 58, 58, c(0x9cc3dd)) }
    NSGraphicsContext.restoreGraphicsState(); return r.representation(using: .png, properties: [:])!
}
let set = FileManager.default.temporaryDirectory.appendingPathComponent("cornice.iconset"); try? FileManager.default.removeItem(at: set); try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] { try! draw(s).write(to: set.appendingPathComponent("icon_\(s)x\(s).png")); try! draw(s * 2).write(to: set.appendingPathComponent("icon_\(s)x\(s)@2x.png")) }
let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil"); p.arguments = ["-c", "icns", set.path, "-o", "Resources/icon.icns"]; try! p.run(); p.waitUntilExit()
try! draw(256).write(to: URL(fileURLWithPath: "site/icon.png"))
