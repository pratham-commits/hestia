// App-wide state: which job is open, where we are in the map, scan results.
// Swift note: `@MainActor` means this class is only touched from the UI thread.

internal import Foundation
internal import Observation

/// Sidebar job. Only storage is implemented in milestone 1.
enum JobSection: String, CaseIterable, Identifiable, Sendable {
    case storage
    case applications
    case leftovers
    case largeFiles
    case developer
    case homebrew
    case plugins

    /// Stable identity for `ForEach`.
    var id: String { rawValue }

    /// Sidebar label.
    var title: String {
        switch self {
        case .storage: return "Storage map"
        case .applications: return "Applications"
        case .leftovers: return "Leftovers"
        case .largeFiles: return "Large files"
        case .developer: return "Developer junk"
        case .homebrew: return "Homebrew"
        case .plugins: return "Plugins and services"
        }
    }

    /// Shrine glyph for this job.
    var icon: ShrineIcon {
        switch self {
        case .storage: return .tiles
        case .applications: return .shrine
        case .leftovers: return .ghost
        case .largeFiles: return .pages
        case .developer: return .tablets
        case .homebrew: return .mug
        case .plugins: return .plaque
        }
    }

    /// Whether this milestone implements the job.
    var isBuilt: Bool { self == .storage }
}

/// Map versus Finder-style list.
enum StorageViewMode: String, Sendable {
    case map
    case list
}

/// Observable window state. Lives on the main actor.
@MainActor
@Observable
final class AppState {
    /// Selected sidebar job.
    var job: JobSection = .storage
    /// Map or list in the storage pane.
    var viewMode: StorageViewMode = .map
    /// Whether Full Disk Access currently succeeds.
    var hasFullDiskAccess: Bool
    /// True after the user continues without Full Disk Access, or after they
    /// have already finished the first-run Full Disk Access screen.
    var dismissedFDAGate: Bool
    /// Current walk status.
    var scanPhase: ScanPhase = .idle
    /// Folders the walker could not read.
    var skipped: [SkippedPath] = []
    /// Mounted disks, internal first.
    var volumes: [VolumeDraft] = []
    /// Folder we have entered by double-click.
    var currentURL: URL
    /// Map tiles nested open. Does not change `currentURL`.
    var nested: Set<URL> = []
    /// List rows expanded under the current folder.
    var listOpen: Set<URL> = []
    /// Tile or row shown in the inspect bar.
    var selectedURL: URL?
    /// Increments a few times per second while the scan fills the tree.
    ///
    /// - Complexity: O(1) to read. Views should read this so they refresh
    ///   when ignored node storage changes.
    var treeRevision = 0
    /// Folders whose immediate children are being listed right now.
    var listingFolders: Set<URL> = []

    @ObservationIgnored private var nodes: [URL: FileNode] = [:]
    @ObservationIgnored private var childrenOf: [URL: [URL]] = [:]
    @ObservationIgnored private var scanner: DiskScanner?
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var lastPublish = Date.distantPast
    @ObservationIgnored private var scanGeneration = 0
    /// Whether the in-flight walk started with Full Disk Access already on.
    @ObservationIgnored private var scanBeganWithFullDiskAccess = false
    /// Folders we already listed at this scan generation.
    @ObservationIgnored private var listedFolders: Set<URL> = []

    /// Creates idle state and checks Full Disk Access.
    init() {
        let granted = FullDiskAccess.isGranted()
        hasFullDiskAccess = granted
        dismissedFDAGate = granted || FullDiskAccess.didFinishSetup
        if granted {
            FullDiskAccess.markSetupFinished()
        }
        currentURL = HestiaURLs.volumes
    }

    /// Whether the first-run permission screen should fill the window.
    var isShowingFullDiskAccessGate: Bool {
        !hasFullDiskAccess && !dismissedFDAGate
    }

    /// Whether totals must not be presented as a finished map.
    var isScanPartial: Bool {
        !hasFullDiskAccess || !scanBeganWithFullDiskAccess || scanPhase == .incomplete
    }

    /// Whether the folder on screen is still reading its immediate children.
    var isListingCurrent: Bool {
        listingFolders.contains(currentURL)
    }

    /// Internal volume, or the first volume if none is marked internal.
    var primaryVolumeURL: URL? {
        volumes.first(where: \.isInternal)?.url ?? volumes.first?.url
    }

    /// Node for the folder we have entered.
    var currentNode: FileNode? {
        _ = treeRevision
        if currentURL == HestiaURLs.volumes {
            return makeVolumesRoot()
        }
        return nodes[currentURL]
    }

