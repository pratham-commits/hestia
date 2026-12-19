// AppKit treemap. SwiftUI is weak at click-accurate nested rectangles, so this
// view draws tiles itself.
// Swift note: `NSView` is the AppKit building block. `isFlipped = true` puts
// (0,0) at the top-left, same as SwiftUI.

internal import AppKit

/// Shared pause so a double-click can cancel nest or list-expand.
enum FolderClickTiming {
    /// Wait this long before treating a click as a single-click nest.
    static var singleClickDelay: TimeInterval {
        NSEvent.doubleClickInterval + 0.05
    }
}

/// AppKit view that draws packed tiles and handles nest / enter clicks.
final class TreemapNSView: NSView {
    /// One on-screen tile, possibly with nested children.
    struct Tile {
        var node: FileNode
        var frame: CGRect
        var expanded: Bool
        var header: CGRect
        var minus: CGRect
        var nest: CGRect
        var children: [Tile]
    }

    var tiles: [Tile] = [] {
        didSet { needsDisplay = true }
    }
    var sourceNodes: [FileNode] = []
    var nested: Set<URL> = []
    var parentURL: URL = HestiaURLs.volumes
    var childrenOf: (URL) -> [FileNode] = { _ in [] }
    var selectedURL: URL?
    var selectedURLs: Set<URL> = []
    var isSelecting = false
    var onSelect: ((FileNode) -> Void)?
    var onToggleSelect: ((FileNode) -> Void)?
    var onNest: ((FileNode) -> Void)?
    var onEnter: ((FileNode) -> Void)?
    var onCollapse: ((URL) -> Void)?
    /// Installed app that claims this path, if any.
    var ownerOf: (URL) -> FolderOwner? = { _ in nil }

    override func layout() {
        super.layout()
        relayout()
    }

    func relayout() {
        tiles = TreemapLayout.build(
            nodes: sourceNodes,
            in: bounds,
            nested: nested,
            parentURL: parentURL,
            childrenOf: childrenOf
        )
    }

    private var clickWork: DispatchWorkItem?
    private var hoverURL: URL?
    private var hoverPoint: CGPoint?

    override var isFlipped: Bool { true }
    /// False so a too-large hosting frame cannot paint over SwiftUI chrome.
    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { true }
    override var clipsToBounds: Bool {
        get { true }
        set { }
    }

    override func updateLayer() {
        layer?.backgroundColor = backgroundColor.cgColor
    }

