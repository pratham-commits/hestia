// Command-line checks for the Trash denylist and deletion service.
// Swift note: tests inject fake FileManager so we never touch the real Trash here.

internal import Foundation

@main
enum DeletionTests {
    static func main() {
        var failed = 0
        failed += check("blocks the disk root", blocks("/", because: "disk root"))
        failed += check("blocks /System", blocks("/System/Library", because: "System"))
        failed += check("blocks /usr", blocks("/usr/bin/true", because: "System"))
        failed += check("blocks /Applications as a whole", blocks("/Applications", because: "Applications"))
        failed += check("allows one app under /Applications", allows("/Applications/Pages.app"))
        failed += check("blocks home as a whole", blocks(home, because: "home"))
        failed += check("allows Downloads", allows(home.appendingPathComponent("Downloads").appendingPathComponent("clip.mp4")))
        failed += check(
            "blocks Documents and files inside",
            blocks(home.appendingPathComponent("Documents").appendingPathComponent("a.txt"), because: "Documents")
        )
        failed += check("blocks Desktop", blocks(home.appendingPathComponent("Desktop"), because: "Desktop"))
        failed += check(
            "blocks Pictures",
            blocks(home.appendingPathComponent("Pictures").appendingPathComponent("x.png"), because: "Pictures")
        )
        failed += check(
            "blocks .ssh",
            blocks(home.appendingPathComponent(".ssh").appendingPathComponent("id_ed25519"), because: ".ssh")
        )
        failed += check("blocks Hestia.app", blocks(bundle.appendingPathComponent("Contents"), because: "Hestia"))
        failed += check("blocks Homebrew prefix", blocks("/opt/homebrew/Cellar/wget", because: "System"))
        failed += check("blocks /Users as a whole", blocks("/Users", because: "Users"))
        failed += check("validate stops on the first protected path", validateStops())
        failed += check("trash moves only after validate", trashMovesAfterValidate())
        failed += check("mixed list does not trash after a protected hit", mixedListStops())
        failed += check("trashItem actually moves a temp file", liveTrashItem())
        failed += check("protected path never reaches trashItem", liveProtectedSkipped())
        failed += check("runExternal brew argv", brewArgv())
        failed += check("runExternal docker volumes argv", dockerVolumesArgv())
        failed += check("runExternal rejects a shell-y name", brewRejectsShell())
        failed += check("runExternal warning is not Trash", brewWarnsNotTrash())
        if failed == 0 {
            fputs("deletion tests passed\n", stdout)
            exit(0)
        } else {
            fputs("deletion tests failed: \(failed)\n", stderr)
            exit(1)
        }
    }

    static let home = URL(fileURLWithPath: "/Users/test-home", isDirectory: true)
    static let bundle = URL(fileURLWithPath: "/tmp/Hestia.app", isDirectory: true)

    static func check(_ name: String, _ ok: Bool) -> Int {
        fputs((ok ? "ok  " : "FAIL  ") + name + "\n", ok ? stdout : stderr)
        return ok ? 0 : 1
    }

    static func reason(_ path: String) -> String? {
        ProtectedPaths.blockReason(
            for: URL(fileURLWithPath: path),
            home: home,
            hestiaBundle: bundle
        )
    }

    static func reason(_ url: URL) -> String? {
        ProtectedPaths.blockReason(for: url, home: home, hestiaBundle: bundle)
    }

    static func blocks(_ path: String, because needle: String) -> Bool {
        (reason(path) ?? "").localizedCaseInsensitiveContains(needle)
    }

    static func blocks(_ url: URL, because needle: String) -> Bool {
        (reason(url) ?? "").localizedCaseInsensitiveContains(needle)
    }

    static func allows(_ path: String) -> Bool {
        reason(path) == nil
    }

    static func allows(_ url: URL) -> Bool {
        reason(url) == nil
    }

