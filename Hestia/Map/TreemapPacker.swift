// Squarified treemap that always fits the current folder in one viewport.
//
// Rules we must not break:
// - every child of this folder is on screen (or rolled into "other" if there
//   are too many to label)
// - no scroll, no 2px slivers, labels have a real tile to sit in
//
// Algorithm, in plain language:
// 1. Give every tile a minimum width AND height so a name + size can fit.
//    Minimum area alone is not enough: 7_000 px² can still be a 14×500 sliver.
// 2. Leftover pixels go to tiles in proportion to file size.
//    One huge child gets most of the extra space; tiny siblings stay at min size.
// 3. Try a squarified treemap (Bruls). If it still made a sliver, park the
//    smallest children in a strip and squarify the rest. Last resort: rows.
//
// Swift note: `CGRect` is a rectangle (x, y, width, height). We use a top-left
// origin because the AppKit view is flipped to match SwiftUI.

internal import CoreGraphics
internal import Foundation

/// One packed rectangle, indexed into the caller's size list.
struct PackedTile: Equatable, Sendable {
    /// Index in the sizes array passed to `pack`.
    var index: Int
    /// Tile rectangle in the packer's coordinate space.
    var frame: CGRect
}

/// Squarified treemap with a minimum width and height per tile.
struct TreemapPacker: Sendable {
    /// Enough for a 13pt name and a 12pt size, matching the mockup.
    static let minTileWidth: CGFloat = 118
    static let minTileHeight: CGFloat = 54
    /// Absolute floor if the nest is tiny. Still shows a truncated name.
    static let floorWidth: CGFloat = 72
    static let floorHeight: CGFloat = 36
    /// Grout between tiles, drawn by shrinking each rect.
    static let grout: CGFloat = 3

    struct Result: Equatable, Sendable {
        var tiles: [PackedTile]
        /// How many trailing input items were merged into the last tile.
        var rolledCount: Int
        /// True when we had to use the row fallback instead of squarify.
        var usedRowFallback: Bool
    }

    /// Pack `sizes` into `bounds`. Returns one frame per visible item.
    /// If there are more items than can fit at the floor size, the smallest
    /// ones are meant to be rolled up by the caller; this function will
    /// only keep `maxVisible` slots (last slot is the rollup).
    ///
    /// Input is sorted largest-first so a huge folder stays top-left and an
    /// 8 KB file cannot sit above a 300 MB one.
    ///
    /// - Parameter compactStrip: Nest maps pack leftover small tiles tighter
    ///   so the large children can still squarify.
    static func pack(sizes: [Int64], in bounds: CGRect, compactStrip: Bool = false) -> Result {
        let box = bounds.standardized
        guard box.width > 1, box.height > 1, !sizes.isEmpty else {
            return Result(tiles: [], rolledCount: 0, usedRowFallback: false)
        }

        let sizes = sizes.sorted(by: >)
        let mins = chosenMinSize(bounds: box)
        let minW = mins.width
        let minH = mins.height

        let maxVisible = maxTiles(in: box, minWidth: minW, minHeight: minH)
        let rolled: Int
        let visibleSizes: [Int64]
        if sizes.count > maxVisible {
            if maxVisible <= 1 {
                visibleSizes = [max(sizes.reduce(0, +), 1)]
                rolled = sizes.count
            } else {
                let keep = maxVisible - 1
                let head = Array(sizes.prefix(keep))
                let tail = sizes.dropFirst(keep)
                let other = tail.reduce(Int64(0), +)
                visibleSizes = head + [max(other, 1)]
                rolled = tail.count
            }
        } else {
            visibleSizes = sizes
            rolled = 0
        }

        let packed = layout(
            sizes: visibleSizes,
            bounds: box,
            minWidth: minW,
            minHeight: minH,
            compactStrip: compactStrip
        )
        let grouted = packed.frames.enumerated().map { i, rect in
            PackedTile(index: i, frame: insetGrout(rect, bounds: box))
        }
        return Result(tiles: grouted, rolledCount: rolled, usedRowFallback: packed.usedRowFallback)
    }