    override var wantsUpdateLayer: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        backgroundColor.setFill()
        dirtyRect.fill()
        for tile in tiles {
            drawTile(tile, depth: 0)
        }
        drawHoverTip()
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let url = hitTile(at: point, in: tiles)?.node.url
        if url != hoverURL || hoverPoint != point {
            hoverURL = url
            hoverPoint = url == nil ? nil : point
            needsDisplay = true
        }
    }

    override func mouseExited(with event: NSEvent) {
        hoverURL = nil
        hoverPoint = nil
        needsDisplay = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(
            NSTrackingArea(
                rect: bounds,
                options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
        )
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        handleClick(
            at: point,
            clickCount: event.clickCount,
            commandKey: event.modifierFlags.contains(.command)
        )
    }

    /// View-local point. Tests call this so they do not have to build an NSEvent.
    func handleClick(at point: CGPoint, clickCount: Int, commandKey: Bool = false) {
        guard let hit = hitDetail(at: point, in: tiles) else { return }

        if clickCount >= 2 {
            clickWork?.cancel()
            clickWork = nil
            if hit.tile.node.isDirectory {
                onEnter?(hit.tile.node)
            }
            return
        }

        if commandKey || isSelecting {
            clickWork?.cancel()
            clickWork = nil
            onToggleSelect?(hit.tile.node)
            return
        }

        // Nested header: wait so a double-click can enter instead.
        if hit.tile.expanded, hit.inHeader {
            clickWork?.cancel()
            let work = DispatchWorkItem { [weak self] in
                self?.onCollapse?(hit.tile.node.url)
            }
            clickWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + FolderClickTiming.singleClickDelay, execute: work)
            return
        }

        clickWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.onSelect?(hit.tile.node)
            if hit.tile.node.isDirectory, !hit.tile.expanded {
                self.onNest?(hit.tile.node)
            }
        }
        clickWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + FolderClickTiming.singleClickDelay, execute: work)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    // MARK: - Hit testing

    private struct Hit {
        var tile: Tile
        var inHeader: Bool
        var inMinus: Bool
    }

    private func hitDetail(at point: CGPoint, in tiles: [Tile]) -> Hit? {
        for tile in tiles.reversed() {
        if tile.expanded {
            if let child = hitDetail(at: point, in: tile.children) {
                return child
            }
            if tile.header.contains(point) {
                return Hit(tile: tile, inHeader: true, inMinus: false)
            }
                if tile.frame.contains(point) {
                    return Hit(tile: tile, inHeader: false, inMinus: false)
                }
            } else if tile.frame.contains(point) {
                return Hit(tile: tile, inHeader: false, inMinus: false)
            }
        }
        return nil
    }

    private func hitTile(at point: CGPoint, in tiles: [Tile]) -> Tile? {
        hitDetail(at: point, in: tiles)?.tile
    }

    // MARK: - Drawing

    private var isDark: Bool {
        effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    private var backgroundColor: NSColor {
        NSColor.hearthHex(isDark ? 0x161310 : 0xF3EDE3)
    }

    private func drawTile(_ tile: Tile, depth: Int) {
        let dark = isDark
        let fill = fillColor(for: tile.node, dark: dark)
        let text = textColor(for: tile.node, dark: dark)
        let path = NSBezierPath(roundedRect: tile.frame, xRadius: 3, yRadius: 3)
        fill.setFill()
        path.fill()

        let selected = selectedURLs.contains(tile.node.url)
            || (!isSelecting && selectedURL == tile.node.url)
            || hoverURL == tile.node.url
        if selected {
            NSColor.hearthHex(dark ? 0xE07A48 : 0xC45C32).setStroke()
            path.lineWidth = 1
            path.stroke()
        }

        if tile.expanded {
            drawHeader(tile, text: text, dark: dark)
            for child in tile.children {
                drawTile(child, depth: depth + 1)
            }
        } else {
            drawLabel(tile.node, in: tile.frame, text: text, dark: dark)
        }
    }

    private func drawHeader(_ tile: Tile, text: NSColor, dark: Bool) {
        let sizeWidth: CGFloat = 76
        let nameRect = CGRect(
            x: tile.header.minX + 8,
            y: tile.header.minY,
            width: max(0, tile.header.width - sizeWidth - 16),
            height: tile.header.height
        )
        drawString(tile.node.name, in: nameRect, color: text, size: 12, serif: true, icon: tile.node)
        let sizeRect = CGRect(
            x: tile.header.maxX - sizeWidth - 8,
            y: tile.header.minY,
            width: sizeWidth,
            height: tile.header.height
        )
        drawString(ByteSize.format(tile.node.size), in: sizeRect, color: text, size: 11, serif: false, icon: nil, align: .right)
    }

    private func drawLabel(_ node: FileNode, in frame: CGRect, text: NSColor, dark: Bool) {
        let pad: CGFloat = 8
        let owner = ownerOf(node.url)
        let showOwner = owner != nil && frame.height >= 62
        let showSize = frame.height >= 44
        let nameHeight: CGFloat = showSize ? 18 : max(16, frame.height - 10)
        let nameRect = CGRect(
            x: frame.minX + pad,
            y: frame.minY + 6,
            width: frame.width - pad * 2,
            height: nameHeight
        )
        drawString(node.name, in: nameRect, color: text, size: frame.height < 64 ? 11 : 13, serif: true, icon: node)
        if showOwner, let owner {
            let ownerRect = CGRect(
                x: frame.minX + pad,
                y: frame.minY + 26,
                width: frame.width - pad * 2,
                height: 16
            )
            drawString(owner.appName, in: ownerRect, color: text, size: 11, serif: false, icon: nil)
        }
        guard showSize else { return }
        let sizeRect = CGRect(x: frame.minX + pad, y: frame.maxY - 22, width: frame.width - pad * 2, height: 16)
        drawString(ByteSize.format(node.size), in: sizeRect, color: text, size: 12, serif: false, icon: nil)
    }

    private func drawString(
        _ string: String,
        in rect: CGRect,
        color: NSColor,
        size: CGFloat,
        serif: Bool,
        icon: FileNode?,
        align: NSTextAlignment = .left
    ) {
        guard rect.width > 8, rect.height > 8 else { return }
        var x = rect.minX
        if let icon {
            let glyph = NodeKindStyle.isFile(icon) ? ShrineIcon.file : ShrineIcon.folder
            let image = glyph.image(size: 13, color: color)
            let iconRect = CGRect(x: x, y: rect.midY - 6.5, width: 13, height: 13)
            image.draw(in: iconRect)
            x += 18
        }
        let textRect = CGRect(x: x, y: rect.minY, width: max(0, rect.maxX - x), height: rect.height)
        // Ask the system for New York via the serif design. Do not request the
        // private ".NewYork-Regular" name — CoreText will substitute Times.
        let font: NSFont
        if serif, let serifDescriptor = NSFont.systemFont(ofSize: size).fontDescriptor.withDesign(.serif) {
            font = NSFont(descriptor: serifDescriptor, size: size) ?? NSFont.systemFont(ofSize: size)
        } else {
            font = NSFont.systemFont(ofSize: size)
        }
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        para.alignment = align
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: para,
        ]
        let ns = string as NSString
        var drawRect = textRect
        let bound = ns.boundingRect(with: textRect.size, options: [.usesLineFragmentOrigin], attributes: attrs)
        drawRect.origin.y += max(0, (textRect.height - bound.height) / 2)
        ns.draw(with: drawRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: attrs)
    }

    /// Name and size chip next to the pointer so truncated tiles stay readable.
    private func drawHoverTip() {
        guard let url = hoverURL, let point = hoverPoint,
              let node = node(for: url, in: tiles) else { return }
        let dark = isDark
        let title = node.name
        let sizeText = node.capacity.map { ByteSize.formatUsed(node.size, of: $0) }
            ?? ByteSize.format(node.size)
        let ownerLine = ownerOf(url)?.ownedByLine
        let titleFont = NSFont.systemFont(ofSize: 13, weight: .medium)
        let sizeFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        let titleColor = NSColor.hearthHex(dark ? 0xE7DCCE : 0x2C261E)
        let sizeColor = NSColor.hearthHex(dark ? 0xA89B8C : 0x6E6458)
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: titleFont,
            .foregroundColor: titleColor,
        ]
        let sizeAttrs: [NSAttributedString.Key: Any] = [
            .font: sizeFont,
            .foregroundColor: sizeColor,
        ]
        let titleSize = (title as NSString).size(withAttributes: titleAttrs)
        let sizeLineSize = (sizeText as NSString).size(withAttributes: sizeAttrs)
        let ownerSize = ownerLine.map { ($0 as NSString).size(withAttributes: sizeAttrs) } ?? .zero
        let padX: CGFloat = 10
        let padY: CGFloat = 7
        let gap: CGFloat = 2
        let extra = ownerLine == nil ? 0 : ownerSize.height + gap
        var rect = CGRect(
            x: point.x + 16,
            y: point.y + 18,
            width: ceil(max(titleSize.width, sizeLineSize.width, ownerSize.width)) + padX * 2,
            height: ceil(titleSize.height + sizeLineSize.height + extra + gap) + padY * 2
        )
        if rect.maxX > bounds.maxX - 4 { rect.origin.x = max(4, bounds.maxX - rect.width - 4) }
        if rect.maxY > bounds.maxY - 4 { rect.origin.y = max(4, point.y - rect.height - 10) }
        if rect.minX < 4 { rect.origin.x = 4 }
        if rect.minY < 4 { rect.origin.y = 4 }

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 10
        shadow.shadowOffset = NSSize(width: 0, height: 0)
        shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.5 : 0.22)
        shadow.set()
        let path = NSBezierPath(roundedRect: rect, xRadius: 7, yRadius: 7)
        NSColor.hearthHex(dark ? 0x1E1A16 : 0xF3EDE3).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSColor.hearthHex(dark ? 0xE07A48 : 0xC45C32).setStroke()
        path.lineWidth = 1
        path.stroke()
        (title as NSString).draw(
            at: CGPoint(x: rect.minX + padX, y: rect.minY + padY),
            withAttributes: titleAttrs
        )
        var y = rect.minY + padY + titleSize.height + gap
        if let ownerLine {
            (ownerLine as NSString).draw(
                at: CGPoint(x: rect.minX + padX, y: y),
                withAttributes: sizeAttrs
            )
            y += ownerSize.height + gap
        }
        (sizeText as NSString).draw(
            at: CGPoint(x: rect.minX + padX, y: y),
            withAttributes: sizeAttrs
        )
    }

    private func node(for url: URL, in tiles: [Tile]) -> FileNode? {
        for tile in tiles {
            if tile.node.url == url { return tile.node }
            if let nested = node(for: url, in: tile.children) { return nested }
        }
        return nil
    }

    private func fillColor(for node: FileNode, dark: Bool) -> NSColor {
        if isSystem(node) {
            return NSColor.hearthHex(dark ? 0x4A5554 : 0x8B9897)
        }
        if let owner = ownerOf(node.url) {
            return NSColor.hearthOwnerFill(pigment: owner.pigment, dark: dark)
        }
        return NSColor.hearthHex(dark ? 0x3A342C : 0xCFC6B8)
    }

    private func textColor(for node: FileNode, dark: Bool) -> NSColor {
        if isSystem(node) {
            return NSColor.hearthHex(dark ? 0x161310 : 0xF3EDE3)
        }
        if ownerOf(node.url) != nil {
            return NSColor.hearthHex(dark ? 0x161310 : 0xF3EDE3)
        }
        return NSColor.hearthHex(dark ? 0xE7DCCE : 0x2C261E)
    }

    private func isSystem(_ node: FileNode) -> Bool {
        let name = node.name
        return name == "System" || name == "private" || name == "usr" || name == "bin"
            || name == "sbin" || name == "cores" || name == "tmp" || name == "opt"
            || node.url.path == "/System"
    }
}

