// Draws Awake's app icon and writes a complete AppIcon.appiconset.
// Usage: swift scripts/make-icon.swift Awake/Assets.xcassets/AppIcon.appiconset
//
// The eye is drawn by hand: Apple's SF Symbols license doesn't allow symbols in app icons.

import AppKit

let outDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "AppIcon.appiconset")
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

/// An almond-shaped eye outline: two curves meeting in points at the left and right corners.
func eyePath(center c: CGPoint, halfWidth w: CGFloat, halfHeight h: CGFloat) -> NSBezierPath {
    let path = NSBezierPath()
    let left = CGPoint(x: c.x - w, y: c.y), right = CGPoint(x: c.x + w, y: c.y)
    // Control points sit above/below the corners so the lids bulge to ±h at the middle.
    let k = h * 4 / 3
    path.move(to: left)
    path.curve(to: right, controlPoint1: CGPoint(x: c.x - w * 0.45, y: c.y + k),
               controlPoint2: CGPoint(x: c.x + w * 0.45, y: c.y + k))
    path.curve(to: left, controlPoint1: CGPoint(x: c.x + w * 0.45, y: c.y - k),
               controlPoint2: CGPoint(x: c.x - w * 0.45, y: c.y - k))
    path.close()
    return path
}

func circle(_ c: CGPoint, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(ovalIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
}

func renderIcon(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: 1024, height: 1024) // draw in 1024-pt space at any pixel size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high

    // macOS icon grid: 824 × 824 rounded square centered on a 1024 canvas, with a soft drop shadow.
    let tile = NSBezierPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGraphicsContext.saveGraphicsState()
    let tileShadow = NSShadow()
    tileShadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    tileShadow.shadowOffset = NSSize(width: 0, height: -10)
    tileShadow.shadowBlurRadius = 24
    tileShadow.set()
    NSColor.black.setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(starting: NSColor(srgbRed: 0.33, green: 0.62, blue: 1.00, alpha: 1),
               ending: NSColor(srgbRed: 0.12, green: 0.30, blue: 0.80, alpha: 1))!
        .draw(in: tile, angle: -90)

    NSGraphicsContext.saveGraphicsState()
    let eyeShadow = NSShadow()
    eyeShadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
    eyeShadow.shadowOffset = NSSize(width: 0, height: -8)
    eyeShadow.shadowBlurRadius = 16
    eyeShadow.set()
    let center = CGPoint(x: 512, y: 512)
    NSColor.white.setFill()
    eyePath(center: center, halfWidth: 320, halfHeight: 200).fill()
    NSGraphicsContext.restoreGraphicsState()

    // Iris, then a highlight so the eye reads as open and alert.
    NSColor(srgbRed: 0.08, green: 0.20, blue: 0.55, alpha: 1).setFill()
    circle(center, 142).fill()
    NSColor.white.setFill()
    circle(CGPoint(x: center.x + 48, y: center.y + 48), 40).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

// (point size, scale) pairs macOS asks for.
let slots: [(Int, Int)] = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]
var images: [[String: String]] = []
for (size, scale) in slots {
    let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
    try renderIcon(pixels: size * scale).write(to: outDir.appendingPathComponent(name))
    images.append(["idiom": "mac", "size": "\(size)x\(size)", "scale": "\(scale)x", "filename": name])
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: outDir.appendingPathComponent("Contents.json"))
print("Wrote \(slots.count) icons to \(outDir.path)")
