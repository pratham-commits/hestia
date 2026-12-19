// Times the leftover-gap hot paths. Lab and fake apps only.
// Run: scripts/profile-lag.sh
// Swift note: `CFAbsoluteTimeGetCurrent` is a cheap clock. We do not use it
// in the app; this file is a profiler, not product code.

internal import CoreFoundation
internal import Foundation

@main
enum LagProfile {
    static let home = URL(fileURLWithPath: "/Users/test-home", isDirectory: true)
    static let lab = URL(fileURLWithPath: "/tmp/hestia-lag-lab", isDirectory: true)

    static func main() {
        let apps = fakeApps(count: 180)
        let tiles = fakeTiles(count: 80)
        let index = OwnershipIndex.make(apps: apps, home: home, lab: lab)

        let makeMS = time(repeat: 8) {
            _ = OwnershipIndex.make(apps: apps, home: home, lab: lab)
        }
        let lookupCachedMS = time(repeat: 50) {
            paintLookups(tiles: tiles, index: index)
        }
        let lookupRebuildMS = time(repeat: 4) {
            for url in tiles {
                for _ in 0..<3 {
                    _ = OwnershipIndex.make(apps: apps, home: home, lab: lab).owner(of: url)
                }
            }
        }
        let lastComponentMS = time(repeat: 20) {
            for url in tiles {
                _ = index.owner(of: url)
            }
        }

        let skipped = fakeSkipped(count: 40)
        let skipMS = time(repeat: 200) {
            _ = SkippedPath.checklist(skipped)
            _ = SkippedPath.summaryLine(skipped)
        }

        let leftoverRootCount = LeftoverCatalog.searchRoots(home: home, lab: lab).count
        let leftoverMS = time(repeat: 200) {
            _ = LeftoverCatalog.searchRoots(home: home, lab: lab)
        }
        let leftoverGroupsMS = timeLeftoverGroups()

        let pluginRootCount = PluginCatalog.searchRoots(home: home, lab: lab).count
        let pluginMS = timePluginLab()

        let listVsMeasure = timeListVsMeasure()

        print("apps=\(apps.count) tiles=\(tiles.count) lookup=walk-to-root")
        print(String(format: "ownership_make_ms=%.2f", makeMS))
        print(String(format: "ownership_paint_cached_80x3_ms=%.2f", lookupCachedMS))
        print(String(format: "ownership_paint_rebuild_80x3_ms=%.2f", lookupRebuildMS))
        print(String(format: "ownership_80_lookups_cached_ms=%.2f", lastComponentMS))
        print(String(format: "skipped_checklist_40_ms=%.3f", skipMS))
        print("leftover_root_count=\(leftoverRootCount)")
        print(String(format: "leftover_searchRoots_ms=%.3f", leftoverMS))
        print(String(format: "leftover_groups_lab_ms=%.2f", leftoverGroupsMS))
        print("plugin_root_count=\(pluginRootCount)")
        print(String(format: "plugin_items_lab_ms=%.2f", pluginMS))
        print(String(format: "listImmediate_ms=%.2f measureImmediate_ms=%.2f", listVsMeasure.0, listVsMeasure.1))
        if lookupRebuildMS > 0 {
            print(String(
                format: "rebuild_over_cached_x=%.1f",
                lookupRebuildMS / max(lookupCachedMS, 0.001)
            ))
        }
    }

    static func fakeApps(count: Int) -> [InstalledApp] {
        (0..<count).map { i in
            InstalledApp(
                url: URL(fileURLWithPath: "/Applications/LabApp\(i).app"),
                name: "LabApp\(i)",
                version: "1.0",
                bundleIdentifier: "com.hestia.labapp\(i)",
                size: 10_000_000,
                location: .computer
            )
        }
    }

    static func fakeTiles(count: Int) -> [URL] {
        let support = home.appendingPathComponent(
            "Library/Application Support",
            isDirectory: true
        )
        return (0..<count).map { i in
            support.appendingPathComponent("com.hestia.labapp\(i)", isDirectory: true)
        }
    }

    static func fakeSkipped(count: Int) -> [SkippedPath] {
        (0..<count).map { i in
            SkippedPath(
                url: home.appendingPathComponent("Library/Skip\(i)", isDirectory: true),
                reason: "permission"
            )
        }
    }

    /// One map paint: fill + text + label owner lookups per tile.
    static func paintLookups(tiles: [URL], index: OwnershipIndex) {
        for url in tiles {
            _ = index.owner(of: url)
            _ = index.owner(of: url)
            _ = index.owner(of: url)
        }
    }

    static func timeLeftoverGroups() -> Double {
        let support = lab.appendingPathComponent("Library/Application Support", isDirectory: true)
        let cookies = lab.appendingPathComponent("Library/Cookies", isDirectory: true)
        let nodes = (0..<40).map { i in
            FileNode.jobItem(
                url: support.appendingPathComponent("com.hestia.gone\(i)", isDirectory: true),
                size: Int64(1_000_000 - i * 1000),
                kind: .folder
            )
        }
        let kids: (URL) -> [FileNode] = { url in
            if ApplicationCatalog.normalizedPath(url) == ApplicationCatalog.normalizedPath(support) {
                return nodes
            }
            if ApplicationCatalog.normalizedPath(url) == ApplicationCatalog.normalizedPath(cookies) {
                return [
                    FileNode.jobItem(
                        url: cookies.appendingPathComponent("com.hestia.gone0.binarycookies"),
                        size: 400,
                        kind: .file
                    )
                ]
            }
            return []
        }
        return time(repeat: 20) {
            _ = LeftoverCatalog.groups(childrenOf: kids, installedIDs: [], home: home, lab: lab)
        }
    }

    static func timePluginLab() -> Double {
        let fm = FileManager.default
        let root = lab.appendingPathComponent("Library/LoginItems", isDirectory: true)
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        let item = root.appendingPathComponent("app.hestia.laglogin.app", isDirectory: true)
        try? fm.createDirectory(at: item, withIntermediateDirectories: true)
        let plist = item.appendingPathComponent("Info.plist")
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict>
        <key>CFBundleIdentifier</key><string>app.hestia.laglogin</string>
        </dict></plist>
        """
        try? xml.write(to: plist, atomically: true, encoding: .utf8)
        let node = FileNode.jobItem(url: item, size: 0, kind: .folder)
        let kids: (URL) -> [FileNode] = { url in
            ApplicationCatalog.normalizedPath(url) == ApplicationCatalog.normalizedPath(root) ? [node] : []
        }
        return time(repeat: 8) {
            _ = PluginCatalog.items(childrenOf: kids, installedIDs: [], home: home, lab: lab)
        }
    }

    static func timeListVsMeasure() -> (Double, Double) {
        let fm = FileManager.default
        let root = lab.appendingPathComponent("many-kids", isDirectory: true)
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        for i in 0..<60 {
            let child = root.appendingPathComponent("kid-\(i)", isDirectory: true)
            try? fm.createDirectory(at: child, withIntermediateDirectories: true)
            try? Data(repeating: 0x61, count: 2048).write(to: child.appendingPathComponent("f.txt"))
        }
        let listMS = time(repeat: 6) {
            _ = DirectoryWalk.listImmediate(url: root)
        }
        let measureMS = time(repeat: 6) {
            _ = try? DirectoryWalk.measureImmediate(url: root)
        }
        return (listMS, measureMS)
    }

    static func time(repeat count: Int, work: () -> Void) -> Double {
        work()
        let start = CFAbsoluteTimeGetCurrent()
        for _ in 0..<count { work() }
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        return elapsed / Double(count) * 1000
    }
}
