// The only code in Hestia that may move files to Trash.
// Swift note: UI and the scanner call this. They never call FileManager themselves.

internal import Foundation

/// One path the user confirmed for Trash.
struct TrashItem: Identifiable, Hashable, Sendable {
    /// Path identity.
    var id: URL { url }
    /// File or folder to move.
    var url: URL
    /// Display name.
    var name: String
    /// On-disk size shown in the preview.
    var size: Int64
    /// Why this row is in the preview, in one short line.
    var why: String
}

/// Why a Trash request was refused.
enum DeletionRefusal: Error, Equatable {
    /// Path sits on the denylist.
    case protected(URL, reason: String)
    /// Path is gone before we could move it.
    case missing(URL)
    /// `FileManager.trashItem` failed after we already checked the denylist.
    case failed(URL, message: String)
}

/// Moves confirmed, unprotected paths to Trash. Nothing else in the app does this.
enum DeletionService {
    /// Checks every URL. Stops on the first protected or missing path.
    ///
    /// - Throws: `DeletionRefusal` for the first path that cannot go to Trash.
    static func validate(
        _ urls: [URL],
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        hestiaBundle: URL = Bundle.main.bundleURL,
        fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) throws {
        for url in urls {
            if let reason = ProtectedPaths.blockReason(
                for: url,
                home: home,
                hestiaBundle: hestiaBundle
            ) {
                throw DeletionRefusal.protected(url, reason: reason)
            }
            if !fileExists(url) {
                throw DeletionRefusal.missing(url)
            }
        }
    }

    /// Moves each path to Trash, in order. Validates the whole list first.
    ///
    /// Finder Put Back still works because this uses `trashItem`, not `removeItem`.
    ///
    /// - Returns: Paths that actually moved.
    /// - Throws: `DeletionRefusal` if validation fails, or if a move fails.
    ///   Paths moved before a mid-list failure stay in Trash.
    static func trash(
        _ urls: [URL],
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        hestiaBundle: URL = Bundle.main.bundleURL,
        fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) },
        moveToTrash: (URL) throws -> Void = { url in
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        }
    ) throws -> [URL] {
        try validate(
            urls,
            home: home,
            hestiaBundle: hestiaBundle,
            fileExists: fileExists
        )
        var moved: [URL] = []
        for url in urls {
            do {
                try moveToTrash(url)
                moved.append(url)
            } catch let refusal as DeletionRefusal {
                throw refusal
            } catch {
                throw DeletionRefusal.failed(url, message: error.localizedDescription)
            }
        }
        return moved
    }

    /// Runs one allowed Homebrew or Docker command. Not Trash.
    ///
    /// - Throws: `ExternalRefusal` when the name is unsafe, the tool is
    ///   missing, or the process fails.
    @discardableResult
    static func runExternal(
        _ command: ExternalCommand,
        executableAt: (String) -> URL? = { ExternalCommand.executable(named: $0) },
        run: (URL, [String]) throws -> String = { program, arguments in
            try ExternalCommand.launch(program: program, arguments: arguments)
        }
    ) throws -> String {
        try command.validate()
        let tool = command.toolName
        guard let program = executableAt(tool) else {
            throw ExternalRefusal.missingTool(tool)
        }
        do {
            return try run(program, command.arguments)
        } catch let refusal as ExternalRefusal {
            throw refusal
        } catch {
            throw ExternalRefusal.failed(error.localizedDescription)
        }
    }
}

/// Kind of unused Docker object a prune sheet can list.
enum DockerReclaimKind: String, Sendable, Hashable, CaseIterable {
    case container
    case network
    case image
    case volume
    case buildCache

    /// Section title on the prune sheet.
    var title: String {
        switch self {
        case .container: return "Stopped containers"
        case .network: return "Unused networks"
        case .image: return "Dangling images"
        case .volume: return "Unused volumes"
        case .buildCache: return "Build cache"
        }
    }
}

/// Allowed Homebrew and Docker commands. No open-ended shell string.
enum ExternalCommand: Hashable, Sendable {
    /// `brew uninstall` or `brew uninstall --zap` for one formula or cask.
    case brewUninstall(name: String, zap: Bool)
    /// `docker system prune` or `docker system prune --volumes`.
    case dockerPrune(volumes: Bool)
    /// Remove specific unused Docker objects the user left checked.
    case dockerReclaim(kind: DockerReclaimKind, identifiers: [String])

    /// Binary name Hestia looks up on disk.
    var toolName: String {
        switch self {
        case .brewUninstall: return "brew"
        case .dockerPrune, .dockerReclaim: return "docker"
        }
    }

    /// Arguments after the binary. Never includes a shell.
    var arguments: [String] {
        switch self {
        case .brewUninstall(let name, let zap):
            if zap {
                return ["uninstall", "--zap", name]
            }
            return ["uninstall", name]
        case .dockerPrune(let volumes):
            if volumes {
                return ["system", "prune", "--volumes"]
            }
            return ["system", "prune"]
        case .dockerReclaim(let kind, let identifiers):
            switch kind {
            case .container:
                return ["rm", "--force"] + identifiers
            case .network:
                return ["network", "rm"] + identifiers
            case .image:
                return ["rmi", "--force"] + identifiers
            case .volume:
                return ["volume", "rm"] + identifiers
            case .buildCache:
                return ["builder", "prune", "--force"]
            }
        }
    }

