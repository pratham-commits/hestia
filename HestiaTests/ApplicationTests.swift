// Command-line checks for the Applications catalog. Run with
// scripts/test-applications.sh.
// Swift note: `@main` means "start here" when this file is the program entry.

internal import Foundation

@main
enum ApplicationTests {
    static let home = URL(fileURLWithPath: "/Users/test-home", isDirectory: true)

    static func main() async {
        var failed = 0
        failed += check("collects apps from all three folders", collectsFromThreeFolders())
        failed += check("includes Utilities one level down", includesUtilities())
        failed += check("does not enter a .app bundle", doesNotEnterApp())
        failed += check("sorts by size then name", sortsBySize())
        failed += check("Safari is System, Lab is Home", locations())
        failed += check("search matches name and bundle id", search())
        failed += check("empty search returns all", emptySearch())
        failed += check("uncaps Application folders", uncapsApplicationFolders())
        failed += check("measures a tiny bundle", await measuresTinyBundle())
        if failed == 0 {
            fputs("application tests passed\n", stdout)
            exit(0)
        } else {
            fputs("application tests failed: \(failed)\n", stderr)
            exit(1)
        }
    }

    static func check(_ name: String, _ ok: Bool) -> Int {
        fputs((ok ? "ok  " : "FAIL  ") + name + "\n", ok ? stdout : stderr)
        return ok ? 0 : 1
    }

    static func collectsFromThreeFolders() -> Bool {
        let names = Set(catalog().map(\.name))
        return names == ["Pages", "Hestia", "Terminal", "Safari", "Lab"]
    }

    static func includesUtilities() -> Bool {
        catalog().contains { $0.url.path.hasSuffix("/Utilities/Terminal.app") }
    }

    static func doesNotEnterApp() -> Bool {
        !catalog().contains { $0.name == "Helper" }
    }

    static func sortsBySize() -> Bool {
        let names = catalog().map(\.name)
        return names == ["Pages", "Safari", "Hestia", "Terminal", "Lab"]
    }

    static func locations() -> Bool {
        let apps = catalog()
        let safari = apps.first { $0.name == "Safari" }
        let lab = apps.first { $0.name == "Lab" }
        let terminal = apps.first { $0.name == "Terminal" }
        return safari?.location == .system
            && lab?.location == .home
            && terminal?.location == .computer
    }

    static func search() -> Bool {
        let apps = catalog()
        let byName = ApplicationCatalog.matching(apps, query: "safari")
        let byID = ApplicationCatalog.matching(apps, query: "iWork")
        return byName.map(\.name) == ["Safari"] && byID.map(\.name) == ["Pages"]
    }

    static func emptySearch() -> Bool {
        ApplicationCatalog.matching(catalog(), query: "  ").count == 5
    }

    static func uncapsApplicationFolders() -> Bool {
        let utilities = URL(fileURLWithPath: "/Applications/Utilities", isDirectory: true)
        let nested = URL(fileURLWithPath: "/Applications/Utilities/Extra", isDirectory: true)
        return ApplicationCatalog.shouldListEveryChild(of: URL(fileURLWithPath: "/Applications"), home: home)
            && ApplicationCatalog.shouldListEveryChild(of: utilities, home: home)
            && !ApplicationCatalog.shouldListEveryChild(of: nested, home: home)
            && ApplicationCatalog.isSearchRoot(URL(fileURLWithPath: "/System/Applications"), home: home)
    }

