import AppKit
import ImageIO
import SwiftUI

/// Decodes bundled 3D artwork once at exact Retina pixel dimensions via ImageIO
/// instead of re-reading and decompressing full-resolution images on every SwiftUI redraw.
final class DSAssetCache: @unchecked Sendable {
    static let shared = DSAssetCache()

    private let images: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.totalCostLimit = 6 * 1024 * 1024
        cache.countLimit = 24
        return cache
    }()

    // Separate one-entry cache so a scene never evicts the sidebar icons.
    private let scenes: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 1
        cache.totalCostLimit = 7 * 1024 * 1024
        return cache
    }()

    func scene(named name: String) -> NSImage? {
        bundledImage(named: name, ext: "jpg", maxPixelDimension: 1672, isScene: true)
    }

    func bundledImage(named name: String, ext: String, maxPixelDimension: CGFloat, isScene: Bool = false) -> NSImage? {
        let key = "\(name).\(ext)@\(Int(maxPixelDimension))"
        let cache = isScene ? scenes : images
        if let cached = cache.object(forKey: key as NSString) { return cached }

        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else { return nil }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxPixelDimension)
        ]

        let nsImage: NSImage
        if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            let ptSize = NSSize(width: CGFloat(cgImage.width) / 2.0, height: CGFloat(cgImage.height) / 2.0)
            nsImage = NSImage(cgImage: cgImage, size: ptSize)
        } else if let fallback = NSImage(contentsOf: url) {
            nsImage = fallback
        } else {
            return nil
        }

        let cost = Int(nsImage.size.width * nsImage.size.height * 16)
        cache.setObject(nsImage, forKey: key as NSString, cost: cost)
        return nsImage
    }
}

/// Bounded in-memory cache for macOS file & app icons to avoid repeated LaunchServices
/// queries and oversized 512x512 GPU textures during list scrolling.
final class AppIconCache: @unchecked Sendable {
    static let shared = AppIconCache()

    private let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 160
        c.totalCostLimit = 8 * 1024 * 1024 // ~8 MB cap
        return c
    }()

    func icon(forFile path: String, pointSize: CGFloat) -> NSImage {
        let bucket = Int(pointSize.rounded())
        let key = "\(path)#\(bucket)" as NSString
        if let hit = cache.object(forKey: key) {
            return hit
        }
        let raw = NSWorkspace.shared.icon(forFile: path)
        let target = NSSize(width: pointSize, height: pointSize)
        let rendered = NSImage(size: target, flipped: false) { rect in
            raw.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
            return true
        }
        let cost = bucket * bucket * 16 // approx @2x RGBA bytes
        cache.setObject(rendered, forKey: key, cost: cost)
        return rendered
    }
}

/// Custom vector template icon for Moler in the macOS Menu Bar:
/// A crisp minimalist silhouette of Moler's goggled mole emerging from a circular drive ring.
/// Rendered as an `isTemplate = true` NSImage so macOS automatically tints it for Light/Dark
/// menu bars and Retina displays at zero asset/memory overhead.
enum MolerMenuBarIcon {
    static let templateImage: NSImage = makeTemplateImage(pointSize: 18)

    static func makeTemplateImage(pointSize: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: pointSize, height: pointSize), flipped: false) { bounds in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.saveGState()
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            // Normalize drawing coordinate space to 18x18 (origin bottom-left in non-flipped AppKit)
            let scale = bounds.width / 18.0
            ctx.scaleBy(x: scale, y: scale)

            NSColor.black.setFill()
            NSColor.black.setStroke()

            // 1. Bottom circular anodized ring / portal rim (sweeping arc around the base)
            let rimPath = NSBezierPath()
            rimPath.lineWidth = 1.65
            rimPath.lineCapStyle = .round
            // Elliptical ring hugging the bottom of the mole
            let rimRect = NSRect(x: 1.4, y: 1.8, width: 15.2, height: 6.2)
            rimPath.appendOval(in: rimRect)
            rimPath.stroke()

            // Mask inner portal so mole cleanly emerges from inside the ring
            ctx.saveGState()
            ctx.setBlendMode(.clear)
            let innerClear = NSBezierPath(ovalIn: NSRect(x: 3.0, y: 3.8, width: 12.0, height: 5.4))
            innerClear.fill()
            ctx.restoreGState()

            // Re-stroke front lower lip of the ring so the mole sits *inside* the portal
            let frontLip = NSBezierPath()
            frontLip.lineWidth = 1.75
            frontLip.lineCapStyle = .round
            frontLip.move(to: NSPoint(x: 1.6, y: 4.8))
            frontLip.curve(
                to: NSPoint(x: 16.4, y: 4.8),
                controlPoint1: NSPoint(x: 3.6, y: 0.9),
                controlPoint2: NSPoint(x: 14.4, y: 0.9)
            )
            frontLip.stroke()

            // 2. Cute round ears peeking out on top-left & top-right
            NSBezierPath(ovalIn: NSRect(x: 3.4, y: 12.2, width: 3.2, height: 3.2)).fill()
            NSBezierPath(ovalIn: NSRect(x: 11.4, y: 12.2, width: 3.2, height: 3.2)).fill()

            // 3. Mole head & upper torso emerging cleanly from the ring
            let bodyPath = NSBezierPath(roundedRect: NSRect(x: 4.1, y: 4.0, width: 9.8, height: 11.5), xRadius: 4.9, yRadius: 4.9)
            bodyPath.fill()

            // 4. Two tiny paws resting on the front rim of the portal
            NSBezierPath(ovalIn: NSRect(x: 4.5, y: 2.3, width: 2.5, height: 2.1)).fill()
            NSBezierPath(ovalIn: NSRect(x: 11.0, y: 2.3, width: 2.5, height: 2.1)).fill()

            // 5. Cut out Moler's signature goggle lenses & happy nose bridge using .clear
            ctx.saveGState()
            ctx.setBlendMode(.clear)

            // Left & right goggle lenses (signature visor look!)
            let leftLens = NSBezierPath(roundedRect: NSRect(x: 5.0, y: 9.6, width: 3.55, height: 2.85), xRadius: 1.2, yRadius: 1.2)
            let rightLens = NSBezierPath(roundedRect: NSRect(x: 9.45, y: 9.6, width: 3.55, height: 2.85), xRadius: 1.2, yRadius: 1.2)
            leftLens.fill()
            rightLens.fill()

            // Tiny goggle strap bridge & nose highlight cutout
            let bridge = NSBezierPath(rect: NSRect(x: 8.3, y: 10.65, width: 1.4, height: 0.85))
            bridge.fill()

            // Cute little button nose / smile notch below goggles
            let nose = NSBezierPath(ovalIn: NSRect(x: 8.15, y: 7.35, width: 1.7, height: 1.25))
            nose.fill()

            ctx.restoreGState()

            // 6. Crisp tiny eye pupils inside each goggle lens so the mascot feels alive
            NSBezierPath(ovalIn: NSRect(x: 6.35, y: 10.55, width: 1.05, height: 1.05)).fill()
            NSBezierPath(ovalIn: NSRect(x: 10.6, y: 10.55, width: 1.05, height: 1.05)).fill()

            ctx.restoreGState()
            return true
        }
        image.isTemplate = true
        return image
    }
}
