// Renders docs/img/og.png, the 1200×630 social preview, from the app icon.
// Usage: swift scripts/render-og.swift
import AppKit

let W: CGFloat = 1200, H: CGFloat = 630
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// Night-sky background with a blue glow top right.
NSColor(red: 0.024, green: 0.039, blue: 0.078, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: W, height: H).fill()
let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                      colors: [NSColor(red: 0.33, green: 0.62, blue: 1.0, alpha: 0.45).cgColor, NSColor.clear.cgColor] as CFArray,
                      locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 940, y: 660), startRadius: 0,
                       endCenter: CGPoint(x: 940, y: 660), endRadius: 720, options: [])

// A few fixed stars.
let stars: [(CGFloat, CGFloat, CGFloat)] = (0..<60).map { i in
    let x = CGFloat((i * 7919) % 1200), y = CGFloat((i * 104729) % 630)
    return (x, y, i % 5 == 0 ? 2.4 : 1.6)
}
for (x, y, r) in stars {
    NSColor.white.withAlphaComponent(0.35).setFill()
    NSBezierPath(ovalIn: NSRect(x: x, y: y, width: r, height: r)).fill()
}

// The app icon, right side, with a soft glow behind it.
let iconPath = "Awake/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png"
if let icon = NSImage(contentsOfFile: iconPath) {
    let halo = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                          colors: [NSColor(red: 0.33, green: 0.62, blue: 1.0, alpha: 0.5).cgColor, NSColor.clear.cgColor] as CFArray,
                          locations: [0, 1])!
    ctx.drawRadialGradient(halo, startCenter: CGPoint(x: 900, y: 315), startRadius: 0,
                           endCenter: CGPoint(x: 900, y: 315), endRadius: 300, options: [])
    icon.draw(in: NSRect(x: 900 - 210, y: 315 - 210, width: 420, height: 420))
}

/// Draws text whose top edge sits at `top` (measured from the bottom, as AppKit does).
func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, _ x: CGFloat, _ top: CGFloat, width: CGFloat = 620) {
    let font = NSFont.systemFont(ofSize: size, weight: weight)
    let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
    let style = NSMutableParagraphStyle(); style.lineHeightMultiple = 0.92
    let string = NSAttributedString(string: s, attributes: [.font: rounded, .foregroundColor: color, .paragraphStyle: style, .kern: -size * 0.02])
    let height = ceil(string.boundingRect(with: NSSize(width: width, height: 1000), options: .usesLineFragmentOrigin).height)
    string.draw(in: NSRect(x: x, y: top - height, width: width, height: height))
}
let ink = NSColor(red: 0.93, green: 0.95, blue: 1.0, alpha: 1)
let blue = NSColor(red: 0.55, green: 0.75, blue: 1.0, alpha: 1)
let muted = NSColor(red: 0.60, green: 0.66, blue: 0.77, alpha: 1)
text("Awake", 34, .semibold, ink, 80, H - 90)
text("One click.", 80, .heavy, ink, 76, H - 170, width: 680)
text("No more dozing.", 80, .heavy, blue, 76, H - 250, width: 680)
text("Keep your Mac and its display awake from the menu bar.", 28, .regular, muted, 80, H - 370, width: 540)
text("Free for macOS · ten1seven.github.io/awake-app", 22, .medium, muted.withAlphaComponent(0.7), 80, 90)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "docs/img/og.png"))
print("Wrote docs/img/og.png")
