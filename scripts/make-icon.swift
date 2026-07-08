// Renders the PodyMac app icon (1024x1024 PNG) with Core Graphics.
// Usage: swift scripts/make-icon.swift <output.png>
import AppKit

let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = ctx
let cg = ctx.cgContext
let space = CGColorSpaceCreateDeviceRGB()

// Big Sur icon grid: 824x824 squircle centered on a 1024 canvas.
let squircle = CGRect(x: 100, y: 100, width: 824, height: 824)
let path = CGPath(roundedRect: squircle, cornerWidth: 186, cornerHeight: 186, transform: nil)

// Soft drop shadow under the squircle.
cg.saveGState()
cg.setShadow(offset: CGSize(width: 0, height: -12), blur: 34,
             color: NSColor.black.withAlphaComponent(0.30).cgColor)
cg.addPath(path)
cg.setFillColor(NSColor.white.cgColor)
cg.fillPath()
cg.restoreGState()

// Warm coral gradient, matching the app's Theme.accent.
cg.saveGState()
cg.addPath(path)
cg.clip()
let bg = CGGradient(colorsSpace: space, colors: [
    NSColor(calibratedRed: 1.00, green: 0.62, blue: 0.38, alpha: 1).cgColor,
    NSColor(calibratedRed: 1.00, green: 0.42, blue: 0.27, alpha: 1).cgColor,
    NSColor(calibratedRed: 0.86, green: 0.24, blue: 0.16, alpha: 1).cgColor,
] as CFArray, locations: [0.0, 0.55, 1.0])!
cg.drawLinearGradient(bg, start: CGPoint(x: 260, y: 924), end: CGPoint(x: 764, y: 100),
                      options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])

// Gentle highlight in the upper-left for depth.
let highlight = CGGradient(colorsSpace: space, colors: [
    NSColor.white.withAlphaComponent(0.30).cgColor,
    NSColor.white.withAlphaComponent(0.0).cgColor,
] as CFArray, locations: [0.0, 1.0])!
cg.drawRadialGradient(highlight, startCenter: CGPoint(x: 340, y: 800), startRadius: 0,
                      endCenter: CGPoint(x: 340, y: 800), endRadius: 640, options: [])

// White waveform bars (capsules), symmetric around the center.
let relHeights: [CGFloat] = [0.34, 0.58, 0.82, 1.00, 0.82, 0.58, 0.34]
let barWidth: CGFloat = 62
let gap: CGFloat = 34
let maxHeight: CGFloat = 470
let totalWidth = CGFloat(relHeights.count) * barWidth + CGFloat(relHeights.count - 1) * gap
var x = (1024 - totalWidth) / 2
cg.setShadow(offset: CGSize(width: 0, height: -5), blur: 12,
             color: NSColor.black.withAlphaComponent(0.18).cgColor)
cg.setFillColor(NSColor.white.cgColor)
for rel in relHeights {
    let h = maxHeight * rel
    let bar = CGRect(x: x, y: 512 - h / 2, width: barWidth, height: h)
    cg.addPath(CGPath(roundedRect: bar, cornerWidth: barWidth / 2, cornerHeight: barWidth / 2, transform: nil))
    cg.fillPath()
    x += barWidth + gap
}
cg.restoreGState()

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
print("wrote \(output)")
