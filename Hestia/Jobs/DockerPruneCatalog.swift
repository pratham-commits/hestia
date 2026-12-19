// Unused Docker items that a prune would remove. Listing only; DeletionService runs.
// Swift note: every identifier must pass the allowlist before it becomes argv.

internal import Foundation

/// One unused Docker object the user may uncheck before prune.
struct DockerReclaimItem: Identifiable, Hashable, Sendable {
    /// Kind plus Docker id.
    var id: String { "\(kind.rawValue):\(dockerID)" }
    /// Container, network, image, volume, or build cache.
    var kind: DockerReclaimKind
    /// Docker id or name. Never a flag or a shell fragment.
    var dockerID: String
    /// Row title.
    var title: String
    /// Extra line: image, status, driver.
    var detail: String
    /// Reclaimable bytes. 0 when Docker does not report a size.
    var size: Int64 = 0
}

/// Lists unused Docker objects by calling `docker` with read-only list flags.
enum DockerPruneCatalog {
    /// Default networks Docker must keep.
    static let reservedNetworks: Set<String> = ["bridge", "host", "none"]

    /// Lab rows for tests and screenshot capture. Never sent to Docker by listing.
    static func sampleItems(volumes: Bool) -> [DockerReclaimItem] {
        var items = [
            DockerReclaimItem(
                kind: .container,
                dockerID: "abc123def456",
                title: "lab-exited",
                detail: "alpine · Exited (0) 2 days ago",
                size: 8_190
            ),
            DockerReclaimItem(
                kind: .network,
                dockerID: "netabc123",
                title: "lab-orphan-net",
                detail: "bridge network",
                size: 0
            ),
            DockerReclaimItem(
                kind: .image,
                dockerID: "sha256:deadbeef",
                title: "<none>:<none>",
                detail: "dangling image",
                size: 12_300_000
            ),
            DockerReclaimItem(
                kind: .buildCache,
                dockerID: "build-cache",
                title: "Dangling build cache",
                detail: "docker builder prune",
                size: 41_000_000
            ),
        ]
        if volumes {
            items.insert(
                DockerReclaimItem(
                    kind: .volume,
                    dockerID: "lab-pgdata",
                    title: "lab-pgdata",
                    detail: "local volume",
                    size: 243_000_000
                ),
                at: 3
            )
        }
        return items
    }

    /// Unused containers, networks, dangling images, optional volumes, and build cache.
    static func items(
        volumes: Bool,
        executableAt: (String) -> URL? = { ExternalCommand.executable(named: $0) },
        run: (URL, [String]) throws -> String = { program, arguments in
            try ExternalCommand.launch(program: program, arguments: arguments)
        }
    ) -> (items: [DockerReclaimItem], error: String?) {
        guard let docker = executableAt("docker") else {
            return ([], "Docker is not installed.")
        }
        var found: [DockerReclaimItem] = []
        var lastError: String?
        func collect(_ arguments: [String], parse: (String) -> [DockerReclaimItem]) {
            do {
                found.append(contentsOf: parse(try run(docker, arguments)))
            } catch {
                lastError = listFailureCopy(from: error)
            }
        }
        for status in ["exited", "created", "dead"] {
            collect(
                [
                    "ps", "-a", "--size",
                    "--filter", "status=\(status)",
                    "--format", "{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Size}}",
                ],
                parse: containers(from:)
            )
        }
        collect(
            ["network", "ls", "--filter", "dangling=true", "--format", "{{.ID}}\t{{.Name}}\t{{.Driver}}"],
            parse: networks(from:)
        )
        collect(
            ["images", "--filter", "dangling=true", "--format", "{{.ID}}\t{{.Repository}}\t{{.Tag}}\t{{.Size}}"],
            parse: images(from:)
        )
        if volumes {
            collect(
                ["volume", "ls", "--filter", "dangling=true", "--format", "{{.Name}}\t{{.Driver}}"],
                parse: volumes(from:)
            )
        }
        var cacheSize: Int64 = 0
        do {
            cacheSize = buildCacheBytes(from: try run(docker, [
                "system", "df", "--format", "{{.Type}}\t{{.Size}}\t{{.Reclaimable}}",
            ]))
        } catch {
            if lastError == nil { lastError = listFailureCopy(from: error) }
        }
        if lastError == nil || !found.isEmpty {
            found.append(
                DockerReclaimItem(
                    kind: .buildCache,
                    dockerID: "build-cache",
                    title: "Dangling build cache",
                    detail: "docker builder prune",
                    size: cacheSize
                )
            )
        }
        if found.isEmpty {
            return ([], lastError)
        }
        return (found, nil)
    }

    /// `docker rm` / `network rm` / `rmi` / `volume rm` / `builder prune` for checked rows.
    static func removalCommands(for items: [DockerReclaimItem]) -> [ExternalCommand] {
        var commands: [ExternalCommand] = []
        let grouped = Dictionary(grouping: items, by: \.kind)
        for kind in DockerReclaimKind.allCases {
            let ids = (grouped[kind] ?? []).map(\.dockerID).filter { ExternalCommand.isSafeDockerIdentifier($0) }
            if kind == .buildCache {
                if !(grouped[kind] ?? []).isEmpty {
                    commands.append(.dockerReclaim(kind: .buildCache, identifiers: ["build-cache"]))
                }
                continue
            }
            if ids.isEmpty { continue }
            commands.append(.dockerReclaim(kind: kind, identifiers: ids))
        }
        return commands
    }

    /// Copy-paste lines for the checked items.
    static func display(for items: [DockerReclaimItem]) -> String {
        let commands = removalCommands(for: items)
        if commands.isEmpty { return "Nothing selected." }
        return commands.map(\.display).joined(separator: "\n")
    }

