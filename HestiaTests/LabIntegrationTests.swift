// On-disk catalog and Trash checks against throwaway lab folders only.
// Run with scripts/test-lab.sh.

internal import Foundation

@main
enum LabIntegrationTests {
    static func main() {
        var failed = 0
        failed += check("leftover catalog sees labgone and not keep-me", leftoverLabTree())
        failed += check("leftover why-lines name the bundle ID", leftoverLabWhy())
        failed += check("leftover lab skips json names and hidden folders", leftoverLabSkipsNoise())
        failed += check("leftover trash moves only labgone", leftoverTrashLabOnly())
        failed += check("developer junk sees lab folders and not Sources", developerJunkLabTree())
        failed += check("developer junk trash leaves keep-me", developerJunkTrashLabOnly())
        failed += check("plugin catalog sees the lab LaunchAgent", pluginLabTree())
        failed += check("plugin trash moves only the lab plist", pluginTrashLabOnly())
        failed += check("plugin catalog sees lab login item and system extension", pluginLabLoginAndExtension())
        failed += check("large files on a small lab stay empty", largeFilesSmallLab())
        failed += check("scale leftover folders on disk", leftoverScaleOnDisk())
        failed += check("scale named junk folders on disk", developerJunkScaleOnDisk())
        failed += check("developer junk on-disk rows have sizes", developerJunkOnDiskHasSizes())
        failed += check("Documents under the fake home never go to Trash", documentsStay())
        failed += check("unreadable lab folder is listed as skipped", skippedUnreadableLabFolder())
        failed += check("chmod 000 lab folder is a permission skip", skippedPermissionLabFolder())
        failed += check("listImmediate of a lab tree is cheaper than remeasure", labListImmediateBeatsRemeasure())
        failed += check("leftover lab cookies and plugins are hits", leftoverLabNewPaths())
        failed += check("leftover lab installer pkg is a hit", leftoverLabInstallerPkg())
        failed += check("uninstall lab hits match the installed app ID", uninstallLabHits())
        failed += check("uninstall lab skips a display-name folder", uninstallLabSkipsDisplayName())
        failed += check("uninstall lab trash leaves keep-me and an unchecked leftover", uninstallLabTrashLeavesUnchecked())
        if failed == 0 {
            fputs("lab integration tests passed\n", stdout)
            exit(0)
        } else {
            fputs("lab integration tests failed: \(failed)\n", stderr)
            exit(1)
        }
    }

    static func check(_ name: String, _ ok: Bool) -> Int {
        fputs((ok ? "ok  " : "FAIL  ") + name + "\n", ok ? stdout : stderr)
        return ok ? 0 : 1
    }

