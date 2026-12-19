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
        failed += check("empty list validates", emptyListValidates())
        failed += check("missing path is refused", missingPath())
        failed += check("blocks Movies", blocks(home.appendingPathComponent("Movies"), because: "Movies"))
        failed += check("blocks Music", blocks(home.appendingPathComponent("Music"), because: "Music"))
        failed += check(
            "blocks .gnupg",
            blocks(home.appendingPathComponent(".gnupg").appendingPathComponent("pubring.kbx"), because: ".gnupg")
        )
        failed += check(
            "blocks .aws",
            blocks(home.appendingPathComponent(".aws").appendingPathComponent("credentials"), because: ".aws")
        )
        failed += check(
            "blocks .kube",
            blocks(home.appendingPathComponent(".kube").appendingPathComponent("config"), because: ".kube")
        )
        failed += check(
            "blocks iCloud Mobile Documents",
            blocks(
                home.appendingPathComponent("Library/Mobile Documents").appendingPathComponent("doc"),
                because: "Mobile Documents"
            )
        )
        failed += check(
            "blocks Keychains",
            blocks(home.appendingPathComponent("Library/Keychains"), because: "Keychains")
        )
        failed += check(
            "blocks Mail",
            blocks(home.appendingPathComponent("Library/Mail").appendingPathComponent("V10"), because: "Mail")
        )
        failed += check(
            "blocks Messages",
            blocks(home.appendingPathComponent("Library/Messages").appendingPathComponent("chat.db"), because: "Messages")
        )
        failed += check(
            "blocks Safari",
            blocks(home.appendingPathComponent("Library/Safari").appendingPathComponent("Bookmarks.plist"), because: "Safari")
        )
        failed += check(
            "blocks TCC database",
            blocks("/Library/Application Support/com.apple.TCC/TCC.db", because: "System")
        )
        failed += check("blocks /bin", blocks("/bin/ls", because: "System"))
        failed += check("blocks /sbin", blocks("/sbin/launchd", because: "System"))
        failed += check("blocks /Library/Apple", blocks("/Library/Apple/usr", because: "System"))
        failed += check("allows a lab folder under home", allows(home.appendingPathComponent("prods/hestia-trash-lab/keep-me")))
        failed += check("allows /tmp throwaway files", allows("/tmp/hestia-lab-file.txt"))
        failed += check("docker prune argv has no volumes", dockerPruneArgv())
        failed += check("docker volumes warning is not Trash", dockerVolumesWarns())
        failed += check("brew without zap argv", brewNoZapArgv())
        failed += check("empty brew name is invalid", brewEmptyName())
        failed += check("missing brew tool", brewMissingTool())
        failed += check("live trash of two lab files", liveTrashTwoLabFiles())
        failed += check("live trash refuses a protected path in a mixed lab list", liveMixedLabStops())
        failed += check("docker volumes needs extra acknowledgement", dockerVolumesNeedsExtra())
        failed += check("brew zap needs extra acknowledgement", brewZapNeedsExtra())
        failed += check("plain docker prune has no extra acknowledgement", dockerPruneNoExtra())
        failed += check("docker reclaim container argv", dockerReclaimContainerArgv())
        failed += check("docker reclaim rejects a flag as an id", dockerReclaimRejectsFlag())
        failed += check("docker listing never calls prune", dockerListingNeverPrunes())
        failed += check("docker listing skips volumes unless asked", dockerListingSkipsVolumes())
        failed += check("docker listing includes volumes when asked", dockerListingIncludesVolumes())
        failed += check("docker catalog parses stopped containers", dockerParsesContainers())
        failed += check("docker catalog skips reserved networks", dockerSkipsReservedNetworks())
        failed += check("docker catalog missing tool", dockerListingMissingTool())
        failed += check("docker prune run title is selected removals", dockerPruneRunTitle())
        failed += check("unchecked docker row is omitted from removal", dockerUncheckOmitsRemoval())
        failed += check("docker listing daemon down is not a cryptic error", dockerListingDaemonDown())
        failed += check("docker listing empty failure is not running", dockerListingEmptyFailure())
        failed += check("ExternalRefusal copy is not error 2", dockerRefusalCopyIsPlain())
        failed += check("current docker CLI daemon-down text is not running", dockerListingCurrentCLIText())
        failed += check("docker size parses writable layer", dockerParsesWritableSize())
        failed += check("docker container row keeps a size", dockerParsesContainerSize())
        failed += check("docker build cache size from system df", dockerParsesBuildCacheSize())
        failed += check("zero reclaimable build cache is omitted", dockerListingOmitsZeroCache())
        failed += check("positive reclaimable build cache is listed", dockerListingIncludesPositiveCache())
        failed += check("symlink into Documents is blocked", symlinkIntoDocumentsBlocked())
        failed += check("trashing a lab symlink leaves the target", liveTrashSymlinkLeavesTarget())
        failed += check("brew rejects a path-like name", brewRejectsDotDot())
        failed += check("docker reclaim rejects a parent path id", dockerReclaimRejectsDotDot())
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

    static func emptyListValidates() -> Bool {
        do {
            try DeletionService.validate([], home: home, hestiaBundle: bundle, fileExists: { _ in true })
            return true
        } catch {
            return false
        }
    }

    static func missingPath() -> Bool {
        let gone = home.appendingPathComponent("prods/hestia-trash-lab/missing.txt")
        do {
            try DeletionService.validate(
                [gone],
                home: home,
                hestiaBundle: bundle,
                fileExists: { _ in false }
            )
            return false
        } catch DeletionRefusal.missing(let url) {
            return url == gone
        } catch {
            return false
        }
    }

    static func dockerPruneArgv() -> Bool {
        var ran: [String] = []
        do {
            _ = try DeletionService.runExternal(
                .dockerPrune(volumes: false),
                executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
                run: { _, arguments in
                    ran = arguments
                    return ""
                }
            )
            return ran == ["system", "prune"]
        } catch {
            return false
        }
    }

    static func dockerVolumesWarns() -> Bool {
        let command = ExternalCommand.dockerPrune(volumes: true)
        return command.warning.contains("not Trash")
            && command.warning.localizedCaseInsensitiveContains("named volumes")
            && command.firstConfirmTitle == "Delete named volumes"
            && !command.warning.localizedCaseInsensitiveContains("Move to Trash")
    }

    static func brewNoZapArgv() -> Bool {
        var ran: [String] = []
        do {
            _ = try DeletionService.runExternal(
                .brewUninstall(name: "wget", zap: false),
                executableAt: { _ in URL(fileURLWithPath: "/opt/homebrew/bin/brew") },
                run: { _, arguments in
                    ran = arguments
                    return ""
                }
            )
            return ran == ["uninstall", "wget"]
        } catch {
            return false
        }
    }

    static func brewEmptyName() -> Bool {
        do {
            _ = try DeletionService.runExternal(
                .brewUninstall(name: "", zap: false),
                executableAt: { _ in URL(fileURLWithPath: "/opt/homebrew/bin/brew") },
                run: { _, _ in "" }
            )
            return false
        } catch ExternalRefusal.invalidName {
            return true
        } catch {
            return false
        }
    }

    static func brewMissingTool() -> Bool {
        do {
            _ = try DeletionService.runExternal(
                .brewUninstall(name: "node", zap: false),
                executableAt: { _ in nil },
                run: { _, _ in "" }
            )
            return false
        } catch ExternalRefusal.missingTool(let tool) {
            return tool == "brew"
        } catch {
            return false
        }
    }

    /// Hits the real Trash with two throwaway files under /tmp. Never home paths.
    static func liveTrashTwoLabFiles() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-live-trash-two-\(UUID().uuidString)",
            isDirectory: true
        )
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let a = dir.appendingPathComponent("a.txt")
            let b = dir.appendingPathComponent("b.txt")
            try Data("a".utf8).write(to: a)
            try Data("b".utf8).write(to: b)
            var trashed: [URL] = []
            let moved = try DeletionService.trash(
                [a, b],
                moveToTrash: { url in
                    var result: NSURL?
                    try fm.trashItem(at: url, resultingItemURL: &result)
                    if let resultURL = result as URL? {
                        trashed.append(resultURL)
                    }
                }
            )
            let gone = !fm.fileExists(atPath: a.path) && !fm.fileExists(atPath: b.path)
            for url in trashed {
                try? fm.removeItem(at: url)
            }
            try? fm.removeItem(at: dir)
            return gone && moved == [a, b]
        } catch {
            try? fm.removeItem(at: dir)
            fputs("liveTrashTwoLabFiles error: \(error)\n", stderr)
            return false
        }
    }

    static func liveMixedLabStops() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-live-mixed-\(UUID().uuidString)",
            isDirectory: true
        )
        var moved = 0
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let lab = dir.appendingPathComponent("keep-me.txt")
            try Data("keep".utf8).write(to: lab)
            let locked = home.appendingPathComponent("Documents").appendingPathComponent("tax.pdf")
            do {
                _ = try DeletionService.trash(
                    [lab, locked],
                    home: home,
                    hestiaBundle: bundle,
                    fileExists: { _ in true },
                    moveToTrash: { _ in moved += 1 }
                )
                try? fm.removeItem(at: dir)
                return false
            } catch DeletionRefusal.protected(let url, _) {
                let stillThere = fm.fileExists(atPath: lab.path)
                try? fm.removeItem(at: dir)
                return url == locked && moved == 0 && stillThere
            }
        } catch {
            try? fm.removeItem(at: dir)
            return false
        }
    }

    static func dockerVolumesNeedsExtra() -> Bool {
        let command = ExternalCommand.dockerPrune(volumes: true)
        return command.needsExtraAcknowledgement
            && command.extraAcknowledgement.localizedCaseInsensitiveContains("named volumes")
    }

    static func brewZapNeedsExtra() -> Bool {
        let command = ExternalCommand.brewUninstall(name: "wget", zap: true)
        return command.needsExtraAcknowledgement
            && command.extraAcknowledgement.localizedCaseInsensitiveContains("permanently")
            && ExternalCommand.brewUninstall(name: "wget", zap: false).needsExtraAcknowledgement
                == false
    }

    static func dockerPruneNoExtra() -> Bool {
        !ExternalCommand.dockerPrune(volumes: false).needsExtraAcknowledgement
    }

    static func dockerReclaimContainerArgv() -> Bool {
        var ran: [String] = []
        do {
            _ = try DeletionService.runExternal(
                .dockerReclaim(kind: .container, identifiers: ["abc123def456"]),
                executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
                run: { _, arguments in
                    ran = arguments
                    return ""
                }
            )
            return ran == ["rm", "--force", "abc123def456"]
        } catch {
            return false
        }
    }

    static func dockerReclaimRejectsFlag() -> Bool {
        do {
            _ = try DeletionService.runExternal(
                .dockerReclaim(kind: .image, identifiers: ["--force"]),
                executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
                run: { _, _ in "" }
            )
            return false
        } catch ExternalRefusal.invalidName {
            return true
        } catch {
            return false
        }
    }

    static func dockerListingNeverPrunes() -> Bool {
        var calls: [[String]] = []
        let loaded = DockerPruneCatalog.items(
            volumes: true,
            executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
            run: { _, arguments in
                calls.append(arguments)
                return ""
            }
        )
        let joined = calls.map { $0.joined(separator: " ") }
        return loaded.items.isEmpty
            && joined.allSatisfy { !$0.contains("prune") }
            && joined.contains(where: { $0.hasPrefix("ps ") })
    }

    static func dockerListingSkipsVolumes() -> Bool {
        var calls: [[String]] = []
        _ = DockerPruneCatalog.items(
            volumes: false,
            executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
            run: { _, arguments in
                calls.append(arguments)
                return ""
            }
        )
        return calls.allSatisfy { !$0.contains("volume") }
    }

    static func dockerListingIncludesVolumes() -> Bool {
        var calls: [[String]] = []
        _ = DockerPruneCatalog.items(
            volumes: true,
            executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
            run: { _, arguments in
                calls.append(arguments)
                return ""
            }
        )
        return calls.contains(where: { $0.contains("volume") && $0.contains("ls") })
    }

    static func dockerParsesContainers() -> Bool {
        let items = DockerPruneCatalog.containers(
            from: "abc123def456\tlab-exited\talpine\tExited (0) 2 days ago\t8.19kB (virtual 957MB)\n"
        )
        return items.count == 1
            && items[0].title == "lab-exited"
            && items[0].dockerID == "abc123def456"
            && items[0].kind == .container
            && items[0].size == 8_190
    }

    static func dockerSkipsReservedNetworks() -> Bool {
        let items = DockerPruneCatalog.networks(from: "abc\tbridge\tbridge\ndef\torphan-net\tbridge\n")
        return items.count == 1 && items[0].title == "orphan-net"
    }

    static func dockerListingMissingTool() -> Bool {
        let loaded = DockerPruneCatalog.items(
            volumes: false,
            executableAt: { _ in nil },
            run: { _, _ in "" }
        )
        return loaded.items.isEmpty && loaded.error == "Docker is not installed."
    }

    static func dockerPruneRunTitle() -> Bool {
        ExternalCommand.dockerPrune(volumes: false).runTitle == "Run selected removals"
            && ExternalCommand.dockerPrune(volumes: true).runTitle == "Run selected removals"
            && ExternalCommand.dockerPrune(volumes: true).needsExtraAcknowledgement
    }

    static func dockerUncheckOmitsRemoval() -> Bool {
        let keep = DockerReclaimItem(
            kind: .container,
            dockerID: "abc123def456",
            title: "lab-exited",
            detail: "alpine"
        )
        let drop = DockerReclaimItem(
            kind: .volume,
            dockerID: "pgdata",
            title: "pgdata",
            detail: "local volume"
        )
        let commands = DockerPruneCatalog.removalCommands(for: [keep])
        let withVolume = DockerPruneCatalog.removalCommands(for: [keep, drop])
        return commands == [.dockerReclaim(kind: .container, identifiers: ["abc123def456"])]
            && withVolume.contains(.dockerReclaim(kind: .volume, identifiers: ["pgdata"]))
            && DockerPruneCatalog.display(for: []).contains("Nothing selected")
    }

    static func dockerListingDaemonDown() -> Bool {
        let loaded = DockerPruneCatalog.items(
            volumes: false,
            executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
            run: { _, _ in
                throw ExternalRefusal.failed(
                    "failed to connect to the docker API at unix:///var/run/docker.sock; check if the path is correct and if the daemon is running: dial unix /var/run/docker.sock: connect: no such file or directory"
                )
            }
        )
        return loaded.items.isEmpty
            && loaded.error == "Docker is not running."
            && loaded.error?.contains("ExternalRefusal") != true
    }

    static func dockerListingEmptyFailure() -> Bool {
        DockerPruneCatalog.listFailureCopy(from: ExternalRefusal.failed(""))
            == "Docker is not running."
    }

    static func dockerRefusalCopyIsPlain() -> Bool {
        let copy = ExternalRefusal.failed("Cannot connect to the Docker daemon").localizedDescription
        return copy.contains("Cannot connect")
            && !copy.contains("ExternalRefusal")
            && !copy.contains("error 2")
    }

    static func dockerParsesWritableSize() -> Bool {
        DockerPruneCatalog.bytes(fromDockerSize: "8.19kB (virtual 957MB)") == 8_190
            && DockerPruneCatalog.bytes(fromDockerSize: "10.7GB") == 10_700_000_000
            && DockerPruneCatalog.bytes(fromDockerSize: "0B") == 0
    }

    static func dockerParsesContainerSize() -> Bool {
        dockerParsesContainers()
    }

    static func dockerParsesBuildCacheSize() -> Bool {
        DockerPruneCatalog.buildCacheBytes(
            from: "Images\t10.7GB\t8.114GB (75%)\nBuild Cache\t41MB\t12.3MB (30%)\n"
        ) == 12_300_000
    }

    static func dockerListingOmitsZeroCache() -> Bool {
        let loaded = DockerPruneCatalog.items(
            volumes: false,
            executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
            run: { _, arguments in
                if arguments.first == "system" {
                    return "Build Cache\t0B\t0B\n"
                }
                return ""
            }
        )
        return loaded.items.isEmpty
            && !(loaded.items.contains { $0.kind == .buildCache })
    }

    static func dockerListingIncludesPositiveCache() -> Bool {
        let loaded = DockerPruneCatalog.items(
            volumes: false,
            executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
            run: { _, arguments in
                if arguments.first == "system" {
                    return "Build Cache\t41MB\t12.3MB (30%)\n"
                }
                return ""
            }
        )
        return loaded.items.count == 1
            && loaded.items[0].kind == .buildCache
            && loaded.items[0].size == 12_300_000
    }

    static func dockerListingCurrentCLIText() -> Bool {
        DockerPruneCatalog.listFailureCopy(
            from: ExternalRefusal.failed(
                "failed to connect to the docker API at unix:///var/run/docker.sock; check if the path is correct and if the daemon is running: dial unix /var/run/docker.sock: connect: no such file or directory"
            )
        ) == "Docker is not running."
    }

    /// Fake home under /tmp. A symlink from Caches into Documents must not
    /// look trashable.
    static func symlinkIntoDocumentsBlocked() -> Bool {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "hestia-sec-symlink-\(UUID().uuidString)",
            isDirectory: true
        )
        let fakeHome = root.appendingPathComponent("home", isDirectory: true)
        let documents = fakeHome.appendingPathComponent("Documents", isDirectory: true)
        let caches = fakeHome.appendingPathComponent("Caches", isDirectory: true)
        do {
            try fm.createDirectory(at: documents, withIntermediateDirectories: true)
            try fm.createDirectory(at: caches, withIntermediateDirectories: true)
            let secret = documents.appendingPathComponent("secret.txt")
            try Data("secret".utf8).write(to: secret)
            let bait = caches.appendingPathComponent("bait")
            try fm.createSymbolicLink(at: bait, withDestinationURL: secret)
            let reason = ProtectedPaths.blockReason(for: bait, home: fakeHome, hestiaBundle: bundle)
            let blocked = (reason ?? "").localizedCaseInsensitiveContains("Documents")
            let stillThere = fm.fileExists(atPath: secret.path)
            try? fm.removeItem(at: root)
            return blocked && stillThere
        } catch {
            try? fm.removeItem(at: root)
            fputs("symlinkIntoDocumentsBlocked error: \(error)\n", stderr)
            return false
        }
    }

    /// `trashItem` on a lab symlink must move the link, not the target file.
    static func liveTrashSymlinkLeavesTarget() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "hestia-sec-link-trash-\(UUID().uuidString)",
            isDirectory: true
        )
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let target = dir.appendingPathComponent("keep.txt")
            try Data("keep".utf8).write(to: target)
            let link = dir.appendingPathComponent("link-to-keep")
            try fm.createSymbolicLink(at: link, withDestinationURL: target)
            var trashed: NSURL?
            _ = try DeletionService.trash(
                [link],
                moveToTrash: { url in
                    try fm.trashItem(at: url, resultingItemURL: &trashed)
                }
            )
            let targetStayed = fm.fileExists(atPath: target.path)
            let linkGone = !fm.fileExists(atPath: link.path)
            if let trashedURL = trashed as URL? {
                try? fm.removeItem(at: trashedURL)
            }
            try? fm.removeItem(at: dir)
            return targetStayed && linkGone
        } catch {
            try? fm.removeItem(at: dir)
            fputs("liveTrashSymlinkLeavesTarget error: \(error)\n", stderr)
            return false
        }
    }

    static func brewRejectsDotDot() -> Bool {
        do {
            _ = try DeletionService.runExternal(
                .brewUninstall(name: "../evil", zap: false),
                executableAt: { _ in URL(fileURLWithPath: "/opt/homebrew/bin/brew") },
                run: { _, _ in "" }
            )
            return false
        } catch ExternalRefusal.invalidName {
            return true
        } catch {
            return false
        }
    }

    static func dockerReclaimRejectsDotDot() -> Bool {
        do {
            _ = try DeletionService.runExternal(
                .dockerReclaim(kind: .volume, identifiers: ["../evil"]),
                executableAt: { _ in URL(fileURLWithPath: "/usr/local/bin/docker") },
                run: { _, _ in "" }
            )
            return false
        } catch ExternalRefusal.invalidName {
            return true
        } catch {
            return false
        }
    }
}
