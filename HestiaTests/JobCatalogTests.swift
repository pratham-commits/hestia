// Command-line checks for leftover, large-file, developer-junk, Homebrew,
// and plugin catalogs. Run with scripts/test-jobs.sh.

internal import Foundation

@main
enum JobCatalogTests {
    static let home = URL(fileURLWithPath: "/Users/test-home", isDirectory: true)

    static func main() {
        var failed = 0
        failed += check("bundle ID folder is a leftover", leftoverBundleIDFolder())
        failed += check("plist suffix is a leftover", leftoverPlist())
        failed += check("display-name folder is not a leftover", leftoverSkipsDisplayName())
        failed += check("installed bundle ID is not a leftover", leftoverSkipsInstalled())
        failed += check("Apple bundle ID is not a leftover", leftoverSkipsApple())
        failed += check("Apple group container is not a leftover", leftoverSkipsAppleGroup())
        failed += check("Apple team-prefixed container is not a leftover", leftoverSkipsAppleTeam())
        failed += check("groups.com.apple is not a leftover", leftoverSkipsGroupsApple())
        failed += check("group prefix of an installed app is not a leftover", leftoverSkipsInstalledGroup())
        failed += check("group prefix of a gone app is a leftover", leftoverGoneGroup())
        failed += check("Preferences.app is not a bundle ID", leftoverSkipsPreferencesApp())
        failed += check("notion.id looks like a bundle ID", leftoverAllowsNotionID())
        failed += check("com.foo.app looks like a bundle ID", leftoverAllowsThreePartApp())
        failed += check("ByHost UUID is a known path", leftoverByHost())
        failed += check("team-prefixed container is a known path", leftoverTeamPrefix())
        failed += check("LaunchAgent Label is a leftover", leftoverLaunchAgent())
        failed += check("leftover why-line names the rule", leftoverWhy())
        failed += check("lab leftover folder is a search root", leftoverLabRoot())
        failed += check("large files keep 100 MB and drop smaller", largeFilesFloor())
        failed += check("large files skip Documents", largeFilesSkipDocuments())
        failed += check("developer junk matches node_modules", developerJunkNamed())
        failed += check("developer junk skips a source folder", developerJunkSkipsSource())
        failed += check("brew list parses tokens", brewTokens())
        failed += check("brew rejects a shell-y name", brewRejectsUnsafe())
        failed += check("plugin LaunchAgent uses Label", pluginLaunchAgent())
        failed += check("plugin skips Apple IDs", pluginSkipsApple())
        if failed == 0 {
            fputs("job catalog tests passed\n", stdout)
            exit(0)
        } else {
            fputs("job catalog tests failed: \(failed)\n", stderr)
            exit(1)
        }
    }

    static func check(_ name: String, _ ok: Bool) -> Int {
        fputs((ok ? "ok  " : "FAIL  ") + name + "\n", ok ? stdout : stderr)
        return ok ? 0 : 1
    }