    /// How many min-size tiles fit in this rectangle.
    static func maxTiles(in bounds: CGRect, minWidth: CGFloat, minHeight: CGFloat) -> Int {
        let cols = max(1, Int(floor(bounds.width / max(minWidth, 1))))
        let rows = max(1, Int(floor(bounds.height / max(minHeight, 1))))
        return max(1, cols * rows)
    }

    /// Each tile gets minWidth. Leftover width is split by size. Same idea as
    /// the 2D remaining-space step, but in one dimension so a tiny sibling
    /// cannot collapse to 2px.
    static func remainingSpace1D(sizes: [Int64], total: CGFloat, minimum: CGFloat) -> [CGFloat] {
        let n = CGFloat(sizes.count)
        guard n > 0, total > 0 else { return [] }
        let minTotal = minimum * n
        let leftover = max(0, total - minTotal)
        let weights = sizes.map { CGFloat(max($0, 1)) }
        let weightSum = max(weights.reduce(0, +), 1)
        let usedMin = min(minimum, total / n)
        return zip(sizes, weights).map { _, w in
            usedMin + leftover * (w / weightSum)
        }
    }

    // MARK: - Layout

    private struct Layout {
        var frames: [CGRect]
        var usedRowFallback: Bool
    }

    /// Prefer 118×54 so a name and size fit. If the children cannot all fit
    /// at that size, roll the smallest into "other" — do not shrink tiles
    /// until labels clip.
    private static func chosenMinSize(bounds: CGRect) -> (width: CGFloat, height: CGFloat) {
        let w = min(Self.minTileWidth, max(bounds.width, 1))
        let h = min(Self.minTileHeight, max(bounds.height, 1))
        return (w, h)
    }

    private static func layout(
        sizes: [Int64],
        bounds: CGRect,
        minWidth: CGFloat,
        minHeight: CGFloat,
        compactStrip: Bool
    ) -> Layout {
        if sizes.count == 1 {
            return Layout(frames: [bounds], usedRowFallback: false)
        }

        let areas = remainingSpaceAreas(
            sizes: sizes,
            bounds: bounds,
            minWidth: minWidth,
            minHeight: minHeight
        )
        let squarified = squarify(areas: areas, bounds: bounds)
        if isValid(squarified, bounds: bounds, minWidth: minWidth, minHeight: minHeight) {
            return Layout(frames: squarified, usedRowFallback: false)
        }

        if let stripped = stripPack(
            sizes: sizes,
            bounds: bounds,
            minWidth: minWidth,
            minHeight: minHeight,
            compactStrip: compactStrip
        ) {
            return Layout(frames: stripped, usedRowFallback: false)
        }

        return Layout(
            frames: rowPack(
                sizes: sizes,
                bounds: bounds,
                minWidth: minWidth,
                minHeight: minHeight
            ),
            usedRowFallback: true
        )
    }

    /// Area used only by squarify. Width/height mins are enforced after.
    static func remainingSpaceAreas(
        sizes: [Int64],
        bounds: CGRect,
        minWidth: CGFloat,
        minHeight: CGFloat
    ) -> [CGFloat] {
        let n = CGFloat(sizes.count)
        let minArea = minWidth * minHeight
        let totalArea = max(bounds.width * bounds.height, minArea * n)
        let leftover = max(0, totalArea - minArea * n)
        let weights = sizes.map { CGFloat(max($0, 1)) }
        let weightSum = max(weights.reduce(0, +), 1)
        return weights.map { w in
            minArea + leftover * (w / weightSum)
        }
    }

    private static func isValid(
        _ rects: [CGRect],
        bounds: CGRect,
        minWidth: CGFloat,
        minHeight: CGFloat
    ) -> Bool {
        guard rects.count > 0 else { return false }
        let slop: CGFloat = 0.75
        for rect in rects {
            if rect.width + slop < minWidth || rect.height + slop < minHeight { return false }
            if rect.minX < bounds.minX - slop || rect.minY < bounds.minY - slop { return false }
            if rect.maxX > bounds.maxX + slop || rect.maxY > bounds.maxY + slop { return false }
        }
        return true
    }