    static func measuresTinyBundle() async -> Bool {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("hestia-app-test-\(UUID().uuidString)", isDirectory: true)
        let app = root.appendingPathComponent("Fake.app", isDirectory: true)
        let contents = app.appendingPathComponent("Contents", isDirectory: true)
        let resources = contents.appendingPathComponent("Resources", isDirectory: true)
        do {
            try fm.createDirectory(at: resources, withIntermediateDirectories: true)
            let plist = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0">
            <dict>
              <key>CFBundleName</key><string>Fake</string>
              <key>CFBundleIdentifier</key><string>app.hestia.Fake</string>
              <key>CFBundleShortVersionString</key><string>1.0</string>
            </dict>
            </plist>
            """
            try Data(plist.utf8).write(to: contents.appendingPathComponent("Info.plist"))
            let blob = Data(repeating: 0x61, count: 120_000)
            try blob.write(to: resources.appendingPathComponent("blob.bin"))
            let draft = try await DirectoryWalk.measureBundle(url: app)
            let meta = AppBundleMetadata.read(at: app)
            try? fm.removeItem(at: root)
            return draft.size >= 120_000
                && meta.name == "Fake"
                && meta.bundleIdentifier == "app.hestia.Fake"
                && meta.version == "1.0"
        } catch {
            try? fm.removeItem(at: root)
            fputs("measuresTinyBundle error: \(error)\n", stderr)
            return false
        }
    }

    static func catalog() -> [InstalledApp] {
        let root = fixture()
        return ApplicationCatalog.apps(
            childrenOf: childrenOf(root),
            metadataAt: metadata,
            home: home
        )
    }

    static func metadata(_ url: URL) -> AppBundleMetadata {
        switch url.lastPathComponent {
        case "Pages.app":
            return AppBundleMetadata(
                name: "Pages",
                version: "14.1",
                bundleIdentifier: "com.apple.iWork.Pages"
            )
        case "Safari.app":
            return AppBundleMetadata(
                name: "Safari",
                version: "26.0",
                bundleIdentifier: "com.apple.Safari"
            )
        default:
            return AppBundleMetadata(name: nil, version: nil, bundleIdentifier: nil)
        }
    }

    static func fixture() -> FileNode {
        let helper = file("Helper.app", "/Applications/Pages.app/Contents/Helpers/Helper.app", 1_000_000, .file)
        let pages = file("Pages.app", "/Applications/Pages.app", 2_000_000_000, .file, [helper])
        let hestia = file("Hestia.app", "/Applications/Hestia.app", 40_000_000, .file)
        let terminal = file("Terminal.app", "/Applications/Utilities/Terminal.app", 20_000_000, .file)
        let utilities = file("Utilities", "/Applications/Utilities", 20_000_000, .folder, [terminal])
        let applications = file("Applications", "/Applications", 2_060_000_000, .folder, [pages, hestia, utilities])
        let safari = file("Safari.app", "/System/Applications/Safari.app", 180_000_000, .file)
        let systemApps = file("Applications", "/System/Applications", 180_000_000, .folder, [safari])
        let system = file("System", "/System", 22_000_000_000, .folder, [systemApps])
        let lab = file("Lab.app", "/Users/test-home/Applications/Lab.app", 8_000_000, .file)
        let homeApps = file("Applications", "/Users/test-home/Applications", 8_000_000, .folder, [lab])
        let user = file("test-home", "/Users/test-home", 8_000_000, .folder, [homeApps])
        return file("Macintosh HD", "/", 412_000_000_000, .volume, [applications, system, user])
    }

    static func file(
        _ name: String,
        _ path: String,
        _ size: Int64,
        _ kind: NodeKind,
        _ children: [FileNode] = []
    ) -> FileNode {
        FileNode(
            url: URL(fileURLWithPath: path),
            name: name,
            size: size,
            logicalSize: size,
            usesPhysicalSize: true,
            kind: kind,
            capacity: kind == .volume ? 512_000_000_000 : nil,
            available: nil,
            isInternal: true,
            isReadable: true,
            isRollup: false,
            children: children
        )
    }

    static func lookup(_ url: URL, in node: FileNode) -> FileNode? {
        if ApplicationCatalog.normalizedPath(node.url) == ApplicationCatalog.normalizedPath(url) {
            return node
        }
        for child in node.children {
            if let hit = lookup(url, in: child) { return hit }
        }
        return nil
    }

    static func childrenOf(_ root: FileNode) -> (URL) -> [FileNode] {
        { url in lookup(url, in: root)?.children ?? [] }
    }
}