    /// Immediate children of `url`, size descending.
    func children(of url: URL) -> [FileNode] {
        _ = treeRevision
        let ids = childrenOf[url] ?? []
        return ids.compactMap { nodes[$0] }.sorted { $0.size > $1.size }
    }

    /// Node stored for `url`, if the scan has produced one.
    func node(at url: URL) -> FileNode? {
        _ = treeRevision
        return nodes[url]
    }

    /// Rechecks Full Disk Access. A grant on this process never turns back off,
    /// and we do not wipe the map the user is looking at.
    func refreshFullDiskAccess() {
        guard !hasFullDiskAccess else { return }
        guard FullDiskAccess.isGranted() else { return }
        hasFullDiskAccess = true
        rememberFullDiskAccessSetup()
    }

    /// Dismisses the gate and walks what the process can already read.
    func continuePartialScan() {
        rememberFullDiskAccessSetup()
        startScan(force: true)
    }

    /// Leaves the first-run screen after the user opens System Settings.
    func noteOpenedSystemSettings() {
        rememberFullDiskAccessSetup()
        if scanPhase == .idle {
            startScan()
        }
    }

    /// Persists that the Full Disk Access screen should not return.
    private func rememberFullDiskAccessSetup() {
        dismissedFDAGate = true
        FullDiskAccess.markSetupFinished()
    }

    /// Starts a background volume walk.
    ///
    /// - Parameter force: When true, cancels an in-flight walk and starts again.
    func startScan(force: Bool = false) {
        if scanTask != nil, !force { return }
        scanTask?.cancel()
        let oldScanner = scanner
        Task { await oldScanner?.cancel() }

        nodes = [:]
        childrenOf = [:]
        skipped = []
        nested = []
        listOpen = []
        selectedURL = nil
        listingFolders = []
        listedFolders = []
        scanPhase = .scanning
        scanBeganWithFullDiskAccess = hasFullDiskAccess
        scanGeneration += 1
        let generation = scanGeneration
        treeRevision += 1

        let newScanner = DiskScanner()
        scanner = newScanner
        let isPartial = !hasFullDiskAccess
        scanTask = Task.detached { [weak self] in
            await newScanner.scanAllVolumes(isPartial: isPartial) { [weak self] event in
                await self?.apply(event, generation: generation)
            }
        }
    }

    /// Replaces the tree with a fixture so tests do not walk the real disk.
    func installTestTree(_ root: FileNode) {
        nodes = [:]
        childrenOf = [:]
        skipped = []
        nested = []
        listOpen = []
        selectedURL = nil
        scanPhase = .complete
        dismissedFDAGate = true
        hasFullDiskAccess = true
        scanBeganWithFullDiskAccess = true
        add(root, parent: nil)
        currentURL = root.url
        treeRevision += 1
    }

    /// Switches Map | List, keeping the folder except at the volume root.
    func setView(_ mode: StorageViewMode) {
        if mode == viewMode { return }
        if mode == .list, let primary = primaryVolumeURL, currentURL == primary {
            currentURL = HestiaURLs.volumes
        } else if mode == .map, currentURL == HestiaURLs.volumes, let primary = primaryVolumeURL {
            currentURL = primary
        }
        viewMode = mode
        nested = []
        selectedURL = nil
    }

    /// Nests children inside the tile. Does not navigate.
    func nest(_ node: FileNode) {
        remember(node)
        selectedURL = node.url
        guard node.isDirectory else { return }
        nested.insert(node.url)
        revealImmediateChildren(of: node.url, prefetchNextLevel: true)
    }

    /// Enters `node` as the current folder.
    func enter(_ node: FileNode) {
        remember(node)
        enter(node.url)
    }

    /// Collapses a nested tile and any nested descendants.
    func collapse(_ url: URL) {
        nested.remove(url)
        nested = nested.filter { !isUnder($0, parent: url) }
    }

    /// Makes `url` the current folder and clears nest/list expansion.
    func enter(_ url: URL) {
        guard url != HestiaURLs.volumes else {
            currentURL = url
            nested = []
            listOpen = []
            selectedURL = nil
            return
        }
        guard let node = nodes[url], node.isDirectory else { return }
        currentURL = url
        nested = []
        listOpen = []
        selectedURL = nil
        revealImmediateChildren(of: url, prefetchNextLevel: true)
    }

