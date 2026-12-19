// Walk one folder tree on a background task and measure on-disk size.
// Swift note: `async` means this function can pause while the disk is busy,
// so the window thread is never stuck inside `readdir`.

internal import Foundation

/// One path measured during a walk, before it becomes a `FileNode`.
struct NodeDraft: Sendable, Hashable {
    /// Absolute path.
    var url: URL
    /// Parent folder, or `nil` at a volume root.
    var parentURL: URL?
    /// Display name.
    var name: String
    /// On-disk size when known.
    var size: Int64
    /// Catalog size.
    var logicalSize: Int64
    /// Whether `size` came from allocated size.
    var usesPhysical: Bool
    /// Volume, folder, or file.
    var kind: NodeKind
    /// Volume capacity when this draft is a volume.
    var capacity: Int64?
    /// Remaining volume space when this draft is a volume.
    var available: Int64?
    /// Whether this is the internal system disk.
    var isInternal: Bool
    /// Whether the process can read this path.
    var isReadable: Bool
    /// Volume UUID for the size cache. Empty when unknown.
    var volumeUUID: String = ""
    /// Inode for the size cache. Zero when unknown.
    var inode: UInt64 = 0
    /// Parent folder volume UUID.
    var parentVolumeUUID: String?
    /// Parent folder inode.
    var parentInode: UInt64?
}

/// Immediate children of one folder, capped for the map.
struct ImmediateListing: Sendable {
    /// Folders and files that get their own tiles.
    var nodes: [NodeDraft]
    /// Smaller leftovers rolled into "other".
    var overflow: [NodeDraft]
    /// Paths we could not read.
    var skipped: [SkippedPath]
}

/// Recursive folder walk used by `DiskScanner`.
enum DirectoryWalk {
    /// Max immediate children we keep as their own tiles. The rest become "other".
    /// The map cannot label more than this in one viewport anyway.
    static let immediateChildLimit = 80

    /// Names we never enter. These are system bookkeeping, not user files.
    static let skipNames: Set<String> = [
        ".fseventsd",
        ".Spotlight-V100",
        ".TemporaryItems",
        ".Trashes",
        ".Trash",
        ".DocumentRevisions-V100",
        ".PKInstallSandboxManager",
        ".MobileBackups",
        ".vol",
        ".nofollow",
        ".resolve",
    ]

    /// Measures `url` and every folder under it.
    ///
    /// `emit` is called for each directory when its size is known (children first, then the parent).
    ///
    /// - Throws: `CancellationError` when the task or cancel flag stops the walk.
    static func measure(
        url: URL,
        parent: URL?,
        volumeRoot: URL,
        kind: NodeKind,
        gate: WalkGate,
        shouldCancel: @escaping @Sendable () -> Bool,
        emit: @escaping @Sendable (NodeDraft) async -> Void
    ) async throws -> (node: NodeDraft, skipped: [SkippedPath]) {
        try await walk(
            url: url,
            parent: parent,
            volumeRoot: volumeRoot,
            kind: kind,
            depth: 0,
            gate: gate,
            shouldCancel: shouldCancel,
            emit: emit,
            descendPackages: false
        )
    }

    /// Measures a bundle (.app) by walking its contents.
    ///
    /// The main disk scan treats packages as files, so Slack.app would
    /// otherwise show as a 96-byte directory inode. Applications needs the
    /// real tree size. Nested frameworks are included.
    static func measureBundle(
        url: URL,
        shouldCancel: @escaping @Sendable () -> Bool = { false }
    ) async throws -> NodeDraft {
        let gate = WalkGate(limit: 4)
        let parent = url.deletingLastPathComponent()
        let result = try await walk(
            url: url,
            parent: parent.path == url.path ? nil : parent,
            volumeRoot: URL(fileURLWithPath: "/"),
            kind: .folder,
            depth: 0,
            gate: gate,
            shouldCancel: shouldCancel,
            emit: { _ in },
            descendPackages: true
        )
        return result.node
    }