    static func leftoverLabTree() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let groups = leftoverGroups(lab)
            let ids = Set(groups.map(\.bundleID))
            let paths = Set(groups.flatMap(\.hits).map(\.url.lastPathComponent))
            return ids.contains("app.hestia.labgone")
                && ids.contains("app.hestia.labagent")
                && paths.contains("app.hestia.labgone")
                && paths.contains("app.hestia.labgone.plist")
                && !paths.contains("keep-me.txt")
        } catch {
            fputs("leftoverLabTree error: \(error)\n", stderr)
            return false
        }
    }

    static func leftoverLabWhy() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let groups = leftoverGroups(lab)
            let byID = Dictionary(uniqueKeysWithValues: groups.map { ($0.bundleID, $0) })
            let gone = byID["app.hestia.labgone"]?.hits.contains {
                $0.whyLine == "Name equals bundle ID app.hestia.labgone · app not installed"
            }
            let agent = byID["app.hestia.labagent"]?.hits.contains {
                $0.whyLine == "Name equals bundle ID app.hestia.labagent · app not installed"
            }
            return gone == true && agent == true
        } catch {
            fputs("leftoverLabWhy error: \(error)\n", stderr)
            return false
        }
    }

    static func leftoverLabSkipsNoise() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let names = Set(leftoverGroups(lab).flatMap(\.hits).map(\.url.lastPathComponent))
            return !names.contains("com.fake.json")
                && !names.contains(".app.hestia.hidden")
                && names.contains("app.hestia.labgone")
        } catch {
            fputs("leftoverLabSkipsNoise error: \(error)\n", stderr)
            return false
        }
    }

    static func leftoverTrashLabOnly() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let hits = leftoverGroups(lab).flatMap(\.hits)
            let urls = hits.map(\.url)
            guard !urls.isEmpty else { return false }
            guard urls.allSatisfy({ lab.isInsideFixture($0) }) else { return false }
            let keep = lab.lab.appendingPathComponent("keep-me.txt")
            let json = lab.lab.appendingPathComponent("Library/Application Support/com.fake.json")
            let moved = try DeletionService.trash(urls, home: lab.home)
            let gone = urls.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) }
            let kept = FileManager.default.fileExists(atPath: keep.path)
            let jsonKept = FileManager.default.fileExists(atPath: json.path)
            return gone && kept && jsonKept && moved.count == urls.count
        } catch {
            fputs("leftoverTrashLabOnly error: \(error)\n", stderr)
            return false
        }
    }

    static func developerJunkLabTree() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let hits = DeveloperJunkCatalog.hits(
                childrenOf: lab.childrenOf(),
                sizeOf: { _ in 0 },
                exists: { FileManager.default.fileExists(atPath: $0.path) },
                home: lab.home,
                lab: lab.lab
            )
            let names = Set(hits.map(\.url.lastPathComponent))
            return names.contains("node_modules")
                && names.contains(".venv")
                && !names.contains("Sources")
                && hits.allSatisfy { lab.isInsideFixture($0.url) }
        } catch {
            fputs("developerJunkLabTree error: \(error)\n", stderr)
            return false
        }
    }

    static func developerJunkTrashLabOnly() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let hits = DeveloperJunkCatalog.hits(
                childrenOf: lab.childrenOf(),
                sizeOf: { _ in 0 },
                exists: { FileManager.default.fileExists(atPath: $0.path) },
                home: lab.home,
                lab: lab.lab
            )
            let urls = hits.map(\.url)
            guard !urls.isEmpty, urls.allSatisfy({ lab.isInsideFixture($0) }) else { return false }
            let keep = lab.lab.appendingPathComponent("keep-me.txt")
            let sources = lab.home.appendingPathComponent("prods/sample/Sources/main.swift")
            _ = try DeletionService.trash(urls, home: lab.home)
            return urls.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) }
                && FileManager.default.fileExists(atPath: keep.path)
                && FileManager.default.fileExists(atPath: sources.path)
        } catch {
            fputs("developerJunkTrashLabOnly error: \(error)\n", stderr)
            return false
        }
    }

    static func pluginLabTree() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let items = PluginCatalog.items(
                childrenOf: lab.childrenOf(),
                installedIDs: [],
                home: lab.home,
                lab: lab.lab
            )
            return items.contains { $0.identifier == "app.hestia.labagent" }
                && items.allSatisfy { lab.isInsideFixture($0.url) }
        } catch {
            fputs("pluginLabTree error: \(error)\n", stderr)
            return false
        }
    }

    static func pluginTrashLabOnly() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let items = PluginCatalog.items(
                childrenOf: lab.childrenOf(),
                installedIDs: [],
                home: lab.home,
                lab: lab.lab
            )
            let urls = items.map(\.url)
            guard !urls.isEmpty, urls.allSatisfy({ lab.isInsideFixture($0) }) else { return false }
            let keep = lab.lab.appendingPathComponent("keep-me.txt")
            _ = try DeletionService.trash(urls, home: lab.home)
            return urls.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) }
                && FileManager.default.fileExists(atPath: keep.path)
        } catch {
            fputs("pluginTrashLabOnly error: \(error)\n", stderr)
            return false
        }
    }

    static func pluginLabLoginAndExtension() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let items = PluginCatalog.items(
                childrenOf: lab.childrenOf(),
                installedIDs: [],
                home: lab.home,
                lab: lab.lab
            )
            let login = items.first { $0.kind == .loginItem }
            let ext = items.first { $0.kind == .systemExtension }
            return login?.identifier == "app.hestia.lablogin"
                && login?.whyLine == "Login item · app is not installed"
                && (login?.size ?? 0) > 0
                && ext?.identifier == "app.hestia.labext"
                && ext?.whyLine == "System extension · app is not installed"
                && (ext?.size ?? 0) > 0
                && items.allSatisfy { lab.isInsideFixture($0.url) }
        } catch {
            fputs("pluginLabLoginAndExtension error: \(error)\n", stderr)
            return false
        }
    }

    static func largeFilesSmallLab() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let files = LargeFileCatalog.filesOnDisk(roots: [lab.lab], home: lab.home)
            return files.isEmpty
        } catch {
            fputs("largeFilesSmallLab error: \(error)\n", stderr)
            return false
        }
    }

    static func leftoverScaleOnDisk() -> Bool {
        do {
            let lab = try LabFixture.make()
            defer { lab.remove() }
            let support = lab.lab.appendingPathComponent("Library/Application Support", isDirectory: true)
            for i in 0..<40 {
                let name = String(format: "app.hestia.scale%02d", i)
                try lab.write("x", to: support.appendingPathComponent("\(name)/notes.txt"))
            }
            let groups = LeftoverCatalog.groups(
                childrenOf: lab.childrenOf(),
                installedIDs: [],
                home: lab.home,
                lab: lab.lab
            )
            return groups.count == 40
        } catch {
            fputs("leftoverScaleOnDisk error: \(error)\n", stderr)
            return false
        }
    }

    static func developerJunkScaleOnDisk() -> Bool {
        do {
            let lab = try LabFixture.make()
            defer { lab.remove() }
            for i in 0..<30 {
                try lab.write(
                    "module.exports=1\n",
                    to: lab.lab.appendingPathComponent("proj-\(i)/node_modules/x.js")
                )
            }
            let hits = DeveloperJunkCatalog.hitsOnDisk(
                home: lab.home,
                lab: lab.lab
            )
            return hits.count == 30
                && hits.allSatisfy { $0.url.lastPathComponent == "node_modules" }
                && hits.allSatisfy { $0.size > 0 }
        } catch {
            fputs("developerJunkScaleOnDisk error: \(error)\n", stderr)
            return false
        }
    }

    static func developerJunkOnDiskHasSizes() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let hits = DeveloperJunkCatalog.hitsOnDisk(home: lab.home, lab: lab.lab)
            let names = Set(hits.map(\.url.lastPathComponent))
            return names.contains("node_modules")
                && names.contains(".venv")
                && hits.allSatisfy { $0.size > 0 }
                && hits == hits.sorted { lhs, rhs in
                    if lhs.size != rhs.size { return lhs.size > rhs.size }
                    return lhs.url.path < rhs.url.path
                }
        } catch {
            fputs("developerJunkOnDiskHasSizes error: \(error)\n", stderr)
            return false
        }
    }

    static func documentsStay() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let secret = lab.home.appendingPathComponent("Documents/secret.txt")
            var moved = 0
            do {
                _ = try DeletionService.trash(
                    [secret],
                    home: lab.home,
                    fileExists: { _ in true },
                    moveToTrash: { _ in moved += 1 }
                )
                return false
            } catch DeletionRefusal.protected {
                return moved == 0 && FileManager.default.fileExists(atPath: secret.path)
            }
        } catch {
            fputs("documentsStay error: \(error)\n", stderr)
            return false
        }
    }

    static func leftoverLabNewPaths() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let names = Set(leftoverGroups(lab).flatMap(\.hits).map(\.url.lastPathComponent))
            let why = leftoverGroups(lab).flatMap(\.hits).contains {
                $0.url.lastPathComponent == "app.hestia.labgone.binarycookies"
                    && $0.whyLine == "Name equals bundle ID app.hestia.labgone · app not installed"
            }
            return names.contains("app.hestia.labgone.binarycookies")
                && names.contains("app.hestia.labgone.plugin")
                && names.contains("app.hestia.labgone")
                && why
        } catch {
            fputs("leftoverLabNewPaths error: \(error)\n", stderr)
            return false
        }
    }

    static func leftoverLabInstallerPkg() -> Bool {
        do {
            let lab = try seededLab()
            defer { lab.remove() }
            let hits = leftoverGroups(lab).flatMap(\.hits)
            return hits.contains {
                $0.url.lastPathComponent == "app.hestia.labgone.pkg"
                    && $0.whyLine == "Installer package for app.hestia.labgone · app not installed"
            }
                && hits.contains {
                    $0.url.lastPathComponent == "app.hestia.labgone.plist"
                        && $0.url.path.contains("var/db/receipts")
                        && $0.whyLine == "Installer receipt for app.hestia.labgone · app not installed"
                }
        } catch {
            fputs("leftoverLabInstallerPkg error: \(error)\n", stderr)
            return false
        }
    }

    static func uninstallLabHits() -> Bool {
        do {
            let lab = try seededUninstallLab()
            defer { lab.remove() }
            let hits = LeftoverCatalog.hits(
                matchingBundleID: "app.hestia.labstay",
                childrenOf: lab.childrenOf(),
                home: lab.home,
                lab: lab.lab
            )
            let names = Set(hits.map(\.url.lastPathComponent))
            return names.contains("app.hestia.labstay")
                && names.contains("app.hestia.labstay.plist")
                && !names.contains("LabStay")
                && !names.contains("keep-me.txt")
                && hits.allSatisfy { lab.isInsideFixture($0.url) }
                && hits.allSatisfy {
                    $0.uninstallWhyLine.contains("leftover of this app")
                }
        } catch {
            fputs("uninstallLabHits error: \(error)\n", stderr)
            return false
        }
    }

    static func uninstallLabSkipsDisplayName() -> Bool {
        do {
            let lab = try seededUninstallLab()
            defer { lab.remove() }
            let hits = LeftoverCatalog.hits(
                matchingBundleID: "app.hestia.labstay",
                childrenOf: lab.childrenOf(),
                home: lab.home,
                lab: lab.lab
            )
            return !hits.contains { $0.url.lastPathComponent == "LabStay" }
        } catch {
            fputs("uninstallLabSkipsDisplayName error: \(error)\n", stderr)
            return false
        }
    }

    /// Trash the app and one leftover. The unchecked leftover and keep-me stay.
    static func uninstallLabTrashLeavesUnchecked() -> Bool {
        do {
            let lab = try seededUninstallLab()
            defer { lab.remove() }
            let app = lab.lab.appendingPathComponent("LabStay.app")
            let hits = LeftoverCatalog.hits(
                matchingBundleID: "app.hestia.labstay",
                childrenOf: lab.childrenOf(),
                home: lab.home,
                lab: lab.lab
            )
            guard let checked = hits.first(where: {
                $0.url.lastPathComponent == "app.hestia.labstay"
            }) else { return false }
            guard let unchecked = hits.first(where: {
                $0.url.lastPathComponent == "app.hestia.labstay.plist"
            }) else { return false }
            let keep = lab.lab.appendingPathComponent("keep-me.txt")
            let named = lab.lab.appendingPathComponent("Library/Application Support/LabStay")
            let urls = [app, checked.url]
            guard urls.allSatisfy({ lab.isInsideFixture($0) }) else { return false }
            _ = try DeletionService.trash(urls, home: lab.home)
            return !FileManager.default.fileExists(atPath: app.path)
                && !FileManager.default.fileExists(atPath: checked.url.path)
                && FileManager.default.fileExists(atPath: unchecked.url.path)
                && FileManager.default.fileExists(atPath: keep.path)
                && FileManager.default.fileExists(atPath: named.path)
        } catch {
            fputs("uninstallLabTrashLeavesUnchecked error: \(error)\n", stderr)
            return false
        }
    }

    /// App bundle plus strict leftovers and a display-name decoy. Lab only.
    static func seededUninstallLab() throws -> LabFixture {
        let lab = try LabFixture.make()
        try lab.write("keep", to: lab.lab.appendingPathComponent("keep-me.txt"))
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
          <key>CFBundleIdentifier</key>
          <string>app.hestia.labstay</string>
          <key>CFBundleName</key>
          <string>LabStay</string>
        </dict>
        </plist>
        """
        try lab.write(
            plist,
            to: lab.lab.appendingPathComponent("LabStay.app/Contents/Info.plist")
        )
        try lab.write(
            "notes",
            to: lab.lab.appendingPathComponent(
                "Library/Application Support/app.hestia.labstay/notes.txt"
            )
        )
        try lab.write(
            "plist",
            to: lab.lab.appendingPathComponent("Library/Preferences/app.hestia.labstay.plist")
        )
        try lab.directory(
            lab.lab.appendingPathComponent("Library/Application Support/LabStay")
        )
        return lab
    }

    static func leftoverGroups(_ lab: LabFixture) -> [LeftoverGroup] {
        LeftoverCatalog.groups(
            childrenOf: lab.childrenOf(),
            installedIDs: [],
            home: lab.home,
            lab: lab.lab
        )
    }

    static func seededLab() throws -> LabFixture {
        let lab = try LabFixture.make()
        try lab.write("keep", to: lab.lab.appendingPathComponent("keep-me.txt"))
        try lab.write(
            "notes",
            to: lab.lab.appendingPathComponent("Library/Application Support/app.hestia.labgone/notes.txt")
        )
        try lab.write(
            "cache",
            to: lab.lab.appendingPathComponent("Library/Caches/app.hestia.labgone/cache.dat")
        )
        try lab.write(
            "plist",
            to: lab.lab.appendingPathComponent("Library/Preferences/app.hestia.labgone.plist")
        )
        let agent = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
          <key>Label</key>
          <string>app.hestia.labagent</string>
          <key>ProgramArguments</key>
          <array><string>/usr/bin/true</string></array>
        </dict>
        </plist>
        """
        try lab.write(
            agent,
            to: lab.lab.appendingPathComponent("Library/LaunchAgents/app.hestia.labagent.plist")
        )
        let bundlePlist: (String) -> String = { id in
            """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0">
            <dict>
              <key>CFBundleIdentifier</key>
              <string>\(id)</string>
              <key>CFBundleName</key>
              <string>\(id)</string>
            </dict>
            </plist>
            """
        }
        try lab.write(
            bundlePlist("app.hestia.lablogin"),
            to: lab.lab.appendingPathComponent(
                "Library/LoginItems/app.hestia.lablogin.app/Contents/Info.plist"
            )
        )
        try lab.write(
            bundlePlist("app.hestia.labext"),
            to: lab.lab.appendingPathComponent(
                "Library/SystemExtensions/app.hestia.labext.systemextension/Contents/Info.plist"
            )
        )
        try lab.write("js", to: lab.lab.appendingPathComponent("node_modules/leftpad/index.js"))
        try lab.write("home = /usr/bin\n", to: lab.lab.appendingPathComponent(".venv/pyvenv.cfg"))
        try lab.write("fn", to: lab.home.appendingPathComponent("prods/sample/Sources/main.swift"))
        try lab.write("secret", to: lab.home.appendingPathComponent("Documents/secret.txt"))
        try lab.write(
            "{}\n",
            to: lab.lab.appendingPathComponent("Library/Application Support/com.fake.json")
        )
        try lab.write(
            "cookie",
            to: lab.lab.appendingPathComponent("Library/Cookies/app.hestia.labgone.binarycookies")
        )
        try lab.write(
            "plugin",
            to: lab.lab.appendingPathComponent("Library/Internet Plug-Ins/app.hestia.labgone.plugin")
        )
        try lab.write(
            "pkg",
            to: lab.lab.appendingPathComponent("Library/Receipts/app.hestia.labgone.pkg")
        )
        try lab.write(
            "receipt",
            to: lab.lab.appendingPathComponent("var/db/receipts/app.hestia.labgone.plist")
        )
        try lab.directory(
            lab.lab.appendingPathComponent("Library/Containers/app.hestia.labgone")
        )
        try lab.directory(
            lab.lab.appendingPathComponent("Library/Application Support/.app.hestia.hidden")
        )
        return lab
    }

    static func skippedUnreadableLabFolder() -> Bool {
        do {
            let lab = try LabFixture.make()
            let locked = try lab.directory(
                lab.lab.appendingPathComponent("lab-unreadable", isDirectory: true)
            )
            try lab.write("secret", to: locked.appendingPathComponent("note.txt"))
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o000],
                ofItemAtPath: locked.path
            )
            defer {
                try? FileManager.default.setAttributes(
                    [.posixPermissions: 0o755],
                    ofItemAtPath: locked.path
                )
                lab.remove()
            }
            let listing = DirectoryWalk.listImmediate(url: locked)
            let rows = SkippedPath.checklist(listing.skipped)
            return rows.count == 1
                && rows[0].title == "lab-unreadable"
                && rows[0].displayReason == "Permission denied"
                && listing.nodes.isEmpty
        } catch {
            fputs("skippedUnreadableLabFolder error: \(error)\n", stderr)
            return false
        }
    }

    static func skippedPermissionLabFolder() -> Bool {
        do {
            let lab = try LabFixture.make()
            let locked = try lab.directory(
                lab.lab.appendingPathComponent("lab-permission", isDirectory: true)
            )
            try lab.write("secret", to: locked.appendingPathComponent("note.txt"))
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o000],
                ofItemAtPath: locked.path
            )
            defer {
                try? FileManager.default.setAttributes(
                    [.posixPermissions: 0o755],
                    ofItemAtPath: locked.path
                )
                lab.remove()
            }
            let reason = SkippedPath.classify(url: locked)
            let listing = DirectoryWalk.listImmediate(url: locked)
            return reason == "permission"
                && listing.skipped.contains { $0.reason == "permission" }
        } catch {
            fputs("skippedPermissionLabFolder error: \(error)\n", stderr)
            return false
        }
    }

    static func labListImmediateBeatsRemeasure() -> Bool {
        do {
            let lab = try LabFixture.make()
            defer { lab.remove() }
            let root = try lab.directory(
                lab.lab.appendingPathComponent("many-kids", isDirectory: true)
            )
            for i in 0..<40 {
                let child = try lab.directory(
                    root.appendingPathComponent("kid-\(i)", isDirectory: true)
                )
                try lab.write(String(repeating: "x", count: 4096), to: child.appendingPathComponent("f.txt"))
            }
            let listStart = Date()
            let listing = DirectoryWalk.listImmediate(url: root)
            let listMS = Date().timeIntervalSince(listStart)
            let measureStart = Date()
            _ = try DirectoryWalk.measureImmediate(url: root)
            let measureMS = Date().timeIntervalSince(measureStart)
            return listing.nodes.count >= 40
                && listing.skipped.isEmpty
                && FolderReveal.remeasureBeforeShowingListing == false
                && listMS < 0.4
                && listMS <= measureMS + 0.05
        } catch {
            fputs("labListImmediateBeatsRemeasure error: \(error)\n", stderr)
            return false
        }
    }
}