    /// Park the smallest children in a min-size strip. Squarify the rest in
    /// the leftover rectangle. This is what keeps Shared visible next to Users.
    private static func stripPack(
        sizes: [Int64],
        bounds: CGRect,
        minWidth: CGFloat,
        minHeight: CGFloat,
        compactStrip: Bool
    ) -> [CGRect]? {
        var strip: [Int] = []
        var main = Array(0..<sizes.count)

        func smallestMain() -> Int? {
            main.min { sizes[$0] < sizes[$1] }
        }

        for _ in 0..<sizes.count {
            guard let take = smallestMain(), main.count > 1 else { break }
            main.removeAll { $0 == take }
            strip.append(take)

            guard let placed = splitStrip(
                main: main,
                strip: strip,
                sizes: sizes,
                bounds: bounds,
                minWidth: minWidth,
                minHeight: minHeight,
                compactStrip: compactStrip
            ) else { continue }
            return placed
        }
        return nil
    }

    private static func splitStrip(
        main: [Int],
        strip: [Int],
        sizes: [Int64],
        bounds: CGRect,
        minWidth: CGFloat,
        minHeight: CGFloat,
        compactStrip: Bool
    ) -> [CGRect]? {
        let stripCount = strip.count
        let cols = max(1, Int(floor(bounds.width / max(minWidth, 1))))
        let stripRows = Int(ceil(Double(stripCount) / Double(cols)))
        let stripRowHeight = compactStrip ? min(minHeight, floorHeight) : minHeight
        let stripHeight = CGFloat(stripRows) * stripRowHeight
        // Leave at least one min-height row for the large tiles.
        guard stripHeight + minHeight <= bounds.height + 0.5 else { return nil }

        let stripBounds = CGRect(
            x: bounds.minX,
            y: bounds.maxY - stripHeight,
            width: bounds.width,
            height: stripHeight
        )
        let mainBounds = CGRect(
            x: bounds.minX,
            y: bounds.minY,
            width: bounds.width,
            height: bounds.height - stripHeight
        )

        let stripOrder = strip.sorted { sizes[$0] > sizes[$1] }
        let stripSizes = stripOrder.map { sizes[$0] }
        // Floor height so leftover small tiles do not eat the nest as a list.
        let stripFrames = rowPack(
            sizes: stripSizes,
            bounds: stripBounds,
            minWidth: minWidth,
            minHeight: stripRowHeight
        )

        let mainOrder = main.sorted { sizes[$0] > sizes[$1] }
        let mainSizes = mainOrder.map { sizes[$0] }
        let mainAreas = remainingSpaceAreas(
            sizes: mainSizes,
            bounds: mainBounds,
            minWidth: minWidth,
            minHeight: minHeight
        )
        // Do not accept a row-pack of huge+tiny as "good enough". Keep moving
        // slivers into the strip until squarify of the rest is clean.
        let mainFrames = squarify(areas: mainAreas, bounds: mainBounds)
        guard isValid(mainFrames, bounds: mainBounds, minWidth: minWidth, minHeight: minHeight) else {
            return nil
        }

        var out = Array(repeating: CGRect.zero, count: sizes.count)
        for (i, idx) in mainOrder.enumerated() { out[idx] = mainFrames[i] }
        for (i, idx) in stripOrder.enumerated() { out[idx] = stripFrames[i] }
        return out
    }

    // MARK: - Squarify

    /// Classic squarified treemap. Areas must already sum to width × height.
    static func squarify(areas: [CGFloat], bounds: CGRect) -> [CGRect] {
        let total = areas.reduce(0, +)
        guard total > 0 else { return [] }
        let scale = (bounds.width * bounds.height) / total
        let sized = areas.map { $0 * scale }

        var out: [CGRect] = []
        var row: [CGFloat] = []
        var x = bounds.minX
        var y = bounds.minY
        var w = bounds.width
        var h = bounds.height
        var i = 0
        while i < sized.count {
            let vertical = w >= h
            let a = sized[i]
            if row.isEmpty {
                row.append(a)
                i += 1
                continue
            }
            let side = vertical ? h : w
            if worst(row + [a], side: side) <= worst(row, side: side) {
                row.append(a)
                i += 1
            } else {
                let placed = layoutRow(row, x: x, y: y, w: w, h: h, vertical: vertical)
                out.append(contentsOf: placed.rects)
                x = placed.x
                y = placed.y
                w = placed.w
                h = placed.h
                row = []
            }
        }
        if !row.isEmpty {
            let placed = layoutRow(row, x: x, y: y, w: w, h: h, vertical: w >= h)
            out.append(contentsOf: placed.rects)
        }
        return out
    }