    private static func walk(
        url: URL,
        parent: URL?,
        volumeRoot: URL,
        kind: NodeKind,
        depth: Int,
        gate: WalkGate,
        shouldCancel: @escaping @Sendable () -> Bool,
        emit: @escaping @Sendable (NodeDraft) async -> Void,
        descendPackages: Bool
    ) async throws -> (node: NodeDraft, skipped: [SkippedPath]) {
        try Task.checkCancellation()
        if shouldCancel() {
            throw CancellationError()
        }

        // Hold a slot only while this folder is listing. Waiting on children
        // with the slot still taken deadlocks the gate.
        let listing = try await gate.withSlot {
            try listFolder(
                url: url,
                parent: parent,
                volumeRoot: volumeRoot,
                kind: kind,
                depth: depth,
                descendPackages: descendPackages
            )
        }

        switch listing {
        case .finished(let node, let skipped, let shouldEmit):
            if shouldEmit {
                await emit(node)
            }
            return (node, skipped)
        case .needsChildren(let dirs, var totalPhysical, var totalLogical, var usedPhysical, var skipped):
            let dirResults: [(NodeDraft, [SkippedPath])] = try await withThrowingTaskGroup(
                of: (NodeDraft, [SkippedPath]).self
            ) { group in
                for dir in dirs {
                    group.addTask {
                        try Task.checkCancellation()
                        return try await walk(
                            url: dir,
                            parent: url,
                            volumeRoot: volumeRoot,
                            kind: .folder,
                            depth: depth + 1,
                            gate: gate,
                            shouldCancel: shouldCancel,
                            emit: emit,
                            descendPackages: descendPackages
                        )
                    }
                }
                var collected: [(NodeDraft, [SkippedPath])] = []
                for try await result in group {
                    collected.append(result)
                }
                return collected
            }

            for (childNode, childSkipped) in dirResults {
                totalPhysical += childNode.size
                totalLogical += childNode.logicalSize
                usedPhysical = usedPhysical || childNode.usesPhysical
                skipped.append(contentsOf: childSkipped)
            }

            let node = draft(
                url, parent: parent, size: totalPhysical, logical: totalLogical,
                physical: usedPhysical, kind: kind, readable: true
            )
            await emit(node)
            return (node, skipped)
        }
    }

    /// Result of listing one folder without walking its subfolders.
    private enum FolderListing: Sendable {
        case finished(node: NodeDraft, skipped: [SkippedPath], shouldEmit: Bool)
        case needsChildren(
            dirs: [URL],
            physical: Int64,
            logical: Int64,
            usedPhysical: Bool,
            skipped: [SkippedPath]
        )
    }

    /// Reads `url` and its immediate files. Does not recurse.
    private static func listFolder(
        url: URL,
        parent: URL?,
        volumeRoot: URL,
        kind: NodeKind,
        depth: Int,
        descendPackages: Bool
    ) throws -> FolderListing {
        let keys: Set<URLResourceKey> = resourceKeys
        let values: URLResourceValues
        do {
            values = try url.resourceValues(forKeys: keys)
        } catch {
            return .finished(
                node: blank(url, parent: parent, kind: kind, readable: false),
                skipped: [SkippedPath(url: url, reason: SkippedPath.classify(url: url, error: error))],
                shouldEmit: true
            )
        }

        if values.isSymbolicLink == true {
            return .finished(
                node: blank(url, parent: parent, kind: .file, readable: true),
                skipped: [],
                shouldEmit: false
            )
        }

        let isPackage = values.isPackage == true
        let isDir = values.isDirectory == true && (!isPackage || descendPackages)
        if !isDir {
            let (physical, logical, usedPhysical) = fileSizes(values)
            return .finished(
                node: draft(
                    url, parent: parent, size: physical, logical: logical,
                    physical: usedPhysical, kind: .file, readable: true
                ),
                skipped: [],
                shouldEmit: false
            )
        }

        if depth > 0, isOtherVolume(url, volumeRoot: volumeRoot, values: values) {
            return .finished(
                node: blank(url, parent: parent, kind: .folder, readable: false),
                skipped: [SkippedPath(url: url, reason: "other volume")],
                shouldEmit: true
            )
        }

        // Sealed system: show a tile, do not spend the whole scan inside it.
        if url.path == "/System" {
            let sys = shallowSize(url)
            return .finished(
                node: draft(
                    url, parent: parent, size: sys.physical, logical: sys.logical,
                    physical: sys.usedPhysical, kind: .folder, readable: true
                ),
                skipped: [],
                shouldEmit: true
            )
        }

        let fm = FileManager()
        let children: [URL]
        do {
            children = try fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: Array(keys),
                options: []
            )
        } catch {
            return .finished(
                node: blank(url, parent: parent, kind: kind, readable: false),
                skipped: [SkippedPath(url: url, reason: SkippedPath.classify(url: url, error: error))],
                shouldEmit: true
            )
        }

