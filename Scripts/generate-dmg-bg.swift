#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

/// Generates a crisp 1x (660x420) + 2x Retina (1320x840) macOS DMG installer
/// background image matching Moler's dark obsidian-and-mint design language.
///
/// Usage: swift Scripts/generate-dmg-bg.swift <output-dir> [version]

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: swift generate-dmg-bg.swift <output-dir> [version]\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: args[1], isDirectory: true)
let version = args.count >= 3 ? args[2] : "v1.0.10"
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let widthPt: CGFloat = 660
let heightPt: CGFloat = 440

func renderDMGBackground(scale: CGFloat) -> NSImage {
    let pixelW = Int(widthPt * scale)
    let pixelH = Int(heightPt * scale)

    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelW,
        pixelsHigh: pixelH,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        fatalError("Failed to create bitmap representation")
    }

    rep.size = NSSize(width: widthPt, height: heightPt)

    NSGraphicsContext.saveGraphicsState()
    guard let baseCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        fatalError("Failed to create NSGraphicsContext")
    }
    let ctx = baseCtx.cgContext
    // Flip coordinate system to top-down AND expose flipped NSGraphicsContext so text renders right-side-up
    ctx.translateBy(x: 0, y: heightPt)
    ctx.scaleBy(x: 1, y: -1)

    let flippedCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
    flippedCtx.imageInterpolation = .high
    flippedCtx.shouldAntialias = true
    NSGraphicsContext.current = flippedCtx

    let colorSpace = CGColorSpaceCreateDeviceRGB()

    // 1. Deep Obsidian Base Gradient (matching Finder background color #060a12 cleanly at edges!)
    let baseColors = [
        CGColor(colorSpace: colorSpace, components: [0.024, 0.039, 0.071, 1.0])!, // #060a12
        CGColor(colorSpace: colorSpace, components: [0.043, 0.075, 0.137, 1.0])!, // #0b1323
        CGColor(colorSpace: colorSpace, components: [0.024, 0.039, 0.071, 1.0])!  // #060a12
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: baseColors, locations: [0.0, 0.48, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: 0, y: 0),
            end: CGPoint(x: widthPt, y: heightPt),
            options: []
        )
    }

    // 2. Soft Atmospheric Ambient Glows (Mint left-center, Cyan right-center)
    func drawGlow(center: CGPoint, radius: CGFloat, rgba: [CGFloat]) {
        let c1 = CGColor(colorSpace: colorSpace, components: rgba)!
        let c2 = CGColor(colorSpace: colorSpace, components: [rgba[0], rgba[1], rgba[2], 0.0])!
        if let g = CGGradient(colorsSpace: colorSpace, colors: [c1, c2] as CFArray, locations: [0, 1]) {
            ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
        }
    }

    drawGlow(center: CGPoint(x: 330, y: 120), radius: 290, rgba: [0.133, 0.898, 0.780, 0.14]) // Mint top bloom
    drawGlow(center: CGPoint(x: 185, y: 215), radius: 170, rgba: [0.133, 0.898, 0.780, 0.09]) // App pad aura
    drawGlow(center: CGPoint(x: 475, y: 215), radius: 185, rgba: [0.161, 0.722, 0.980, 0.12]) // Applications aura

    // 3. Subtle Precision Dot Matrix in Background (hardware-craft texture)
    ctx.saveGState()
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.75, 0.86, 0.96, 0.045])!)
    let spacing: CGFloat = 22
    var yPos: CGFloat = 18
    while yPos < heightPt - 10 {
        var xPos: CGFloat = 18
        while xPos < widthPt - 10 {
            ctx.fillEllipse(in: CGRect(x: xPos - 0.65, y: yPos - 0.65, width: 1.3, height: 1.3))
            xPos += spacing
        }
        yPos += spacing
    }
    ctx.restoreGState()

    // 4. Subtle Header Typography ("Install Moler" + version badge + subtitle)
    let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 22, weight: .bold),
        .foregroundColor: NSColor(calibratedRed: 0.949, green: 0.965, blue: 0.980, alpha: 1.0),
        .kern: -0.45
    ]
    let titleStr = NSAttributedString(string: "Install Moler", attributes: titleAttrs)
    let titleSize = titleStr.size()

    let badgeAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: 10.5, weight: .semibold),
        .foregroundColor: NSColor(calibratedRed: 0.133, green: 0.898, blue: 0.780, alpha: 1.0)
    ]
    let badgeStr = NSAttributedString(string: version, attributes: badgeAttrs)
    let badgeTextSize = badgeStr.size()
    let badgeW = badgeTextSize.width + 16
    let badgeH: CGFloat = 20
    let headerGap: CGFloat = 9
    let totalHeaderW = titleSize.width + headerGap + badgeW
    let headerStartX = (widthPt - totalHeaderW) * 0.5
    let titleY: CGFloat = 24

    // Draw title (flipped text helper)
    func drawText(_ str: NSAttributedString, at pt: CGPoint) {
        ctx.saveGState()
        str.draw(at: pt)
        ctx.restoreGState()
    }

    drawText(titleStr, at: CGPoint(x: headerStartX, y: titleY))

    // Version pill next to title
    let pillRect = CGRect(
        x: headerStartX + titleSize.width + headerGap,
        y: titleY + (titleSize.height - badgeH) * 0.5 + 1,
        width: badgeW,
        height: badgeH
    )
    let pillPath = CGPath(roundedRect: pillRect, cornerWidth: badgeH * 0.5, cornerHeight: badgeH * 0.5, transform: nil)
    ctx.saveGState()
    ctx.addPath(pillPath)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.133, 0.898, 0.780, 0.14])!)
    ctx.fillPath()
    ctx.addPath(pillPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.133, 0.898, 0.780, 0.36])!)
    ctx.setLineWidth(1.0)
    ctx.strokePath()
    ctx.restoreGState()

    drawText(
        badgeStr,
        at: CGPoint(
            x: pillRect.minX + (badgeW - badgeTextSize.width) * 0.5,
            y: pillRect.minY + (badgeH - badgeTextSize.height) * 0.5 - 0.5
        )
    )

    // Subtitle
    let subAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13, weight: .regular),
        .foregroundColor: NSColor(calibratedRed: 0.620, green: 0.690, blue: 0.775, alpha: 1.0)
    ]
    let subStr = NSAttributedString(string: "Drag Moler into your Applications folder to install", attributes: subAttrs)
    let subSize = subStr.size()
    drawText(subStr, at: CGPoint(x: (widthPt - subSize.width) * 0.5, y: 56))

    // 5. Left & Right Frosted-Glass Target Pads (Finder icons land at (185, 196) and (475, 196))
    let padW: CGFloat = 178
    let padH: CGFloat = 186
    let padY: CGFloat = 104
    let leftPadRect = CGRect(x: 185 - padW * 0.5, y: padY, width: padW, height: padH)
    let rightPadRect = CGRect(x: 475 - padW * 0.5, y: padY, width: padW, height: padH)

    func drawPad(rect: CGRect, labelWidth: CGFloat, isDestination: Bool) {
        let path = CGPath(roundedRect: rect, cornerWidth: 26, cornerHeight: 26, transform: nil)

        // Subtle glass fill
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let topFill = isDestination
            ? CGColor(colorSpace: colorSpace, components: [0.133, 0.898, 0.780, 0.085])!
            : CGColor(colorSpace: colorSpace, components: [0.95, 0.97, 1.0, 0.055])!
        let botFill = CGColor(colorSpace: colorSpace, components: [0.05, 0.08, 0.14, 0.35])!
        if let g = CGGradient(colorsSpace: colorSpace, colors: [topFill, botFill] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(g, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
        }
        ctx.restoreGState()

        // Crisp border (solid specular on source pad, subtle dashed mint glow on destination pad)
        ctx.saveGState()
        ctx.addPath(path)
        if isDestination {
            ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.133, 0.898, 0.780, 0.42])!)
            ctx.setLineWidth(1.4)
            ctx.setLineDash(phase: 0, lengths: [6.5, 5.0])
        } else {
            ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.95, 0.97, 1.0, 0.14])!)
            ctx.setLineWidth(1.1)
        }
        ctx.strokePath()
        ctx.restoreGState()

        // High-contrast frosted silver-white pill right behind Finder's black filename label
        let pillH: CGFloat = 24
        let pillRect = CGRect(
            x: rect.midX - labelWidth * 0.5,
            y: rect.maxY - 38,
            width: labelWidth,
            height: pillH
        )
        let pillPath = CGPath(roundedRect: pillRect, cornerWidth: pillH * 0.5, cornerHeight: pillH * 0.5, transform: nil)
        ctx.saveGState()
        ctx.addPath(pillPath)
        ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.93, 0.96, 0.99, 0.92])!)
        ctx.fillPath()
        ctx.addPath(pillPath)
        ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.95])!)
        ctx.setLineWidth(0.8)
        ctx.strokePath()
        ctx.restoreGState()
    }

    drawPad(rect: leftPadRect, labelWidth: 96, isDestination: false)
    drawPad(rect: rightPadRect, labelWidth: 112, isDestination: true)

    // 6. Luminous Directional Drag Arrow + Triple Chevrons Between the Two Pads (dead-center at y: 197)
    let arrowCenterY: CGFloat = 197
    ctx.saveGState()

    // Soft pill track behind chevrons
    let trackRect = CGRect(x: 294, y: arrowCenterY - 22, width: 72, height: 44)
    let trackPath = CGPath(roundedRect: trackRect, cornerWidth: 22, cornerHeight: 22, transform: nil)
    ctx.addPath(trackPath)
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.133, 0.898, 0.780, 0.11])!)
    ctx.fillPath()
    ctx.addPath(trackPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.133, 0.898, 0.780, 0.28])!)
    ctx.setLineWidth(1.0)
    ctx.strokePath()

    // Three progressive glowing chevrons pointing right ->
    let chevronXs: [CGFloat] = [314, 329, 344]
    let chevronAlphas: [CGFloat] = [0.38, 0.68, 1.0]
    for (idx, cx) in chevronXs.enumerated() {
        let a = chevronAlphas[idx]
        let ch = CGMutablePath()
        ch.move(to: CGPoint(x: cx - 5.5, y: arrowCenterY - 8.5))
        ch.addLine(to: CGPoint(x: cx + 3.5, y: arrowCenterY))
        ch.addLine(to: CGPoint(x: cx - 5.5, y: arrowCenterY + 8.5))

        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(2.6)
        ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.18, 0.92, 0.82, a])!)
        if idx == 2 {
            ctx.setShadow(offset: .zero, blur: 10, color: CGColor(colorSpace: colorSpace, components: [0.133, 0.898, 0.780, 0.75])!)
        }
        ctx.addPath(ch)
        ctx.strokePath()
        ctx.restoreGState()
    }
    ctx.restoreGState()

    // 7. Clean Hairline Footer + First-Launch Gatekeeper Tip (kept comfortably above Path Bar!)
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.95, 0.97, 1.0, 0.08])!)
    ctx.setLineWidth(1.0)
    ctx.move(to: CGPoint(x: 42, y: 314))
    ctx.addLine(to: CGPoint(x: widthPt - 42, y: 314))
    ctx.strokePath()
    ctx.restoreGState()

    let footTopAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
        .foregroundColor: NSColor(calibratedRed: 0.68, green: 0.76, blue: 0.84, alpha: 0.92)
    ]
    let footTop = NSAttributedString(
        string: "Universal macOS  ·  Apple Silicon (M1–M6) & Intel  ·  Built-in Mole Engine",
        attributes: footTopAttrs
    )
    let ftSize = footTop.size()
    drawText(footTop, at: CGPoint(x: (widthPt - ftSize.width) * 0.5, y: 328))

    let footHintAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 10.5, weight: .regular),
        .foregroundColor: NSColor(calibratedRed: 0.52, green: 0.60, blue: 0.70, alpha: 0.90)
    ]
    let footHint = NSAttributedString(
        string: "First launch notice? Open System Settings → Privacy & Security → Open Anyway",
        attributes: footHintAttrs
    )
    let fhSize = footHint.size()
    drawText(footHint, at: CGPoint(x: (widthPt - fhSize.width) * 0.5, y: 350))

    NSGraphicsContext.restoreGraphicsState()

    let img = NSImage(size: NSSize(width: widthPt, height: heightPt))
    img.addRepresentation(rep)
    return img
}

func savePNG(_ image: NSImage, to url: URL) throws {
    guard let rep = image.representations.first as? NSBitmapImageRep,
          let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "DMGBackground", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
    }
    try data.write(to: url)
}

let img1x = renderDMGBackground(scale: 1.0)
let img2x = renderDMGBackground(scale: 2.0)

let png1x = outputDir.appendingPathComponent("dmg-bg.png")
let png2x = outputDir.appendingPathComponent("dmg-bg@2x.png")
try savePNG(img1x, to: png1x)
try savePNG(img2x, to: png2x)

print("Generated \(png1x.path) (660x420) and \(png2x.path) (1320x840)")