    /// Re-lists the open folder and prefetches one extra level.
    func refreshCurrentFolder() {
        listedFolders.remove(currentURL)
        for url in nested {
            listedFolders.remove(url)
        }
        revealImmediateChildren(of: currentURL, prefetchNextLevel: true, force: true)
        for url in nested {
            revealImmediateChildren(of: url, prefetchNextLevel: false, force: true)
        }
    }

    /// Moves up one folder.
    func goBack() {
        guard let up = parent(of: currentURL) else { return }
        enter(up)
    }

    /// Expands or collapses a list row without changing the current folder.
    func toggleListExpansion(of url: URL) {
        selectedURL = url
        guard let node = nodes[url], node.isDirectory else { return }
        if listOpen.contains(url) {
            listOpen.remove(url)
            listOpen = listOpen.filter { !isUnder($0, parent: url) }
        } else {
            listOpen.insert(url)
            revealImmediateChildren(of: url, prefetchNextLevel: true)
        }
    }

    /// Parent folder for Back, or `nil` at the top of this view.
    func parent(of url: URL) -> URL? {
        if url == HestiaURLs.volumes { return nil }
        if let primary = primaryVolumeURL, url == primary {
            return viewMode == .list ? HestiaURLs.volumes : nil
        }
        if nodes[url] != nil, let parent = storedParent(of: url) {
            return parent
        }
        let parent = url.deletingLastPathComponent()
        if parent.path == url.path { return nil }
        return parent
    }

    /// Breadcrumb from the top of this view down to the current folder.
    ///
    /// - Complexity: O(depth).
    func breadcrumbs() -> [(name: String, url: URL)] {
        var rows: [(name: String, url: URL)] = []
        var url: URL? = currentURL
        var guardCount = 0
        while let here = url, guardCount < 32 {
            guardCount += 1
            if here == HestiaURLs.volumes {
                rows.append((name: "Volumes", url: here))
                break
            }
            let name = nodes[here]?.name ?? here.lastPathComponent
            rows.append((name: name, url: here))
            url = parent(of: here)
            if url == here { break }
        }
        return rows.reversed()
    }

    /// Inserts `node` and its children under `parent`.
    private func add(_ node: FileNode, parent: URL?) {
        nodes[node.url] = node
        if let parent {
            var kids = childrenOf[parent] ?? []
            if !kids.contains(node.url) { kids.append(node.url) }
            childrenOf[parent] = kids
        }
        for child in node.children {
            add(child, parent: node.url)
        }
    }

    /// Stored parent URL for `url`.
    private func storedParent(of url: URL) -> URL? {
        for (parent, kids) in childrenOf where kids.contains(url) {
            return parent
        }
        return nil
    }

    /// Whether `child` sits under `parent` in the path tree.
    private func isUnder(_ child: URL, parent: URL) -> Bool {
        if parent == HestiaURLs.volumes { return child != parent }
        return child.path.hasPrefix(parent.path + "/")
    }

    /// Applies `event` when it belongs to the in-flight scan.
    private func apply(_ event: ScanEvent, generation: Int) {
        guard generation == scanGeneration else { return }
        apply(event)
    }

    /// Merges one scanner event into the tree.
    private func apply(_ event: ScanEvent) {
        switch event {
        case .volumes(let list):
            volumes = list
            for volume in list {
                upsert(
                    FileNode(
                        url: volume.url,
                        name: volume.name,
                        size: volume.used,
                        logicalSize: volume.used,
                        usesPhysicalSize: true,
                        kind: .volume,
                        capacity: volume.capacity,
                        available: volume.available,
                        isInternal: volume.isInternal,
                        isReadable: true,
                        isRollup: false,
                        children: []
                    ),
                    parent: HestiaURLs.volumes
                )
            }
            if currentURL == HestiaURLs.volumes, viewMode == .map, let primary = primaryVolumeURL {
                currentURL = primary
                revealImmediateChildren(of: primary, prefetchNextLevel: true)
            }
        case .node(let draft):
            upsert(makeFileNode(from: draft), parent: draft.parentURL)
        case .skipped(let path):
            if !skipped.contains(path) { skipped.append(path) }
        case .volumeFinished(_, let extra):
            for path in extra where !skipped.contains(path) {
                skipped.append(path)
            }
            publishTree()
        case .finished(let isPartial):
            scanPhase = isPartial || !hasFullDiskAccess ? .incomplete : .complete
            publishTree()
        }
    }