    static func validateStops() -> Bool {
        do {
            try DeletionService.validate(
                [URL(fileURLWithPath: "/System")],
                home: home,
                hestiaBundle: bundle,
                fileExists: { _ in true }
            )
            return false
        } catch DeletionRefusal.protected(_, let reason) {
            return reason.localizedCaseInsensitiveContains("System")
        } catch {
            return false
        }
    }

    static func trashMovesAfterValidate() -> Bool {
        let file = home.appendingPathComponent("Downloads").appendingPathComponent("clip.mp4")
        var moved: [URL] = []
        do {
            let result = try DeletionService.trash(
                [file],
                home: home,
                hestiaBundle: bundle,
                fileExists: { _ in true },
                moveToTrash: { url in moved.append(url) }
            )
            return result == [file] && moved == [file]
        } catch {
            return false
        }
    }

    static func mixedListStops() -> Bool {
        let ok = home.appendingPathComponent("Downloads").appendingPathComponent("clip.mp4")
        let locked = home.appendingPathComponent("Documents").appendingPathComponent("tax.pdf")
        var moved: [URL] = []
        do {
            _ = try DeletionService.trash(
                [ok, locked],
                home: home,
                hestiaBundle: bundle,
                fileExists: { _ in true },
                moveToTrash: { url in moved.append(url) }
            )
            return false
        } catch DeletionRefusal.protected(let url, _) {
            return url == locked && moved.isEmpty
        } catch {
            return false
        }
    }

    /// Hits the real Trash with a throwaway file under /tmp.
    static func liveTrashItem() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("hestia-live-trash-\(UUID().uuidString)", isDirectory: true)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let file = dir.appendingPathComponent("hello.txt")
            try Data("hello".utf8).write(to: file)
            var trashed: NSURL?
            let moved = try DeletionService.trash(
                [file],
                moveToTrash: { url in
                    try fm.trashItem(at: url, resultingItemURL: &trashed)
                }
            )
            let gone = !fm.fileExists(atPath: file.path)
            if let trashedURL = trashed as URL? {
                try? fm.removeItem(at: trashedURL)
            }
            try? fm.removeItem(at: dir)
            return gone && moved == [file]
        } catch {
            try? fm.removeItem(at: dir)
            fputs("liveTrashItem error: \(error)\n", stderr)
            return false
        }
    }

    static func liveProtectedSkipped() -> Bool {
        var moved = 0
        do {
            _ = try DeletionService.trash(
                [URL(fileURLWithPath: "/System")],
                moveToTrash: { _ in moved += 1 }
            )
            return false
        } catch DeletionRefusal.protected {
            return moved == 0
        } catch {
            return false
        }
    }

    static func brewArgv() -> Bool {
        var ran: [String] = []
        do {
            _ = try DeletionService.runExternal(
                .brewUninstall(name: "node", zap: true),
                executableAt: { _ in URL(fileURLWithPath: "/opt/homebrew/bin/brew") },
                run: { _, arguments in
                    ran = arguments
                    return ""
                }
            )
            return ran == ["uninstall", "--zap", "node"]
        } catch {
            return false
        }
    }

    static func dockerVolumesArgv() -> Bool {
        var ran: [String] = []
        do {
            _ = try DeletionService.runExternal(
                .dockerPrune(volumes: true),
                executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
                run: { _, arguments in
                    ran = arguments
                    return ""
                }
            )
            return ran == ["system", "prune", "--volumes"]
        } catch {
            return false
        }
    }

    static func brewRejectsShell() -> Bool {
        do {
            _ = try DeletionService.runExternal(
                .brewUninstall(name: "node; reboot", zap: false),
                executableAt: { _ in URL(fileURLWithPath: "/opt/homebrew/bin/brew") },
                run: { _, _ in
                    return ""
                }
            )
            return false
        } catch ExternalRefusal.invalidName {
            return true
        } catch {
            return false
        }
    }

    static func brewWarnsNotTrash() -> Bool {
        let warning = ExternalCommand.brewUninstall(name: "node", zap: true).warning
        return warning.contains("not Trash") && !warning.localizedCaseInsensitiveContains("Move to Trash")
    }
}
