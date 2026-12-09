import AppKit
import CoreGraphics

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("Usage: swift generate-icon.swift <source_image> <output_iconset_dir> [preview_png_path]\n", stderr)
    exit(1)
}

let sourcePath = args[1]
let iconsetDir = args[2]
let previewPath = args.count >= 4 ? args[3] : nil

guard let sourceImage = NSImage(contentsOfFile: sourcePath),
      let sourceCG = sourceImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Error: Could not load source icon image at \(sourcePath)\n", stderr)
    exit(1)
}

try? FileManager.default.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

func renderMacOSSquircleIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    cg.setAllowsAntialiasing(true)
    cg.setShouldAntialias(true)
    cg.interpolationQuality = .high

    // Standard macOS Big Sur / Sequoia icon grid (8.5% outer margin, 22.5% continuous corner radius)
    let inset = s * 0.085
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Soft macOS Dock ambient drop shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -s * 0.018),
        blur: s * 0.042,
        color: NSColor.black.withAlphaComponent(0.34).cgColor
    )
    cg.addPath(squircle)
    cg.setFillColor(NSColor(calibratedRed: 0.06, green: 0.08, blue: 0.24, alpha: 1).cgColor)
    cg.fillPath()
    cg.restoreGState()

    // Clip to squircle and draw the 3D artwork slightly zoomed (3%) for rich full-bleed framing
    cg.saveGState()
    cg.addPath(squircle)
    cg.clip()

    let bleed = rect.width * 0.03
    let drawRect = rect.insetBy(dx: -bleed, dy: -bleed)
    cg.draw(sourceCG, in: drawRect)

    // Subtle top specular glass sheen
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let sheenColors = [
        NSColor.white.withAlphaComponent(0.18).cgColor,
        NSColor.white.withAlphaComponent(0.0).cgColor
    ] as CFArray
    if let sheen = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            sheen,
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.08),
            options: []
        )
    }

    // Crisp 3D glass rim border
    cg.addPath(squircle)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.26).cgColor)
    cg.setLineWidth(max(1.0, s * 0.009))
    cg.strokePath()

    cg.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in specs {
    if let data = renderMacOSSquircleIcon(size: px) {
        let url = URL(fileURLWithPath: iconsetDir).appendingPathComponent(filename)
        try? data.write(to: url)
    }
}

if let previewPath, let previewData = renderMacOSSquircleIcon(size: 512) {
    try? previewData.write(to: URL(fileURLWithPath: previewPath))
}