/// Turns nodes into nested `TreemapNSView.Tile` values.
enum TreemapLayout {
    /// Header band used when a tile is nested open.
    static let headerHeight: CGFloat = 28

    /// Packs `nodes` into `bounds`, expanding URLs in `nested`.
    /// Nested maps pass `compactStrip` so leftover small children do not
    /// fill the nest as a list of equal-height rows.
    static func build(
        nodes: [FileNode],
        in bounds: CGRect,
        nested: Set<URL>,
        parentURL: URL,
        childrenOf: (URL) -> [FileNode],
        compactStrip: Bool = false
    ) -> [TreemapNSView.Tile] {
        guard !nodes.isEmpty, bounds.width > 2, bounds.height > 2 else { return [] }
        let sorted = nodes.sorted { $0.size > $1.size }
        let packed = TreemapPacker.pack(
            sizes: sorted.map(\.size),
            in: bounds,
            compactStrip: compactStrip
        )
        let visible: [FileNode]
        if packed.rolledCount > 0, packed.tiles.count >= 1 {
            let headCount = packed.tiles.count - 1
            let head = Array(sorted.prefix(headCount))
            let tail = Array(sorted.dropFirst(headCount))
            visible = head + [FileNode.makeRollup(named: "other", parent: parentURL, nodes: tail)]
        } else {
            visible = sorted
        }
        return zip(visible, packed.tiles).map { node, packedTile in
            makeTile(node: node, frame: packedTile.frame, nested: nested, childrenOf: childrenOf)
        }
    }

    private static func makeTile(
        node: FileNode,
        frame: CGRect,
        nested: Set<URL>,
        childrenOf: (URL) -> [FileNode]
    ) -> TreemapNSView.Tile {
        let innerKids = node.isRollup ? node.children : childrenOf(node.url)
        let open = nested.contains(node.url) && node.isDirectory
        if open {
            let header = CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: min(headerHeight, frame.height))
            let nest = CGRect(
                x: frame.minX + 3,
                y: header.maxY,
                width: max(0, frame.width - 6),
                height: max(0, frame.maxY - header.maxY - 3)
            )
            let childTiles = innerKids.isEmpty
                ? []
                : build(
                    nodes: innerKids,
                    in: nest,
                    nested: nested,
                    parentURL: node.url,
                    childrenOf: childrenOf,
                    compactStrip: true
                )
            return TreemapNSView.Tile(
                node: node, frame: frame, expanded: true,
                header: header, minus: .zero, nest: nest, children: childTiles
            )
        }
        return TreemapNSView.Tile(
            node: node, frame: frame, expanded: false,
            header: .zero, minus: .zero, nest: .zero, children: []
        )
    }
}