    /// Aspect-ratio cost for a row. Lower is squarer.
    private static func worst(_ row: [CGFloat], side: CGFloat) -> CGFloat {
        guard !row.isEmpty, side > 0 else { return .infinity }
        let s = row.reduce(0, +)
        guard let mx = row.max(), let mn = row.min(), mn > 0, s > 0 else { return .infinity }
        return max((side * side * mx) / (s * s), (s * s) / (side * side * mn))
    }

    private struct RowPlacement {
        var rects: [CGRect]
        var x: CGFloat
        var y: CGFloat
        var w: CGFloat
        var h: CGFloat
    }

    private static func layoutRow(
        _ row: [CGFloat],
        x: CGFloat,
        y: CGFloat,
        w: CGFloat,
        h: CGFloat,
        vertical: Bool
    ) -> RowPlacement {
        let s = row.reduce(0, +)
        var rects: [CGRect] = []
        if vertical {
            let rw = h > 0 ? s / h : 0
            var cy = y
            for a in row {
                let rh = rw > 0 ? a / rw : 0
                rects.append(CGRect(x: x, y: cy, width: rw, height: rh))
                cy += rh
            }
            return RowPlacement(rects: rects, x: x + rw, y: y, w: w - rw, h: h)
        }
        let rh = w > 0 ? s / w : 0
        var cx = x
        for a in row {
            let rw = rh > 0 ? a / rh : 0
            rects.append(CGRect(x: cx, y: y, width: rw, height: rh))
            cx += rw
        }
        return RowPlacement(rects: rects, x: x, y: y + rh, w: w, h: h - rh)
    }

    // MARK: - Row fallback (never overflows)

    /// Fill left-to-right, top-to-bottom. Each cell is at least min size.
    /// Extra width in a row is split by size. Extra height is split across rows.
    static func rowPack(
        sizes: [Int64],
        bounds: CGRect,
        minWidth: CGFloat,
        minHeight: CGFloat
    ) -> [CGRect] {
        let n = sizes.count
        guard n > 0 else { return [] }
        let cols = max(1, min(n, Int(floor(bounds.width / max(minWidth, 1)))))
        let rows = Int(ceil(Double(n) / Double(cols)))
        let rowHeight = bounds.height / CGFloat(max(rows, 1))
        var frames: [CGRect] = Array(repeating: .zero, count: n)
        var i = 0
        for r in 0..<rows {
            let start = i
            let end = min(n, start + cols)
            let rowSizes = Array(sizes[start..<end])
            let y = bounds.minY + CGFloat(r) * rowHeight
            let widths = remainingSpace1D(
                sizes: rowSizes,
                total: bounds.width,
                minimum: min(minWidth, bounds.width / CGFloat(max(rowSizes.count, 1)))
            )
            var x = bounds.minX
            for k in 0..<rowSizes.count {
                frames[start + k] = CGRect(x: x, y: y, width: widths[k], height: rowHeight)
                x += widths[k]
            }
            i = end
        }
        return frames
    }

    private static func insetGrout(_ rect: CGRect, bounds: CGRect) -> CGRect {
        let g = grout / 2
        var r = rect.insetBy(dx: g, dy: g)
        r = r.intersection(bounds)
        if r.width < 1 || r.height < 1 {
            return CGRect(
                x: rect.midX - 0.5,
                y: rect.midY - 0.5,
                width: max(1, rect.width),
                height: max(1, rect.height)
            ).intersection(bounds)
        }
        return r
    }
}