    /// Copy-paste line shown on the preview sheet.
    var display: String {
        ([toolName] + arguments).joined(separator: " ")
    }

    /// Sheet title.
    var title: String {
        switch self {
        case .brewUninstall(let name, _):
            return "Uninstall \(name)"
        case .dockerPrune(let volumes):
            return volumes ? "Docker prune with volumes" : "Docker prune"
        case .dockerReclaim:
            return "Docker prune"
        }
    }

    /// Permanent-delete warning. Never says Trash.
    var warning: String {
        switch self {
        case .brewUninstall(_, let zap):
            if zap {
                return "This is not Trash. Homebrew will permanently remove the formula and its cached files."
            }
            return "This is not Trash. Homebrew will permanently remove the formula."
        case .dockerPrune(let volumes):
            if volumes {
                return "This is not Trash. This permanently deletes Docker named volumes and databases. Postgres, Redis, and any other named volume on this Mac will go with it."
            }
            return "This is not Trash. Docker will permanently remove unused images, containers, and networks."
        case .dockerReclaim:
            return "This is not Trash. Docker will permanently remove the checked items."
        }
    }

    /// Extra copy on the second confirm.
    var secondWarning: String {
        switch self {
        case .dockerPrune(true):
            return "Extra confirm. Named volumes can hold live databases. Hestia will remove only the checked items. This is permanent. It is not Trash."
        case .dockerPrune, .dockerReclaim:
            return "Second confirm. Hestia will remove only the checked items. This is permanent. It is not Trash."
        default:
            return "Second confirm. Hestia will run \(display). This is permanent. It is not Trash."
        }
    }

    /// Label on the first confirm button.
    var firstConfirmTitle: String {
        switch self {
        case .dockerPrune(true):
            return "Delete named volumes"
        default:
            return "I understand, run it"
        }
    }

    /// Label on the second confirm button.
    var runTitle: String {
        switch self {
        case .dockerPrune, .dockerReclaim:
            return "Run selected removals"
        default:
            return "Run \(display)"
        }
    }

    /// Homebrew `--zap` and Docker `--volumes` need a checkbox before step one.
    var needsExtraAcknowledgement: Bool {
        switch self {
        case .brewUninstall(_, true), .dockerPrune(true):
            return true
        default:
            return false
        }
    }

    /// Checkbox copy for the extra acknowledgement.
    var extraAcknowledgement: String {
        switch self {
        case .dockerPrune(true):
            return "I understand named volumes and databases will be permanently deleted"
        case .brewUninstall(_, true):
            return "I understand Homebrew will permanently delete this formula and its cached files"
        default:
            return ""
        }
    }

    /// Rejects names that could be extra flags or shell.
    func validate() throws {
        switch self {
        case .brewUninstall(let name, _):
            if !Self.isSafePackageName(name) {
                throw ExternalRefusal.invalidName(name)
            }
        case .dockerPrune:
            break
        case .dockerReclaim(let kind, let identifiers):
            if kind == .buildCache { return }
            if identifiers.isEmpty {
                throw ExternalRefusal.invalidName("")
            }
            if let bad = identifiers.first(where: { !Self.isSafeDockerIdentifier($0) }) {
                throw ExternalRefusal.invalidName(bad)
            }
        }
    }

    /// Docker ids and names: letters, digits, and a few punctuation marks. No flags.
    static func isSafeDockerIdentifier(_ name: String) -> Bool {
        if name.isEmpty || name.hasPrefix("-") { return false }
        if name.contains("..") { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-:/"))
        return name.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    /// Homebrew formula and cask tokens: letters, digits, and a few punctuation marks.
    static func isSafePackageName(_ name: String) -> Bool {
        if name.isEmpty || name.hasPrefix("-") { return false }
        if name.contains("..") { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._@+-"))
        return name.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    /// `brew` or `docker` on the usual Apple Silicon and Intel prefixes.
    static func executable(named name: String) -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [
            URL(fileURLWithPath: "/opt/homebrew/bin/\(name)"),
            URL(fileURLWithPath: "/usr/local/bin/\(name)"),
            home.appendingPathComponent(".homebrew/bin/\(name)"),
            URL(fileURLWithPath: "/usr/bin/\(name)"),
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    /// Runs `program` with `arguments`. No shell.
    static func launch(program: URL, arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = program
        process.arguments = arguments
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        try process.run()
        process.waitUntilExit()
        let output = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let errors = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        if process.terminationStatus != 0 {
            let message = errors.isEmpty ? output : errors
            throw ExternalRefusal.failed(message.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return output
    }
}

/// Why an external command was refused.
enum ExternalRefusal: Error, Equatable, LocalizedError {
    /// Formula or cask name failed the allowlist.
    case invalidName(String)
    /// `brew` or `docker` is not installed.
    case missingTool(String)
    /// The process ran and failed.
    case failed(String)

    /// Human copy. Never Swift’s “ExternalRefusal error N”.
    var errorDescription: String? {
        switch self {
        case .invalidName(let name):
            return "\(name) is not a package name Hestia will pass to brew."
        case .missingTool(let tool):
            return "\(tool) is not installed."
        case .failed(let message):
            let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "The command failed." : trimmed
        }
    }
}
