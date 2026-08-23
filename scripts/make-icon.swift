#!/usr/bin/env swift
import AppKit

// Draws the app icon and writes every size the asset catalog wants.
// Run with: swift scripts/make-icon.swift

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let iconSet = root.appendingPathComponent("App/Assets.xcassets/AppIcon.appiconset")

/// A path separator, doubled: the slash says "path", the ghost behind it says
/// "copy". Nothing else survives being 16 points wide.
func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size),
        pixelsHigh: Int(size),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // Apple's icon grid: the art sits inside the canvas with room for its shadow.
    let inset = size * 0.086
    let plate = NSRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let corner = plate.width * 0.2237

    let background = NSBezierPath(roundedRect: plate, xRadius: corner, yRadius: corner)
    background.addClip()
    NSGradient(
        colors: [
            NSColor(srgbRed: 0.36, green: 0.55, blue: 1.00, alpha: 1),
            NSColor(srgbRed: 0.15, green: 0.26, blue: 0.80, alpha: 1),
        ]
    )!.draw(in: plate, angle: -90)

    func slash(offsetX: CGFloat, alpha: CGFloat) {
        let width = plate.width * 0.145
        let path = NSBezierPath()
        path.lineWidth = width
        path.lineCapStyle = .round
        let dx = plate.width * 0.16
        let centerX = plate.midX + offsetX
        path.move(to: NSPoint(x: centerX - dx, y: plate.midY - plate.height * 0.235))
        path.line(to: NSPoint(x: centerX + dx, y: plate.midY + plate.height * 0.235))
        NSColor.white.withAlphaComponent(alpha).setStroke()
        path.stroke()
    }

    slash(offsetX: -plate.width * 0.185, alpha: 0.38)
    slash(offsetX: plate.width * 0.075, alpha: 1.0)

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let sizes: [(name: String, pixels: CGFloat)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]

try? FileManager.default.createDirectory(at: iconSet, withIntermediateDirectories: true)

for (name, pixels) in sizes {
    guard let data = drawIcon(size: pixels).representation(using: .png, properties: [:]) else { continue }
    try data.write(to: iconSet.appendingPathComponent("\(name).png"))
}

let images = sizes.map { name, pixels -> String in
    let scale = name.hasSuffix("@2x") ? 2 : 1
    let points = Int(pixels) / scale
    return """
        {
          "filename" : "\(name).png",
          "idiom" : "mac",
          "scale" : "\(scale)x",
          "size" : "\(points)x\(points)"
        }
    """
}

let contents = """
{
  "images" : [
\(images.joined(separator: ",\n"))
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
"""
try contents.write(to: iconSet.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("Wrote \(sizes.count) icon sizes to \(iconSet.path)")