    static func leftoverBundleIDFolder() -> Bool {
        let support = library("Application Support")
        let node = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [node]),
            installedIDs: [],
            home: home
        )
        return groups.map(\.bundleID) == ["com.gone.app"]
            && groups.first?.hits.first?.rule == .bundleIDEqualsName
    }

    static func leftoverPlist() -> Bool {
        let prefs = library("Preferences")
        let node = leaf(
            "com.gone.app.plist",
            prefs.appendingPathComponent("com.gone.app.plist"),
            120,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(prefs, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
    }

    static func leftoverSkipsDisplayName() -> Bool {
        let support = library("Application Support")
        let node = leaf("discord", support.appendingPathComponent("discord"), 12_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsInstalled() -> Bool {
        let support = library("Application Support")
        let node = leaf("com.still.app", support.appendingPathComponent("com.still.app"), 4_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [node]),
            installedIDs: ["com.still.app"],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsApple() -> Bool {
        let prefs = library("Preferences")
        let node = leaf(
            "com.apple.Safari.plist",
            prefs.appendingPathComponent("com.apple.Safari.plist"),
            80,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(prefs, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsAppleGroup() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "group.com.apple.screencapture",
            containers.appendingPathComponent("group.com.apple.screencapture"),
            2_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsAppleTeam() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "74J34U3R6X.com.apple.iWork",
            containers.appendingPathComponent("74J34U3R6X.com.apple.iWork"),
            9_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsGroupsApple() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "groups.com.apple.podcasts",
            containers.appendingPathComponent("groups.com.apple.podcasts"),
            800,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverSkipsInstalledGroup() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "group.net.whatsapp.WhatsApp.shared",
            containers.appendingPathComponent("group.net.whatsapp.WhatsApp.shared"),
            6_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: ["net.whatsapp.WhatsApp"],
            home: home
        )
        return groups.isEmpty
    }

    static func leftoverGoneGroup() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "group.com.gone.app",
            containers.appendingPathComponent("group.com.gone.app"),
            3_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.bundleID == "com.gone.app"
    }

    static func leftoverSkipsPreferencesApp() -> Bool {
        !LeftoverCatalog.looksLikeBundleID("Preferences.app")
    }

    static func leftoverAllowsNotionID() -> Bool {
        LeftoverCatalog.looksLikeBundleID("notion.id")
    }

    static func leftoverAllowsThreePartApp() -> Bool {
        LeftoverCatalog.looksLikeBundleID("com.foo.app")
    }

    static func leftoverByHost() -> Bool {
        let byHost = library("Preferences").appendingPathComponent("ByHost", isDirectory: true)
        let node = leaf(
            "com.gone.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist",
            byHost.appendingPathComponent("com.gone.app.A1B2C3D4-E5F6-7890-ABCD-EF1234567890.plist"),
            40,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(byHost, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
            && groups.first?.hits.first?.rule == .knownPath
    }

    static func leftoverTeamPrefix() -> Bool {
        let containers = library("Group Containers")
        let node = leaf(
            "ABCD1234XY.com.gone.app",
            containers.appendingPathComponent("ABCD1234XY.com.gone.app"),
            2_000,
            .folder
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(containers, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
            && groups.first?.hits.first?.rule == .knownPath
    }

    static func leftoverLaunchAgent() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "helper.plist",
            agents.appendingPathComponent("helper.plist"),
            80,
            .file
        )
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in "com.gone.app" },
            home: home
        )
        return groups.first?.hits.first?.bundleID == "com.gone.app"
            && groups.first?.hits.first?.rule == .knownPath
    }

    static func leftoverLabRoot() -> Bool {
        let lab = URL(fileURLWithPath: "/tmp/hestia-trash-lab", isDirectory: true)
        let support = lab.appendingPathComponent("Library/Application Support", isDirectory: true)
        return LeftoverCatalog.searchRoots(home: home, lab: lab).contains {
            ApplicationCatalog.normalizedPath($0.url) == ApplicationCatalog.normalizedPath(support)
        }
    }

    static func leftoverWhy() -> Bool {
        let support = library("Application Support")
        let node = leaf("com.gone.app", support.appendingPathComponent("com.gone.app"), 9_000, .folder)
        let groups = LeftoverCatalog.groups(
            childrenOf: kids(support, [node]),
            installedIDs: [],
            home: home
        )
        return groups.first?.hits.first?.whyLine
            == "bundle ID equals this folder or file name · app not installed"
    }

    static func largeFilesFloor() -> Bool {
        let downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        let big = leaf("clip.mov", downloads.appendingPathComponent("clip.mov"), 150_000_000, .file)
        let small = leaf("note.txt", downloads.appendingPathComponent("note.txt"), 12_000, .file)
        let files = LargeFileCatalog.files(
            roots: [downloads],
            childrenOf: { _ in [big, small] },
            home: home
        )
        return files.map(\.url.lastPathComponent) == ["clip.mov"]
            && LargeFileCatalog.sizeFloor == 100_000_000
    }

    static func largeFilesSkipDocuments() -> Bool {
        let documents = home.appendingPathComponent("Documents", isDirectory: true)
        let big = leaf("film.mov", documents.appendingPathComponent("film.mov"), 400_000_000, .file)
        let files = LargeFileCatalog.files(
            roots: [documents],
            childrenOf: { _ in [big] },
            home: home
        )
        return files.isEmpty
    }

    static func developerJunkNamed() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let junk = leaf("node_modules", lab.appendingPathComponent("node_modules"), 80_000_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [junk]),
            sizeOf: { _ in 80_000_000 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return hits.count == 1 && hits[0].rule == .namedFolder
    }

    static func developerJunkSkipsSource() -> Bool {
        let lab = home.appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
        let src = leaf("Sources", lab.appendingPathComponent("Sources"), 40_000, .folder)
        let hits = DeveloperJunkCatalog.hits(
            childrenOf: kids(lab, [src]),
            sizeOf: { _ in 40_000 },
            exists: { _ in false },
            home: home,
            lab: lab
        )
        return hits.isEmpty
    }

    static func brewTokens() -> Bool {
        let packages = HomebrewCatalog.packages(
            formulae: HomebrewCatalog.tokens(from: "node\nwget\n"),
            casks: ["ngrok"]
        )
        return packages.map(\.name) == ["node", "wget", "ngrok"]
    }

    static func brewRejectsUnsafe() -> Bool {
        HomebrewCatalog.packages(formulae: ["node; rm -rf /"], casks: []).isEmpty
            && !ExternalCommand.isSafePackageName("--zap")
    }

    static func pluginLaunchAgent() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "com.gone.app.plist",
            agents.appendingPathComponent("com.gone.app.plist"),
            80,
            .file
        )
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in "com.gone.app" },
            home: home
        )
        return items.first?.identifier == "com.gone.app"
            && items.first?.whyLine.contains("Label equals bundle ID") == true
    }

    static func pluginSkipsApple() -> Bool {
        let agents = library("LaunchAgents")
        let node = leaf(
            "com.apple.example.plist",
            agents.appendingPathComponent("com.apple.example.plist"),
            80,
            .file
        )
        let items = PluginCatalog.items(
            childrenOf: kids(agents, [node]),
            installedIDs: [],
            launchLabel: { _ in "com.apple.example" },
            home: home
        )
        return items.isEmpty
    }

    static func kids(_ folder: URL, _ nodes: [FileNode]) -> (URL) -> [FileNode] {
        { url in
            ApplicationCatalog.normalizedPath(url) == ApplicationCatalog.normalizedPath(folder)
                ? nodes
                : []
        }
    }

    static func library(_ name: String) -> URL {
        home.appendingPathComponent("Library/\(name)", isDirectory: true)
    }

    static func leaf(_ name: String, _ url: URL, _ size: Int64, _ kind: NodeKind) -> FileNode {
        FileNode(
            url: url,
            name: name,
            size: size,
            logicalSize: size,
            usesPhysicalSize: true,
            kind: kind,
            capacity: nil,
            available: nil,
            isInternal: false,
            isReadable: true,
            isRollup: false,
            children: []
        )
    }
}
