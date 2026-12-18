// Command-line checks for map packing. Run with scripts/test-packer.sh.
// Swift note: `@main` means "start here" when this file is the program entry.

internal import CoreGraphics
internal import Foundation

@main
enum PackerTests {
    static func main() {
        var failed = 0
        failed += check("huge plus tiny both visible", hugePlusTiny())
        failed += check("all frames stay in bounds", twentyFit())
        failed += check("too many children rolls up", rollsUp())
        failed += check("does not shrink tiles to cram labels", doesNotCram())
        failed += check("nested tiny nest still fits", tinyNest())
        failed += check("zero and equal sizes", equalSizes())
        failed += check("one child fills the viewport", singleChild())
        failed += check("empty input", emptyInput())
        if failed == 0 {
            fputs("packer tests passed\n", stdout)
            exit(0)
        } else {
            fputs("packer tests failed: \(failed)\n", stderr)
            exit(1)
        }
    }

    static func check(_ name: String, _ ok: Bool) -> Int {
        if ok {
            fputs("ok  \(name)\n", stdout)
            return 0
        }
        fputs("FAIL  \(name)\n", stderr)
        return 1
    }

    static func hugePlusTiny() -> Bool {
        let bounds = CGRect(x: 0, y: 0, width: 800, height: 500)
        // 247 GB vs 0.6 GB — the original Users / Shared sliver bug.
        let result = TreemapPacker.pack(sizes: [247_400_000_000, 600_000_000], in: bounds)
        guard result.tiles.count == 2, result.rolledCount == 0 else { return false }
        let tiny = result.tiles.map(\.frame).min(by: { $0.width * $0.height < $1.width * $1.height })!
        // Shared must not be a 2px sliver.
        guard tiny.width >= TreemapPacker.floorWidth - 4 else { return false }
        guard tiny.height >= TreemapPacker.floorHeight - 4 else { return false }
        return allFit(result.tiles, in: bounds, minW: TreemapPacker.floorWidth, minH: TreemapPacker.floorHeight)
    }

    static func twentyFit() -> Bool {
        let bounds = CGRect(x: 0, y: 0, width: 900, height: 560)
        var sizes: [Int64] = []
        var n: Int64 = 80_000_000_000
        for _ in 0..<20 {
            sizes.append(n)
            n = max(1, n / 2)
        }
        let result = TreemapPacker.pack(sizes: sizes, in: bounds)
        guard result.tiles.count == 20 else { return false }
        return allFit(result.tiles, in: bounds, minW: TreemapPacker.floorWidth, minH: TreemapPacker.floorHeight)
    }

    static func doesNotCram() -> Bool {
        let bounds = CGRect(x: 0, y: 0, width: 800, height: 420)
        let sizes = Array(repeating: Int64(4_000), count: 48)
        let result = TreemapPacker.pack(sizes: sizes, in: bounds)
        guard result.rolledCount > 0 else { return false }
        guard result.tiles.count < 48 else { return false }
        let minW = TreemapPacker.minTileWidth - TreemapPacker.grout * 2 - 4
        let minH = TreemapPacker.minTileHeight - TreemapPacker.grout * 2 - 4
        return allFit(result.tiles, in: bounds, minW: minW, minH: minH)
    }

    static func rollsUp() -> Bool {
        let bounds = CGRect(x: 0, y: 0, width: 400, height: 220)
        let sizes = Array(repeating: Int64(1_000_000), count: 200)
        let result = TreemapPacker.pack(sizes: sizes, in: bounds)
        // 200 labeled tiles cannot fit. The rest become one "other" tile.
        guard result.tiles.count < 200 else { return false }
        guard result.rolledCount > 0 else { return false }
        return allFit(result.tiles, in: bounds, minW: 1, minH: 1)
    }

    static func tinyNest() -> Bool {
        let bounds = CGRect(x: 0, y: 0, width: 160, height: 90)
        let result = TreemapPacker.pack(sizes: [90, 8, 3, 1], in: bounds)
        guard result.tiles.count >= 1 else { return false }
        return allFit(result.tiles, in: bounds, minW: 1, minH: 1)
    }

    static func equalSizes() -> Bool {
        let bounds = CGRect(x: 0, y: 0, width: 640, height: 400)
        let result = TreemapPacker.pack(sizes: [0, 0, 0, 10], in: bounds)
        return result.tiles.count == 4
            && allFit(result.tiles, in: bounds, minW: TreemapPacker.floorWidth, minH: TreemapPacker.floorHeight)
    }

    static func singleChild() -> Bool {
        let bounds = CGRect(x: 0, y: 0, width: 700, height: 400)
        let result = TreemapPacker.pack(sizes: [42], in: bounds)
        guard result.tiles.count == 1 else { return false }
        let f = result.tiles[0].frame
        // After grout, still most of the viewport.
        return f.width > 600 && f.height > 300 && bounds.contains(f)
    }

    static func emptyInput() -> Bool {
        TreemapPacker.pack(sizes: [], in: CGRect(x: 0, y: 0, width: 100, height: 100)).tiles.isEmpty
    }

    static func allFit(_ tiles: [PackedTile], in bounds: CGRect, minW: CGFloat, minH: CGFloat) -> Bool {
        var covered: [CGRect] = []
        for tile in tiles {
            let f = tile.frame
            if f.width + 0.5 < minW || f.height + 0.5 < minH { return false }
            if f.minX < bounds.minX - 0.5 || f.minY < bounds.minY - 0.5 { return false }
            if f.maxX > bounds.maxX + 0.5 || f.maxY > bounds.maxY + 0.5 { return false }
            if f.width < 1 || f.height < 1 { return false }
            for other in covered {
                let overlap = f.intersection(other)
                // Grout can leave a gap; overlap should be empty or hairline.
                if overlap.width > 1 && overlap.height > 1 { return false }
            }
            covered.append(f)
        }
        return true
    }
}
