// Custom shrine glyphs. Reed stroke, not SF Symbols and not emoji.
// Swift note: we draw into a `CGContext` (a canvas). SwiftUI and AppKit both
// wrap that canvas, so one drawing path serves the sidebar, tiles, and dock icon.

internal import AppKit
internal import SwiftUI

/// Custom shrine glyph. Reed stroke, not SF Symbols.
enum ShrineIcon: String, Sendable {
    case mark
    case tiles
    case shrine
    case ghost
    case pages
    case tablets
    case mug
    case folder
    case file
    case plaque

    /// Pixel size of the glyph's view box.
    var viewBox: CGFloat { self == .mark ? 32 : 24 }

    /// Rasterized glyph at `size`.
    func image(size: CGFloat, color: NSColor, filled: Bool = true) -> NSImage {
        if self == .mark, let mark = Self.tintedMark(size: size, color: color) {
            return mark
        }
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        if let ctx = NSGraphicsContext.current?.cgContext {
            draw(in: ctx, size: size, color: color, filled: filled)
        }
        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    /// Dock shrine PNG, tinted to `color`. Nil when the asset is missing.
    private static func tintedMark(size: CGFloat, color: NSColor) -> NSImage? {
        guard let src = markTemplate() else { return nil }
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        defer { image.unlockFocus() }
        let rect = NSRect(origin: .zero, size: NSSize(width: size, height: size))
        color.setFill()
        rect.fill()
        src.draw(in: rect, from: .zero, operation: .destinationIn, fraction: 1)
        image.isTemplate = false
        return image
    }

    /// White-on-transparent shrine shipped next to the Dock PNGs.
    private static func markTemplate() -> NSImage? {
        if let url = Bundle.main.url(forResource: "hestia-mark", withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        let fallback = Bundle.main.bundleURL
            .appendingPathComponent("Contents/Resources/hestia-mark.png")
        return NSImage(contentsOf: fallback)
    }

    /// Draws the glyph into `ctx` at `size`.
    func draw(in ctx: CGContext, size: CGFloat, color: NSColor, filled: Bool) {
        let box = viewBox
        let scale = size / box
        ctx.saveGState()
        ctx.scaleBy(x: scale, y: scale)
        // SVG y grows down. CGContext y grows up unless we flip.
        ctx.translateBy(x: 0, y: box)
        ctx.scaleBy(x: 1, y: -1)
        ctx.setStrokeColor(color.cgColor)
        ctx.setFillColor(color.withAlphaComponent(0.15).cgColor)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        paint(ctx, filled: filled)
        ctx.restoreGState()
    }

    /// Plaster rounded square with the ember hearth mark, for the dock.
    static func makeAppIcon(pixelSize: Int) -> NSImage {
        let size = CGFloat(max(pixelSize, 16))
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        defer { image.unlockFocus() }
        let plaster = NSColor.hearthHex(0xF3EDE3)
        let ember = NSColor.hearthHex(0xC45C32)
        plaster.setFill()
        let inset = size * 0.04
        let radius = size * 0.22
        let rect = NSRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
        let markSize = size * 0.62
        let originX = (size - markSize) / 2
        let originY = (size - markSize) / 2 + size * 0.02
        NSGraphicsContext.current?.cgContext.saveGState()
        NSGraphicsContext.current?.cgContext.translateBy(x: originX, y: originY)
        if let ctx = NSGraphicsContext.current?.cgContext {
            ShrineIcon.mark.draw(in: ctx, size: markSize, color: ember, filled: true)
        }
        NSGraphicsContext.current?.cgContext.restoreGState()
        image.isTemplate = false
        return image
    }

    private func paint(_ ctx: CGContext, filled: Bool) {
        switch self {
        case .mark:
            // Same orange-outline shrine as the Dock PNG: roof, posts, arch,
            // three-tongue flame, brick plinth. Outline only — no oval fill.
            stroke(ctx, "M5.2 13.0 16.0 4.2 26.8 13.0", width: 1.55)
            stroke(ctx, "M8.0 14.2V24.8", width: 1.5)
            stroke(ctx, "M24.0 14.2V24.8", width: 1.5)
            stroke(ctx, "M11.6 24.8V17.4c0-3.0 2.0-5.2 4.4-5.2s4.4 2.2 4.4 5.2V24.8", width: 1.5)
            rect(ctx, x: 7.0, y: 24.6, w: 18.0, h: 3.8, rx: 0.7, width: 1.4, fill: false)
            stroke(ctx, "M13.0 24.6V28.4", width: 1.3)
            stroke(ctx, "M19.0 24.6V28.4", width: 1.3)
            paintThreeTongueFlame(ctx)
        case .tiles:
            rect(ctx, x: 2.1, y: 3.3, w: 8.7, h: 7.9, rx: 1.15, width: 1.55, fill: filled)
            rect(ctx, x: 12.4, y: 2.9, w: 9.4, h: 8.4, rx: 1.15, width: 1.55, fill: filled)
            rect(ctx, x: 2.0, y: 13.1, w: 11.6, h: 7.8, rx: 1.15, width: 1.55, fill: filled)
            rect(ctx, x: 14.9, y: 13.6, w: 7.0, h: 7.3, rx: 1.15, width: 1.55, fill: filled)
        case .shrine:
            stroke(ctx, "M4.2 9.4 12 3.3l7.9 6.1", width: 1.6)
            stroke(ctx, "M6.1 9.6v10.6h11.7V9.6", width: 1.55)
            path(ctx, "M9.1 20.2V13.4c0-1.6 1.3-2.7 2.9-2.7s2.8 1.1 2.8 2.7v6.8", width: 1.55, fill: filled)
            stroke(ctx, "M4.6 20.2h14.8", width: 1.6)
        case .ghost:
            dashed(ctx, "M3.6 9 10.2 3.8 16.6 9", width: 1.5)
            dashed(ctx, "M5.2 9.2v8.6h11V9.2", width: 1.45)
            rect(ctx, x: 11.4, y: 12.2, w: 9.4, h: 8.4, rx: 1.15, width: 1.6, fill: filled)
            stroke(ctx, "M13.4 14.8h5.4M13.4 17h3.6M13.4 19.1h4.4", width: 1.25)
        case .pages:
            path(ctx, "M7.2 4.4h8.6l3.4 3.4V16.6H7.2z", width: 1.35, fill: filled)
            stroke(ctx, "M15.8 4.5v3.4h3.4", width: 1.35)
            path(ctx, "M4.4 7.6h9.2l3.6 3.5V21H4.4z", width: 1.6, fill: filled)
            stroke(ctx, "M13.6 7.7v3.5h3.6", width: 1.55)
            stroke(ctx, "M6.8 12.4h6.8M6.8 15.1h5.2M6.8 17.8h4", width: 1.25)
        case .tablets:
            rect(ctx, x: 6.6, y: 3.2, w: 12.2, h: 8.1, rx: 1.1, width: 1.5, fill: filled)
            rect(ctx, x: 4.4, y: 8.0, w: 12.4, h: 8.2, rx: 1.1, width: 1.55, fill: filled)
            rect(ctx, x: 2.4, y: 12.8, w: 12.6, h: 8.0, rx: 1.1, width: 1.6, fill: filled)
            stroke(ctx, "M5.2 15.6h7.4M5.2 17.8h5.1", width: 1.2)
        case .mug:
            path(ctx, "M5.2 8.4h10.2v9.4c0 1.3-1 2.4-2.3 2.4H7.5c-1.3 0-2.3-1.1-2.3-2.4z", width: 1.6, fill: filled)
            stroke(ctx, "M15.4 10.2h1.4c2.3 0 3.6 1.6 3.6 3.8s-1.3 3.8-3.6 3.8H15.4", width: 1.6)
            stroke(ctx, "M5.4 8.3c1.4-2.8 8.6-2.8 10 0", width: 1.55)
            stroke(ctx, "M7.2 6.4c.6-.9 1.8-1.4 3.3-1.4", width: 1.25)
        case .folder:
            path(ctx, "M3.3 8.1V6.5c0-.7.5-1.2 1.15-1.2h5.05l1.55 1.85h9.5c.7 0 1.15.5 1.15 1.2v10.5c0 .75-.5 1.3-1.2 1.3H4.5c-.7 0-1.2-.55-1.2-1.3V8.1z", width: 1.55, fill: filled)
            stroke(ctx, "M3.3 9.4h17.4", width: 1.4)
        case .file:
            path(ctx, "M7.1 3.5h7.5l4.3 4.3V20.5H7.1z", width: 1.55, fill: filled)
            stroke(ctx, "M14.6 3.6v4.2h4.2", width: 1.5)
            stroke(ctx, "M9.3 12.1h6.4M9.3 15h4.8M9.3 17.8h5.4", width: 1.25)
        case .plaque:
            rect(ctx, x: 4.2, y: 5.4, w: 15.6, h: 15.2, rx: 1.4, width: 1.6, fill: filled)
            ctx.setLineWidth(1.45)
            ctx.addEllipse(in: CGRect(x: 12 - 1.55, y: 5.4 - 1.55, width: 3.1, height: 3.1))
            ctx.strokePath()
            stroke(ctx, "M7.6 11.2h8.7M7.6 14.4h6.2M7.6 17.4h4.4", width: 1.3)
        }
    }

    /// Three-tongue flame plus inner wick, matching the Dock shrine.
    private func paintThreeTongueFlame(_ ctx: CGContext) {
        stroke(
            ctx,
            "M13.0 24.2C11.6 21.0 12.4 18.6 13.8 17.2C12.4 17.8 11.4 16.8 11.8 15.2C13.0 14.4 14.2 15.2 14.8 13.6C15.4 11.6 15.8 9.8 16.2 8.4C17.2 10.4 18.0 12.4 18.6 14.0C19.4 15.0 20.8 14.6 21.0 16.0C21.2 17.4 20.2 18.0 19.2 17.4C20.2 19.2 20.8 21.4 19.2 24.2C17.8 24.8 14.2 24.8 13.0 24.2Z",
            width: 1.35
        )
        stroke(
            ctx,
            "M15.2 23.6C14.8 21.6 15.4 20.0 16.2 18.4C17.0 20.0 17.4 21.6 16.8 23.6",
            width: 1.2
        )
    }

    private func stroke(_ ctx: CGContext, _ d: String, width: CGFloat) {
        ctx.setLineWidth(width)
        SVGPath.add(d, to: ctx)
        ctx.strokePath()
    }

    private func dashed(_ ctx: CGContext, _ d: String, width: CGFloat) {
        ctx.setLineWidth(width)
        ctx.setLineDash(phase: 0, lengths: [1.8, 1.4])
        SVGPath.add(d, to: ctx)
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
    }

    private func path(_ ctx: CGContext, _ d: String, width: CGFloat, fill: Bool) {
        ctx.setLineWidth(width)
        SVGPath.add(d, to: ctx)
        if fill {
            ctx.drawPath(using: .fillStroke)
        } else {
            ctx.strokePath()
        }
    }

    private func rect(
        _ ctx: CGContext,
        x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, rx: CGFloat,
        width: CGFloat, fill: Bool
    ) {
        ctx.setLineWidth(width)
        let r = CGRect(x: x, y: y, width: w, height: h)
        let path = CGPath(roundedRect: r, cornerWidth: rx, cornerHeight: rx, transform: nil)
        ctx.addPath(path)
        if fill {
            ctx.drawPath(using: .fillStroke)
        } else {
            ctx.strokePath()
        }
    }
}

/// Tiny SVG path subset (M L H V C S Z and relative). Enough for our glyphs.
enum SVGPath {
    static func add(_ d: String, to ctx: CGContext) {
        let tokens = tokenize(d)
        var i = 0
        var cmd: Character = "M"
        var cx: CGFloat = 0
        var cy: CGFloat = 0
        var startX: CGFloat = 0
        var startY: CGFloat = 0
        var prevC2x: CGFloat = 0
        var prevC2y: CGFloat = 0
        var prevWasCurve = false

        func num() -> CGFloat {
            guard i < tokens.count else { return 0 }
            let v = CGFloat(Double(tokens[i]) ?? 0)
            i += 1
            return v
        }

        while i < tokens.count {
            let t = tokens[i]
            if let first = t.first, t.count == 1, first.isLetter {
                cmd = first
                i += 1
            }
            let rel = cmd.isLowercase
            let kind = Character(cmd.uppercased())
            switch kind {
            case "M":
                let x = rel ? cx + num() : num()
                let y = rel ? cy + num() : num()
                ctx.move(to: CGPoint(x: x, y: y))
                cx = x; cy = y
                startX = x; startY = y
                prevWasCurve = false
                cmd = rel ? "l" : "L"
            case "L":
                let x = rel ? cx + num() : num()
                let y = rel ? cy + num() : num()
                ctx.addLine(to: CGPoint(x: x, y: y))
                cx = x; cy = y
                prevWasCurve = false
            case "H":
                let x = rel ? cx + num() : num()
                ctx.addLine(to: CGPoint(x: x, y: cy))
                cx = x
                prevWasCurve = false
            case "V":
                let y = rel ? cy + num() : num()
                ctx.addLine(to: CGPoint(x: cx, y: y))
                cy = y
                prevWasCurve = false
            case "C":
                let x1 = rel ? cx + num() : num()
                let y1 = rel ? cy + num() : num()
                let x2 = rel ? cx + num() : num()
                let y2 = rel ? cy + num() : num()
                let x = rel ? cx + num() : num()
                let y = rel ? cy + num() : num()
                ctx.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
                cx = x; cy = y
                prevC2x = x2; prevC2y = y2
                prevWasCurve = true
            case "S":
                let x2 = rel ? cx + num() : num()
                let y2 = rel ? cy + num() : num()
                let x = rel ? cx + num() : num()
                let y = rel ? cy + num() : num()
                let x1 = prevWasCurve ? 2 * cx - prevC2x : cx
                let y1 = prevWasCurve ? 2 * cy - prevC2y : cy
                ctx.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
                cx = x; cy = y
                prevC2x = x2; prevC2y = y2
                prevWasCurve = true
            case "Z":
                ctx.closePath()
                cx = startX; cy = startY
                prevWasCurve = false
            default:
                i += 1
            }
        }
    }

    private static func tokenize(_ d: String) -> [String] {
        var out: [String] = []
        var cur = ""
        for ch in d {
            if ch.isLetter {
                if !cur.isEmpty { out.append(cur); cur = "" }
                out.append(String(ch))
            } else if ch == "-" || ch == "+" {
                if !cur.isEmpty { out.append(cur) }
                cur = String(ch)
            } else if ch == "." && cur.contains(".") {
                // SVG allows 6.2.9 to mean 6.2 then 0.9.
                if !cur.isEmpty { out.append(cur) }
                cur = "."
            } else if ch == "," || ch == " " || ch == "\n" {
                if !cur.isEmpty { out.append(cur); cur = "" }
            } else {
                cur.append(ch)
            }
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }
}

/// SwiftUI wrapper around a shrine glyph.
struct ShrineImage: View {
    var icon: ShrineIcon
    var size: CGFloat
    var color: Color

    var body: some View {
        // `Canvas` is SwiftUI's drawing view. We reuse the AppKit path code.
        Canvas { context, canvasSize in
            let ns = NSColor(color)
            let image = icon.image(size: min(canvasSize.width, canvasSize.height), color: ns)
            context.draw(Image(nsImage: image), in: CGRect(origin: .zero, size: canvasSize))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