        var skipped: [SkippedPath] = []
        var totalPhysical: Int64 = 0
        var totalLogical: Int64 = 0
        var usedPhysical = false
        var dirs: [URL] = []

        for child in children {
            try Task.checkCancellation()
            let name = child.lastPathComponent
            if skipNames.contains(name) { continue }
            if depth == 0 && (name == "Volumes" || name == "dev" || name == "cores") { continue }

            guard let childValues = try? child.resourceValues(forKeys: keys) else {
                skipped.append(SkippedPath(url: child, reason: SkippedPath.classify(url: child)))
                continue
            }
            if childValues.isSymbolicLink == true { continue }
            let childIsPackage = childValues.isPackage == true
            let childIsDir = childValues.isDirectory == true && (!childIsPackage || descendPackages)
            if childIsDir {
                dirs.append(child)
            } else {
                let (p, l, phys) = fileSizes(childValues)
                totalPhysical += p
                totalLogical += l
                usedPhysical = usedPhysical || phys
            }
        }

        return .needsChildren(
            dirs: dirs,
            physical: totalPhysical,
            logical: totalLogical,
            usedPhysical: usedPhysical,
            skipped: skipped
        )
    }

    /// Immediate files plus child folder URLs, using allocated size for files.
    ///
    /// - Throws: `CancellationError` when the calling task is cancelled.
    static func measureImmediate(url: URL) throws -> (
        filesPhysical: Int64,
        filesLogical: Int64,
        directories: [URL],
        skipped: [SkippedPath]
    ) {
        switch try listFolder(
            url: url,
            parent: url.deletingLastPathComponent(),
            volumeRoot: url,
            kind: .folder,
            depth: 1,
            descendPackages: false
        ) {
        case .finished:
            return (0, 0, [], [])
        case .needsChildren(let dirs, let physical, let logical, _, let skipped):
            return (physical, logical, dirs, skipped)
        }
    }

    /// Lists files and folders in `url` without walking deeper.
    ///
    /// - Parameter childLimit: Map cap of 80. Pass `nil` to keep every child,
    ///   which Applications needs so a 90th app is not rolled into "other".
    /// - Parameter includeHidden: When true, names that start with `.` stay in
    ///   the list. Developer junk needs `.venv` and `.build`. The map still
    ///   hides them in `displayChildren`.
    static func listImmediate(
        url: URL,
        childLimit: Int? = immediateChildLimit,
        includeHidden: Bool = false
    ) -> ImmediateListing {
        let fm = FileManager()
        // Cheap keys only. Allocated size on every file in Downloads is what
        // froze the window on double-click.
        let children: [URL]
        do {
            children = try fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey, .nameKey],
                options: []
            )
        } catch {
            return ImmediateListing(
                nodes: [],
                overflow: [],
                skipped: [SkippedPath(url: url, reason: SkippedPath.classify(url: url, error: error))]
            )
        }

        var nodes: [NodeDraft] = []
        var skipped: [SkippedPath] = []
        let cheapKeys: Set<URLResourceKey> = [
            .isDirectoryKey, .isSymbolicLinkKey, .isPackageKey, .nameKey, .fileSizeKey,
        ]
        for child in children {
            let name = child.lastPathComponent
            if skipNames.contains(name) { continue }
            if !includeHidden, name.hasPrefix(".") { continue }
            if url.path == "/" && (name == "Volumes" || name == "dev" || name == "cores") { continue }
            guard let values = try? child.resourceValues(forKeys: cheapKeys) else {
                skipped.append(SkippedPath(url: child, reason: SkippedPath.classify(url: child)))
                continue
            }
            if values.isSymbolicLink == true { continue }
            let isPackage = values.isPackage == true
            let isDir = values.isDirectory == true && !isPackage
            if isDir {
                nodes.append(blank(child, parent: url, kind: .folder, readable: true))
            } else {
                let (p, l, phys) = fileSizes(values)
                nodes.append(
                    draft(child, parent: url, size: p, logical: l, physical: phys, kind: .file, readable: true)
                )
            }
        }
        let split = capping(nodes, limit: childLimit)
        return ImmediateListing(nodes: split.keep, overflow: split.overflow, skipped: skipped)
    }

    /// Keeps the largest folders, then the largest files, up to `limit`.
    private static func capping(
        _ nodes: [NodeDraft],
        limit: Int?
    ) -> (keep: [NodeDraft], overflow: [NodeDraft]) {
        guard let limit else {
            return (nodes, [])
        }
        let folders = nodes.filter { $0.kind != .file }.sorted { $0.size > $1.size }
        let files = nodes.filter { $0.kind == .file }.sorted { $0.size > $1.size }
        if folders.count >= limit {
            return (Array(folders.prefix(limit - 1)), Array(folders.dropFirst(limit - 1)) + files)
        }
        let room = limit - folders.count
        if files.count <= room {
            return (folders + files, [])
        }
        return (folders + Array(files.prefix(room)), Array(files.dropFirst(room)))
    }

    private static let resourceKeys: Set<URLResourceKey> = [
        .isDirectoryKey,
        .isRegularFileKey,
        .isSymbolicLinkKey,
        .isPackageKey,
        .isVolumeKey,
        .fileSizeKey,
        .fileAllocatedSizeKey,
        .totalFileSizeKey,
        .totalFileAllocatedSizeKey,
        .nameKey,
        .volumeUUIDStringKey,
    ]

    static func fileSizes(_ values: URLResourceValues) -> (Int64, Int64, Bool) {
        let logical = Int64(values.totalFileSize ?? values.fileSize ?? 0)
        if let allocated = values.totalFileAllocatedSize ?? values.fileAllocatedSize {
            return (Int64(allocated), logical == 0 ? Int64(allocated) : logical, true)
        }
        return (logical, logical, false)
    }

    private static func shallowSize(_ url: URL) -> (physical: Int64, logical: Int64, usedPhysical: Bool) {
        if let values = try? url.resourceValues(forKeys: resourceKeys) {
            return fileSizes(values)
        }
        return (0, 0, false)
    }

    private static func isOtherVolume(_ url: URL, volumeRoot: URL, values: URLResourceValues) -> Bool {
        guard let rootValues = try? volumeRoot.resourceValues(forKeys: [.volumeUUIDStringKey]) else {
            return false
        }
        if let a = values.volumeUUIDString, let b = rootValues.volumeUUIDString {
            return a != b
        }
        return false
    }

    private static func blank(_ url: URL, parent: URL?, kind: NodeKind, readable: Bool) -> NodeDraft {
        draft(url, parent: parent, size: 0, logical: 0, physical: false, kind: kind, readable: readable)
    }

    private static func draft(
        _ url: URL,
        parent: URL?,
        size: Int64,
        logical: Int64,
        physical: Bool,
        kind: NodeKind,
        readable: Bool
    ) -> NodeDraft {
        let name: String
        if url.path == "/" {
            name = url.lastPathComponent.isEmpty ? "Macintosh HD" : url.lastPathComponent
        } else {
            name = url.lastPathComponent
        }
        let identity = FileIdentity.record(for: url)
        let parentIdentity = parent.flatMap { FileIdentity.record(for: $0) }
        return NodeDraft(
            url: url,
            parentURL: parent,
            name: name,
            size: size,
            logicalSize: logical,
            usesPhysical: physical,
            kind: kind,
            capacity: nil,
            available: nil,
            isInternal: false,
            isReadable: readable,
            volumeUUID: identity?.volumeUUID ?? "",
            inode: identity?.inode ?? 0,
            parentVolumeUUID: parentIdentity?.volumeUUID,
            parentInode: parentIdentity?.inode
        )
    }
}

/// Caps how many folder walks run at once. Too many open directories waste RAM.
actor WalkGate {
    private var running = 0
    private let limit: Int
    private var waiters: [CheckedContinuation<Void, Never>] = []

    /// Creates a gate that allows `limit` concurrent walks.
    init(limit: Int) { self.limit = limit }

    /// Waits until a slot is free, then takes it.
    func enter() async {
        if running >= limit {
            await withCheckedContinuation { waiters.append($0) }
        }
        running += 1
    }

    /// Releases a slot.
    func leave() {
        running -= 1
        if running < limit, !waiters.isEmpty {
            waiters.removeFirst().resume()
        }
    }

    /// Runs `work` while holding one listing slot, then releases it.
    func withSlot<Result: Sendable>(_ work: @Sendable () throws -> Result) async throws -> Result {
        await enter()
        do {
            let result = try work()
            leave()
            return result
        } catch {
            leave()
            throw error
        }
    }
}
