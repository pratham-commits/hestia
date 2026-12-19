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
        failed += check("search matches version", searchVersion())
        failed += check("search matches path", searchPath())
        failed += check("search with no hits is empty", searchMiss())
        failed += check("search matches skipped letters", searchSkippedLetters())
        failed += check("search matches a one-letter typo", searchTypo())
        failed += check("search does not fuzzy-match unrelated apps", searchFuzzyMiss())
        failed += check("skips a non-app file", skipsNonApp())
        failed += check("does not walk a second nested folder", skipsDeepNest())
        failed += check("duplicate path is listed once", skipsDuplicate())
        failed += check("empty Applications folders yield no apps", emptyCatalog())
        failed += check("meta line names id version and folder", metaLine())
        failed += check("folder() classifies the three roots", folderClassification())
        failed += check("isApplicationBundle is case insensitive", appBundleExtension())
        failed += check("scale many apps stay sorted", scaleManyApps())
        failed += check("plist display name wins over file name", displayNameWins())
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

    static func searchVersion() -> Bool {
        ApplicationCatalog.matching(catalog(), query: "14.1").map(\.name) == ["Pages"]
    }

    static func searchPath() -> Bool {
        ApplicationCatalog.matching(catalog(), query: "System/Applications").map(\.name) == ["Safari"]
    }

    static func searchMiss() -> Bool {
        ApplicationCatalog.matching(catalog(), query: "zzzz-not-an-app").isEmpty
    }

    static func searchSkippedLetters() -> Bool {
        ApplicationCatalog.matching(catalog(), query: "sfri").map(\.name) == ["Safari"]
    }

    static func searchTypo() -> Bool {
        ApplicationCatalog.matching(catalog(), query: "Safair").map(\.name) == ["Safari"]
    }

    static func searchFuzzyMiss() -> Bool {
        ApplicationCatalog.matching(catalog(), query: "chrme").isEmpty
            && ApplicationCatalog.matching(catalog(), query: "cae").isEmpty
    }

    static func skipsNonApp() -> Bool {
        let readme = file("README.txt", "/Applications/README.txt", 80, .file)
        let apps = file("Applications", "/Applications", 80, .folder, [readme])
        let root = file("Macintosh HD", "/", 80, .volume, [apps])
        return ApplicationCatalog.apps(childrenOf: childrenOf(root), metadataAt: metadata, home: home).isEmpty
    }

    static func skipsDeepNest() -> Bool {
        let deep = file("Deep.app", "/Applications/Utilities/Extra/Deep.app", 5_000_000, .file)
        let extra = file("Extra", "/Applications/Utilities/Extra", 5_000_000, .folder, [deep])
        let terminal = file("Terminal.app", "/Applications/Utilities/Terminal.app", 20_000_000, .file)
        let utilities = file("Utilities", "/Applications/Utilities", 25_000_000, .folder, [terminal, extra])
        let applications = file("Applications", "/Applications", 25_000_000, .folder, [utilities])
        let root = file("Macintosh HD", "/", 25_000_000, .volume, [applications])
        let names = ApplicationCatalog.apps(
            childrenOf: childrenOf(root),
            metadataAt: metadata,
            home: home
        ).map(\.name)
        return names == ["Terminal"] && !names.contains("Deep")
    }

    static func skipsDuplicate() -> Bool {
        let pages = file("Pages.app", "/Applications/Pages.app", 2_000_000_000, .file)
        let applications = file("Applications", "/Applications", 2_000_000_000, .folder, [pages, pages])
        let root = file("Macintosh HD", "/", 2_000_000_000, .volume, [applications])
        let apps = ApplicationCatalog.apps(
            childrenOf: childrenOf(root),
            metadataAt: metadata,
            home: home
        )
        return apps.count == 1 && apps[0].name == "Pages"
    }

    static func emptyCatalog() -> Bool {
        let applications = file("Applications", "/Applications", 0, .folder)
        let root = file("Macintosh HD", "/", 0, .volume, [applications])
        return ApplicationCatalog.apps(
            childrenOf: childrenOf(root),
            metadataAt: metadata,
            home: home
        ).isEmpty
    }

    static func metaLine() -> Bool {
        guard let pages = catalog().first(where: { $0.name == "Pages" }) else { return false }
        return pages.metaLine(home: home) == "com.apple.iWork.Pages · 14.1 · /Applications"
    }

    static func folderClassification() -> Bool {
        ApplicationCatalog.folder(containing: URL(fileURLWithPath: "/Applications/Pages.app"), home: home) == .computer
            && ApplicationCatalog.folder(
                containing: home.appendingPathComponent("Applications/Lab.app"),
                home: home
            ) == .home
            && ApplicationCatalog.folder(
                containing: URL(fileURLWithPath: "/System/Applications/Safari.app"),
                home: home
            ) == .system
            && ApplicationCatalog.folder(containing: URL(fileURLWithPath: "/tmp/Fake.app"), home: home) == nil
    }

    static func appBundleExtension() -> Bool {
        ApplicationCatalog.isApplicationBundle(URL(fileURLWithPath: "/tmp/Lab.APP"))
            && !ApplicationCatalog.isApplicationBundle(URL(fileURLWithPath: "/tmp/Lab.txt"))
    }

    static func scaleManyApps() -> Bool {
        let nodes = (0..<120).map { i in
            file(
                String(format: "App%03d.app", i),
                "/Applications/" + String(format: "App%03d.app", i),
                Int64(1_000 + i),
                .file
            )
        }
        let applications = file("Applications", "/Applications", 200_000, .folder, nodes)
        let root = file("Macintosh HD", "/", 200_000, .volume, [applications])
        let apps = ApplicationCatalog.apps(
            childrenOf: childrenOf(root),
            metadataAt: { _ in AppBundleMetadata(name: nil, version: nil, bundleIdentifier: nil) },
            home: home
        )
        return apps.count == 120
            && apps.first?.name == "App119"
            && apps.last?.name == "App000"
    }

    static func displayNameWins() -> Bool {
        let fake = file("Fake.app", "/Applications/Fake.app", 8_000, .file)
        let applications = file("Applications", "/Applications", 8_000, .folder, [fake])
        let root = file("Macintosh HD", "/", 8_000, .volume, [applications])
        let apps = ApplicationCatalog.apps(
            childrenOf: childrenOf(root),
            metadataAt: { _ in
                AppBundleMetadata(
                    name: "Shown Name",
                    version: "2.0",
                    bundleIdentifier: "app.hestia.Fake"
                )
            },
            home: home
        )
        return apps.first?.name == "Shown Name"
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