    /// Lists files and folders in `url`. When `prefetchNextLevel` is true,
    /// each child folder is listed in the background so the next click is ready.
    private func revealImmediateChildren(
        of url: URL,
        prefetchNextLevel: Bool,
        force: Bool = false
    ) {
        if url == HestiaURLs.volumes { return }
        if !force, listedFolders.contains(url) {
            if prefetchNextLevel {
                prefetchChildFolders(of: url)
            }
            return
        }
        listingFolders.insert(url)
        publishTree()
        let generation = scanGeneration
        let shouldPrefetch = prefetchNextLevel
        Task.detached(priority: .userInitiated) { [weak self] in
            let listing = DirectoryWalk.listImmediate(url: url)
            await self?.applyListing(listing, parent: url, generation: generation, prefetchNextLevel: shouldPrefetch)
        }
    }

    /// Merges a capped directory listing into the tree on the main actor.
    private func applyListing(
        _ listing: ImmediateListing,
        parent: URL,
        generation: Int,
        prefetchNextLevel: Bool
    ) {
        guard generation == scanGeneration else { return }
        for draft in listing.nodes {
            upsert(makeFileNode(from: draft), parent: draft.parentURL ?? parent, publishes: false)
        }
        if !listing.overflow.isEmpty {
            let leftovers = listing.overflow.map { makeFileNode(from: $0) }
            let rollup = FileNode.makeRollup(named: "other", parent: parent, nodes: leftovers)
            remember(rollup)
            upsert(rollup, parent: parent, publishes: false)
        }
        listedFolders.insert(parent)
        listingFolders.remove(parent)
        publishTree()
        if prefetchNextLevel {
            prefetchChildFolders(of: parent)
        }
    }

    /// Lists each visible child folder once, without going deeper.
    private func prefetchChildFolders(of url: URL) {
        let folders = children(of: url).filter { $0.isDirectory && !$0.isRollup }
        for folder in folders.prefix(32) {
            if listedFolders.contains(folder.url) || listingFolders.contains(folder.url) {
                continue
            }
            revealImmediateChildren(of: folder.url, prefetchNextLevel: false)
        }
    }

    /// Builds a `FileNode` from a scanner draft.
    private func makeFileNode(from draft: NodeDraft) -> FileNode {
        FileNode(
            url: draft.url,
            name: draft.name,
            size: draft.size,
            logicalSize: draft.logicalSize,
            usesPhysicalSize: draft.usesPhysical,
            kind: draft.kind,
            capacity: draft.capacity,
            available: draft.available,
            isInternal: draft.isInternal,
            isReadable: draft.isReadable,
            isRollup: false,
            children: []
        )
    }

    /// Stores a rollup node so nest/enter can find it.
    private func remember(_ node: FileNode) {
        if node.isRollup {
            nodes[node.url] = node
            childrenOf[node.url] = node.children.map(\.url)
            for child in node.children {
                nodes[child.url] = child
            }
        }
    }

    /// Inserts or updates `node` under `parent`.
    private func upsert(_ node: FileNode, parent: URL?, publishes: Bool = true) {
        var stored = node
        if let old = nodes[node.url] {
            if stored.size == 0, old.size > 0 { stored.size = old.size }
            if stored.capacity == nil { stored.capacity = old.capacity }
            if stored.available == nil { stored.available = old.available }
            if !stored.isInternal { stored.isInternal = old.isInternal }
        }
        let isNew = nodes[stored.url] == nil
        nodes[stored.url] = stored
        var addedChild = false
        if let parent {
            var kids = childrenOf[parent] ?? []
            if !kids.contains(stored.url) {
                kids.append(stored.url)
                childrenOf[parent] = kids
                addedChild = true
            }
        }
        guard publishes else { return }
        // New tiles must show immediately. Size-only updates stay throttled so
        // a deep walk cannot flood SwiftUI.
        if isNew || addedChild {
            lastPublish = Date()
            publishTree()
            return
        }
        let now = Date()
        if now.timeIntervalSince(lastPublish) > 0.2 {
            lastPublish = now
            publishTree()
        }
    }

    /// Bumps `treeRevision` so SwiftUI redraws.
    private func publishTree() {
        treeRevision += 1
    }

    /// Synthetic root whose children are the mounted volumes.
    private func makeVolumesRoot() -> FileNode {
        let used = volumes.reduce(Int64(0)) { $0 + $1.used }
        let cap = volumes.reduce(Int64(0)) { $0 + $1.capacity }
        return FileNode(
            url: HestiaURLs.volumes,
            name: "Volumes",
            size: used,
            logicalSize: used,
            usesPhysicalSize: true,
            kind: .folder,
            capacity: cap == 0 ? nil : cap,
            available: nil,
            isInternal: true,
            isReadable: true,
            isRollup: false,
            children: []
        )
    }
}