    /// Stopped-container lines from `docker ps`.
    static func containers(from output: String) -> [DockerReclaimItem] {
        rows(from: output).compactMap { parts in
            guard parts.count >= 2 else { return nil }
            let dockerID = parts[0]
            guard ExternalCommand.isSafeDockerIdentifier(dockerID) else { return nil }
            let name = parts[1]
            let image = parts.count > 2 ? parts[2] : ""
            let status = parts.count > 3 ? parts[3] : "stopped"
            let size = parts.count > 4 ? bytes(fromDockerSize: parts[4]) : 0
            return DockerReclaimItem(
                kind: .container,
                dockerID: dockerID,
                title: name.isEmpty ? dockerID : name,
                detail: [image, status].filter { !$0.isEmpty }.joined(separator: " · "),
                size: size
            )
        }
    }

    /// Dangling-network lines from `docker network ls`.
    static func networks(from output: String) -> [DockerReclaimItem] {
        rows(from: output).compactMap { parts in
            guard parts.count >= 2 else { return nil }
            let dockerID = parts[0]
            let name = parts[1]
            if reservedNetworks.contains(name) { return nil }
            guard ExternalCommand.isSafeDockerIdentifier(dockerID) else { return nil }
            let driver = parts.count > 2 ? parts[2] : ""
            return DockerReclaimItem(
                kind: .network,
                dockerID: dockerID,
                title: name,
                detail: driver.isEmpty ? "unused network" : "\(driver) network",
                size: 0
            )
        }
    }

    /// Dangling-image lines from `docker images`.
    static func images(from output: String) -> [DockerReclaimItem] {
        rows(from: output).compactMap { parts in
            guard parts.count >= 1 else { return nil }
            let dockerID = parts[0]
            guard ExternalCommand.isSafeDockerIdentifier(dockerID) else { return nil }
            let repo = parts.count > 1 ? parts[1] : "<none>"
            let tag = parts.count > 2 ? parts[2] : "<none>"
            let size = parts.count > 3 ? parts[3] : ""
            let title = repo == "<none>" ? dockerID : "\(repo):\(tag)"
            return DockerReclaimItem(
                kind: .image,
                dockerID: dockerID,
                title: title,
                detail: "dangling image",
                size: bytes(fromDockerSize: size)
            )
        }
    }

    /// Unused-volume lines from `docker volume ls`.
    static func volumes(from output: String) -> [DockerReclaimItem] {
        rows(from: output).compactMap { parts in
            guard parts.count >= 1 else { return nil }
            let name = parts[0]
            guard ExternalCommand.isSafeDockerIdentifier(name) else { return nil }
            let driver = parts.count > 1 ? parts[1] : ""
            return DockerReclaimItem(
                kind: .volume,
                dockerID: name,
                title: name,
                detail: driver.isEmpty ? "unused volume" : "\(driver) volume",
                size: 0
            )
        }
    }

    /// Writable-layer or image size from Docker’s human string. Drops `(virtual …)`.
    static func bytes(fromDockerSize raw: String) -> Int64 {
        let head = raw.split(separator: "(", maxSplits: 1, omittingEmptySubsequences: true)
            .first.map { String($0) } ?? raw
        let trimmed = head.trimmingCharacters(in: .whitespacesAndNewlines)
        var number = ""
        var unit = ""
        for character in trimmed {
            if character.isNumber || character == "." {
                number.append(character)
            } else if !character.isWhitespace {
                unit.append(character)
            }
        }
        guard let value = Double(number) else { return 0 }
        switch unit.lowercased() {
        case "b":
            return Int64(value.rounded())
        case "kb", "kib":
            return Int64((value * 1_000).rounded())
        case "mb", "mib":
            return Int64((value * 1_000_000).rounded())
        case "gb", "gib":
            return Int64((value * 1_000_000_000).rounded())
        case "tb", "tib":
            return Int64((value * 1_000_000_000_000).rounded())
        default:
            return 0
        }
    }

    /// Reclaimable build-cache bytes from `docker system df`.
    static func buildCacheBytes(from output: String) -> Int64 {
        for parts in rows(from: output) {
            guard parts.count >= 3 else { continue }
            if parts[0].localizedCaseInsensitiveContains("Build Cache") {
                return bytes(fromDockerSize: parts[2])
            }
        }
        return 0
    }

    /// Copy when a list call fails. Daemon-down is “not running”, never “error 2”.
    static func listFailureCopy(from error: Error) -> String {
        if let refusal = error as? ExternalRefusal {
            switch refusal {
            case .missingTool:
                return "Docker is not installed."
            case .failed(let message):
                return looksLikeDockerNotRunning(message)
                    ? "Docker is not running."
                    : "Docker could not list unused items."
            case .invalidName:
                return "Docker could not list unused items."
            }
        }
        return looksLikeDockerNotRunning(error.localizedDescription)
            ? "Docker is not running."
            : "Docker could not list unused items."
    }

    /// Docker CLI cannot talk to a daemon.
    static func looksLikeDockerNotRunning(_ message: String) -> Bool {
        let lower = message.lowercased()
        if message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        if lower.contains("cannot connect") { return true }
        if lower.contains("failed to connect") { return true }
        if lower.contains("docker daemon") { return true }
        if lower.contains("docker api") { return true }
        if lower.contains("daemon is running") { return true }
        if lower.contains("is the docker daemon running") { return true }
        if lower.contains("connection refused") { return true }
        if lower.contains("docker.sock") { return true }
        return false
    }

    private static func rows(from output: String) -> [[String]] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return nil }
            return trimmed.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        }
    }
}
