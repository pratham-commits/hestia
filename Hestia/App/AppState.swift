// App-wide state: which job is open, where we are in the map, scan results.
// Swift note: `@MainActor` means this class is only touched from the UI thread.

internal import AppKit
internal import CoreServices
internal import Foundation
internal import Observation

/// Sidebar job. Storage map and Applications are live; the rest are placeholders.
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
    var isBuilt: Bool { true }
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
    /// Unique skipped folders for the storage-map checklist.
    var skippedChecklist: [SkippedPath] { SkippedPath.checklist(skipped, under: currentURL) }
    /// False so the unread list does not cover the map on first paint.
    var skippedListExpanded = false
    /// Short “Copied path” line after the storage crumbs copy a POSIX path.
    var copiedPathNotice: String?
    @ObservationIgnored private var copiedPathNoticeTask: Task<Void, Never>?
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
    /// True while clicks toggle selection instead of nest/expand.
    var isSelecting = false
    /// Paths highlighted for a multi-item Trash.
    var selectedURLs: Set<URL> = []
    /// Paths waiting on the Trash preview sheet. Nil when the sheet is closed.
    var trashPreview: [TrashItem] = []
    /// True while the deletion service is moving files.
    var trashBusy = false
    /// Failure copy shown on the preview sheet.
    var trashError: String?
    /// Increments a few times per second while the scan fills the tree.
    ///
    /// - Complexity: O(1) to read. Views should read this so they refresh
    ///   when ignored node storage changes.
    var treeRevision = 0
    /// Folders whose immediate children are being listed right now.
    var listingFolders: Set<URL> = []
    /// App bundles currently being measured for a real on-disk size.
    var measuringAppURLs: Set<URL> = []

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
    /// On-disk folder sizes. Opened when a scan starts.
    @ObservationIgnored private var sizeCache: SizeCache?
    /// Live FSEvents mailbox. Nil during the first full walk.
    @ObservationIgnored private var changeStream: FolderChangeStream?
    /// True when this launch hydrated a finished cache and skipped the wait.
    @ObservationIgnored private var loadedCompleteCache = false
    /// Folders FSEvents marked dirty.
    @ObservationIgnored private var dirtyURLs: Set<URL> = []
    /// Dirty folders that need a subtree walk.
    @ObservationIgnored private var dirtyMustScan: Set<URL> = []
    /// Debounced dirty refresh.
    @ObservationIgnored private var dirtyTask: Task<Void, Never>?
    /// Highest FSEvents id seen since the last persist.
    @ObservationIgnored private var pendingEventID: UInt64 = 0
    /// App bundles whose size we already applied this scan.
    @ObservationIgnored private var measuredAppURLs: Set<URL> = []
    /// Background bundle-size walk for the Applications job.
    @ObservationIgnored private var appSizeTask: Task<Void, Never>?
    /// Owner map. Rebuilt only when Application folder children change.
    @ObservationIgnored private var cachedOwnershipIndex = OwnershipIndex.empty
    /// Signature of Application folder children used to build the owner map.
    /// `nil` means we have not built it yet.
    @ObservationIgnored private var ownershipSignature: Int?
    /// `treeRevision` last hashed for the owner map. Skip the hash while it
    /// matches so tile paint does not re-list Application folders.
    @ObservationIgnored private var ownershipTreeRevision: Int = -1
    /// Large files list from the tree plus a bounded disk walk.
    var largeFiles: [LargeFile] = []
    /// True while the Large files walk is running.
    var isListingLargeFiles = false
    /// Developer junk rows from known paths and named folders.
    var developerJunk: [DeveloperJunkHit] = []
    /// True while the Developer junk walk is running.
    var isListingDeveloperJunk = false
    /// Homebrew packages from `brew list`.
    var homebrewPackages: [HomebrewPackage] = []
    /// `brew --prefix`.
    var homebrewPrefix: URL = HomebrewCatalog.defaultPrefix
    /// Why `brew list` failed, if it did.
    var homebrewError: String?
    /// True while `brew list` is running.
    var isListingHomebrew = false
    /// Homebrew or Docker command waiting on the preview sheet.
    var commandPreview: ExternalCommand?
    /// True while the external command is running.
    var commandBusy = false
    /// Failure copy shown on the command sheet.
    var commandError: String?
    /// True after the first confirm, before Run.
    var commandAwaitingSecondConfirm = false
    /// Extra checkbox for Homebrew `--zap` and Docker `--volumes`.
    var commandAcknowledgedExtra = false
    /// Unused Docker objects listed on a prune sheet.
    var commandReclaimItems: [DockerReclaimItem] = []
    /// Checked Docker prune rows.
    var commandIncludedIDs: Set<String> = []
    /// True while `docker` is listing unused objects.
    var isListingCommandReclaim = false
    /// User opened System Settings from the first-run Full Disk Access screen.
    var openedFDASettings = false
    @ObservationIgnored private var largeFilesTask: Task<Void, Never>?
    @ObservationIgnored private var developerJunkTask: Task<Void, Never>?
    @ObservationIgnored private var homebrewTask: Task<Void, Never>?
    @ObservationIgnored private var commandReclaimTask: Task<Void, Never>?
    @ObservationIgnored private var commandReclaimGeneration = 0

    /// Folders written during the first scan. For the wait screen.
    var scanFolderCount = 0
    /// Path currently being measured. For the wait screen.
    var scanProgressPath = ""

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
        FullDiskAccess.shouldShowFirstRunGate(
            granted: hasFullDiskAccess,
            setupFinished: dismissedFDAGate
        )
    }

    /// Whether totals must not be presented as a finished map.
    var isScanPartial: Bool {
        !hasFullDiskAccess || !scanBeganWithFullDiskAccess || scanPhase == .incomplete
    }

    /// Whether the first-launch wait should fill the window.
    var isAwaitingInitialScan: Bool {
        scanPhase == .scanning && !loadedCompleteCache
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
        let ids = childrenOf[storedURL(matching: url) ?? url] ?? []
        return ids.compactMap { nodes[$0] }.sorted { $0.size > $1.size }
    }

    /// Stored URL that is the same path as `url`, if the tree already has it.
    ///
    /// `URL(fileURLWithPath:isDirectory:)` adds a trailing slash when the
    /// folder is missing on disk. Tests and `~/Applications` can then miss
    /// the node keyed without that slash.
    private func storedURL(matching url: URL) -> URL? {
        if nodes[url] != nil || childrenOf[url] != nil { return url }
        let path = ApplicationCatalog.normalizedPath(url)
        if let key = nodes.keys.first(where: { ApplicationCatalog.normalizedPath($0) == path }) {
            return key
        }
        return childrenOf.keys.first { ApplicationCatalog.normalizedPath($0) == path }
    }

    /// Children shown on the map and list, largest first. Drops duplicate
    /// paths, hidden names, and empty Unix plumbing so labels have room.
    func displayChildren(of url: URL) -> [FileNode] {
        var seenPaths: Set<String> = []
        var seenNames: Set<String> = []
        var kept: [FileNode] = []
        let isVolumeRoot = nodes[url]?.kind == .volume || url.path == "/"
        let plumbing = ["Volumes", "dev", "cores", "tmp", "sbin", "bin"]
        for node in children(of: url) {
            if node.isRollup {
                kept.append(node)
                continue
            }
            if DirectoryWalk.skipNames.contains(node.name) { continue }
            if node.name.hasPrefix(".") { continue }
            if isVolumeRoot, plumbing.contains(node.name) { continue }
            if isVolumeRoot, node.size < 1_000_000 { continue }
            if node.size <= 0 { continue }
            // Firmlinks list the same folder twice (`/sbin` and
            // `/Volumes/Macintosh HD/sbin`). Keep the first, larger one.
            let resolved = node.url.resolvingSymlinksInPath().standardizedFileURL.path
            if seenPaths.contains(resolved) { continue }
            if seenNames.contains(node.name) { continue }
            seenPaths.insert(resolved)
            seenNames.insert(node.name)
            kept.append(node)
        }
        return kept.sorted { $0.size > $1.size }
    }

    /// Node stored for `url`, if the scan has produced one.
    func node(at url: URL) -> FileNode? {
        _ = treeRevision
        if let node = nodes[url] { return node }
        guard let key = storedURL(matching: url) else { return nil }
        return nodes[key]
    }

    /// Rechecks Full Disk Access. A grant on this process never turns back off,
    /// and we do not wipe the map the user is looking at.
    func refreshFullDiskAccess() {
        guard !hasFullDiskAccess else { return }
        guard FullDiskAccess.isGranted() else { return }
        hasFullDiskAccess = true
        rememberFullDiskAccessSetup()
        if scanPhase == .idle {
            startScan()
        }
    }

    /// Dismisses the gate and walks what the process can already read.
    func continuePartialScan() {
        rememberFullDiskAccessSetup()
        startScan(force: true)
    }

    /// Keeps the first-run screen up. Opening Settings is not a grant.
    func noteOpenedSystemSettings() {
        openedFDASettings = true
    }

    /// Persists that the Full Disk Access screen should not return.
    private func rememberFullDiskAccessSetup() {
        dismissedFDAGate = true
        FullDiskAccess.markSetupFinished()
    }

    /// Starts a background volume walk, or hydrates from a finished cache.
    ///
    /// - Parameter force: When true, cancels an in-flight walk and starts again.
    func startScan(force: Bool = false) {
        if scanTask != nil, !force { return }
        scanTask?.cancel()
        dirtyTask?.cancel()
        let oldScanner = scanner
        Task { await oldScanner?.cancel() }
        stopChangeStream()

        nodes = [:]
        childrenOf = [:]
        skipped = []
        skippedListExpanded = false
        cachedOwnershipIndex = .empty
        ownershipSignature = nil
        ownershipTreeRevision = -1
        nested = []
        listOpen = []
        selectedURL = nil
        selectedURLs = []
        isSelecting = false
        listingFolders = []
        listedFolders = []
        measuringAppURLs = []
        measuredAppURLs = []
        appSizeTask?.cancel()
        appSizeTask = nil
        loadedCompleteCache = false
        scanFolderCount = 0
        scanProgressPath = ""
        scanPhase = .scanning
        scanBeganWithFullDiskAccess = hasFullDiskAccess
        scanGeneration += 1
        treeRevision += 1

        let generation = scanGeneration
        scanTask = Task { [weak self] in
            await self?.bootstrapScan(generation: generation)
        }
    }

    /// Opens the size cache, then either hydrates or walks the disk.
    private func bootstrapScan(generation: Int) async {
        let cache: SizeCache
        do {
            cache = try SizeCache()
        } catch {
            scanPhase = .incomplete
            return
        }
        guard generation == scanGeneration else { return }
        sizeCache = cache

        let cacheComplete = cache.isComplete
        let cacheHadFDA = cache.finishedWithFullDiskAccess
        let canHydrate = cacheComplete && (cacheHadFDA || !hasFullDiskAccess)
        if canHydrate {
            loadedCompleteCache = true
            scanBeganWithFullDiskAccess = cacheHadFDA
            hydrateFromCache()
            scanPhase = cacheHadFDA && hasFullDiskAccess
                ? .complete
                : .incomplete
            startChangeStream()
            let target = currentURL == HestiaURLs.volumes
                ? (primaryVolumeURL ?? currentURL)
                : currentURL
            if viewMode == .map, let primary = primaryVolumeURL, currentURL == HestiaURLs.volumes {
                currentURL = primary
            }
            revealImmediateChildren(of: target, prefetchNextLevel: true)
            return
        }

        let newScanner = DiskScanner()
        scanner = newScanner
        let isPartial = !hasFullDiskAccess
        await newScanner.scanAllVolumes(cache: cache, isPartial: isPartial) { [weak self] event in
            await self?.apply(event, generation: generation)
        }
    }

    /// Replaces the tree with a fixture so tests do not walk the real disk.
    func installTestTree(_ root: FileNode) {
        nodes = [:]
        childrenOf = [:]
        skipped = []
        skippedListExpanded = false
        copiedPathNotice = nil
        copiedPathNoticeTask?.cancel()
        copiedPathNoticeTask = nil
        cachedOwnershipIndex = .empty
        ownershipSignature = nil
        ownershipTreeRevision = -1
        nested = []
        listOpen = []
        selectedURL = nil
        selectedURLs = []
        isSelecting = false
        scanPhase = .complete
        loadedCompleteCache = true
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
        if !isSelecting {
            selectedURLs = []
        }
    }

    /// Turns select mode on. Nest and list-expand stay as they are
    /// until this is on, or the user ⌘-clicks.
    func beginSelecting() {
        isSelecting = true
        if let url = selectedURL {
            selectedURLs.insert(url)
        }
    }

    /// Clears the multi-select set and returns to single-click nest.
    func leaveSelecting() {
        isSelecting = false
        selectedURLs = []
        selectedURL = nil
    }

    /// Clears every selected tile or row. An empty set leaves select mode
    /// so the Select button comes back.
    func deselectAll() {
        leaveSelecting()
    }

    /// Opens a sidebar job. Selection and an open Trash sheet do not follow
    /// the user into a different pane.
    func openJob(_ job: JobSection) {
        if self.job == job { return }
        cancelTrash()
        cancelCommand()
        leaveSelecting()
        selectedURL = nil
        self.job = job
        switch job {
        case .applications:
            prepareApplicationsJob()
        case .leftovers:
            prepareLeftoversJob()
        case .largeFiles:
            prepareLargeFilesJob()
        case .developer:
            prepareDeveloperJob()
        case .homebrew:
            prepareHomebrewJob()
        case .plugins:
            preparePluginsJob()
        case .storage:
            // Owner chips on the map need the Applications list. Listing
            // those three folders is read-only and cheap.
            prepareApplicationsJob()
        }
    }

    /// Lists the three Application folders from the existing tree.
    func prepareApplicationsJob() {
        for url in ApplicationCatalog.searchRoots() {
            let uncap = ApplicationCatalog.shouldListEveryChild(of: url)
            revealImmediateChildren(
                of: url,
                prefetchNextLevel: true,
                force: false,
                childLimit: uncap ? nil : DirectoryWalk.immediateChildLimit
            )
        }
        ensureAppBundleSizes()
    }

    /// Re-lists Application folders and remeasures bundles that are still missing.
    func refreshApplications() {
        measuredAppURLs = []
        measuringAppURLs = []
        appSizeTask?.cancel()
        appSizeTask = nil
        for url in ApplicationCatalog.searchRoots() {
            revealImmediateChildren(
                of: url,
                prefetchNextLevel: true,
                force: true,
                childLimit: nil
            )
            for child in children(of: url) where child.kind == .folder && !ApplicationCatalog.isApplicationBundle(child) {
                revealImmediateChildren(
                    of: child.url,
                    prefetchNextLevel: false,
                    force: true,
                    childLimit: nil
                )
            }
        }
        ensureAppBundleSizes()
    }

    /// Installed apps from the scan tree, largest first.
    ///
    /// - Complexity: O(n) in the number of children of the three
    ///   Application folders.
    var installedApps: [InstalledApp] {
        _ = treeRevision
        return ApplicationCatalog.apps(childrenOf: { children(of: $0) })
    }

    /// Longest-prefix owner map for the storage map.
    ///
    /// Rebuilt when the Applications folders' children change, not on every
    /// tile paint. Rebuilding per `owner(of:)` made the map hitch.
    var ownershipIndex: OwnershipIndex {
        refreshOwnershipIndexIfNeeded()
        return cachedOwnershipIndex
    }

    /// App that owns `url`, if an installed bundle claims it.
    func owner(of url: URL) -> FolderOwner? {
        ownershipIndex.owner(of: url)
    }

    /// Rebuilds the owner map when `/Applications` (and the other two roots)
    /// gain or lose children. Size-only updates do not rebuild it.
    private func refreshOwnershipIndexIfNeeded() {
        if ownershipTreeRevision == treeRevision { return }
        let signature = applicationChildrenSignature()
        ownershipTreeRevision = treeRevision
        if ownershipSignature == signature { return }
        cachedOwnershipIndex = OwnershipIndex.make(
            apps: ApplicationCatalog.apps(childrenOf: { children(of: $0) })
        )
        ownershipSignature = signature
    }

    /// Hash of app bundle URLs under the three Application folders.
    private func applicationChildrenSignature() -> Int {
        var hash = 0
        for root in ApplicationCatalog.searchRoots() {
            for child in children(of: root) {
                hash = hash &+ child.url.path.hashValue
                if child.isDirectory, !ApplicationCatalog.isApplicationBundle(child.url) {
                    for nested in children(of: child.url) {
                        hash = hash &+ nested.url.path.hashValue
                    }
                }
            }
        }
        return hash
    }

    /// Whether any Application folder is still listing.
    var isListingApplications: Bool {
        ApplicationCatalog.searchRoots().contains { listingFolders.contains($0) }
    }

    /// Walks `.app` bundles that the main scan stored as 96-byte files, then
    /// writes the real size into the same size cache the map uses.
    func ensureAppBundleSizes() {
        guard appSizeTask == nil else { return }
        let pending = installedApps.map(\.url).filter { url in
            !measuredAppURLs.contains(url) && !measuringAppURLs.contains(url)
        }
        guard !pending.isEmpty else { return }
        for url in pending {
            measuringAppURLs.insert(url)
        }
        let generation = scanGeneration
        appSizeTask = Task { [weak self] in
            for url in pending {
                if Task.isCancelled { break }
                guard let self else { break }
                if generation != self.scanGeneration { break }
                if let cache = self.sizeCache,
                   let row = try? cache.folder(at: url),
                   row.size > 0 {
                    self.applyAppBundleSize(url, physical: row.size, logical: row.logicalSize, generation: generation)
                    continue
                }
                let draft = try? await DirectoryWalk.measureBundle(url: url) {
                    Task.isCancelled
                }
                self.applyAppBundleSize(
                    url,
                    physical: draft?.size ?? 0,
                    logical: draft?.logicalSize ?? 0,
                    generation: generation,
                    cacheDraft: draft
                )
            }
            self?.appSizeTask = nil
            self?.ensureAppBundleSizes()
        }
    }

    /// Writes a measured bundle size onto the tree node and the size cache.
    private func applyAppBundleSize(
        _ url: URL,
        physical: Int64,
        logical: Int64,
        generation: Int,
        cacheDraft: NodeDraft? = nil
    ) {
        guard generation == scanGeneration else { return }
        measuringAppURLs.remove(url)
        measuredAppURLs.insert(url)
        if physical > 0, var node = nodes[url] {
            node.size = physical
            node.logicalSize = logical == 0 ? physical : logical
            node.usesPhysicalSize = true
            nodes[url] = node
            publishTree()
        }
        if let cache = sizeCache, let draft = cacheDraft {
            var stored = draft
            stored.kind = .folder
            if let row = CachedFolder.fromDraft(stored) {
                try? cache.upsert(row)
            }
        }
    }

    /// Lists leftover Library folders from the existing tree.
    func prepareLeftoversJob() {
        prepareApplicationsJob()
        for root in LeftoverCatalog.searchRoots() {
            revealImmediateChildren(
                of: root.url,
                prefetchNextLevel: false,
                force: false,
                childLimit: nil
            )
        }
    }

    /// Re-lists leftover folders.
    func refreshLeftovers() {
        for root in LeftoverCatalog.searchRoots() {
            revealImmediateChildren(
                of: root.url,
                prefetchNextLevel: false,
                force: true,
                childLimit: nil
            )
        }
    }

    /// Leftover hits grouped by gone-app bundle ID.
    ///
    /// - Complexity: O(n) in the children of the known Library folders.
    var leftoverGroups: [LeftoverGroup] {
        _ = treeRevision
        let installed = Set(installedApps.compactMap(\.bundleIdentifier))
        return LeftoverCatalog.groups(
            childrenOf: { children(of: $0) },
            installedIDs: installed,
            sizeOf: { sizeOf($0) }
        )
    }

    /// Whether any leftover folder is still listing.
    var isListingLeftovers: Bool {
        LeftoverCatalog.searchRoots().contains { listingFolders.contains($0.url) }
    }

    /// Lists Downloads, Shared, and the trash lab, then walks them for 100 MB files.
    func prepareLargeFilesJob() {
        for url in LargeFileCatalog.searchRoots() {
            revealImmediateChildren(
                of: url,
                prefetchNextLevel: false,
                force: false,
                childLimit: nil
            )
        }
        refreshLargeFiles()
    }

    /// Rebuilds the Large files list from the tree and a bounded disk walk.
    func refreshLargeFiles() {
        largeFilesTask?.cancel()
        isListingLargeFiles = true
        let home = FileManager.default.homeDirectoryForCurrentUser
        let roots = LargeFileCatalog.searchRoots()
        let treeHits = LargeFileCatalog.files(
            roots: roots,
            childrenOf: { children(of: $0) },
            home: home
        )
        largeFiles = LargeFileCatalog.ranked(treeHits)
        largeFilesTask = Task.detached { [weak self] in
            let disk = LargeFileCatalog.filesOnDisk(roots: roots, home: home)
            await self?.applyLargeFiles(disk)
        }
    }

    /// Merges a disk walk into the Large files list.
    private func applyLargeFiles(_ disk: [LargeFile]) {
        largeFiles = LargeFileCatalog.ranked(largeFiles + disk)
        isListingLargeFiles = false
    }

    /// Lists known developer paths and walks the lab plus `~/prods` for named junk.
    func prepareDeveloperJob() {
        for url in DeveloperJunkCatalog.searchRoots() {
            revealImmediateChildren(
                of: url,
                prefetchNextLevel: false,
                force: false,
                childLimit: nil,
                includeHidden: DeveloperJunkCatalog.shouldListHidden(of: url)
            )
        }
        refreshDeveloperJunk()
    }

    /// Rebuilds the Developer junk list.
    func refreshDeveloperJunk() {
        developerJunkTask?.cancel()
        isListingDeveloperJunk = true
        let home = FileManager.default.homeDirectoryForCurrentUser
        let treeHits = DeveloperJunkCatalog.hits(
            childrenOf: { children(of: $0) },
            sizeOf: { sizeOf($0) },
            exists: { FileManager.default.fileExists(atPath: $0.path) },
            home: home
        )
        developerJunkTask = Task.detached { [weak self] in
            let disk = DeveloperJunkCatalog.hitsOnDisk(home: home)
            if Task.isCancelled { return }
            let filled = DeveloperJunkCatalog.withMeasuredSizes(
                DeveloperJunkCatalog.ranked(treeHits + disk)
            )
            if Task.isCancelled { return }
            await self?.applyDeveloperJunk(filled)
        }
    }

    /// Publishes measured Developer junk rows, largest first.
    private func applyDeveloperJunk(_ hits: [DeveloperJunkHit]) {
        developerJunk = DeveloperJunkCatalog.ranked(hits)
        isListingDeveloperJunk = false
    }

    /// Reads `brew list`. Does not uninstall.
    func prepareHomebrewJob() {
        refreshHomebrew()
    }

    /// Reloads formulae and casks from Homebrew.
    func refreshHomebrew() {
        homebrewTask?.cancel()
        isListingHomebrew = true
        homebrewError = nil
        homebrewTask = Task.detached { [weak self] in
            let loaded = HomebrewCatalog.loadFromBrew()
            await self?.applyHomebrew(loaded)
        }
    }

    /// Applies a `brew list` result on the main actor.
    private func applyHomebrew(
        _ loaded: (packages: [HomebrewPackage], prefix: URL, error: String?)
    ) {
        homebrewPackages = HomebrewCatalog.ranked(loaded.packages.map { package in
            var next = package
            next.size = sizeOf(
                HomebrewCatalog.installURL(
                    kind: package.kind,
                    name: package.name,
                    prefix: loaded.prefix
                )
            )
            return next
        })
        homebrewPrefix = loaded.prefix
        homebrewError = loaded.error
        isListingHomebrew = false
    }

    /// Lists user-domain plugin folders.
    func preparePluginsJob() {
        prepareApplicationsJob()
        for root in PluginCatalog.searchRoots() {
            revealImmediateChildren(
                of: root.url,
                prefetchNextLevel: false,
                force: false,
                childLimit: nil
            )
        }
    }

    /// Re-lists plugin folders.
    func refreshPlugins() {
        for root in PluginCatalog.searchRoots() {
            revealImmediateChildren(
                of: root.url,
                prefetchNextLevel: false,
                force: true,
                childLimit: nil
            )
        }
    }

    /// Named user-domain plugins from the scan tree.
    ///
    /// - Complexity: O(n) in the children of the user plugin folders.
    var pluginItems: [PluginItem] {
        _ = treeRevision
        let installed = Set(installedApps.compactMap(\.bundleIdentifier))
        return PluginCatalog.items(
            childrenOf: { children(of: $0) },
            installedIDs: installed,
            sizeOf: { sizeOf($0) }
        )
    }

    /// Whether any plugin folder is still listing.
    var isListingPlugins: Bool {
        PluginCatalog.searchRoots().contains { listingFolders.contains($0.url) }
    }

    /// Size from the tree node or the size cache.
    func sizeOf(_ url: URL) -> Int64 {
        if let node = node(at: url), node.size > 0 { return node.size }
        if let row = try? sizeCache?.folder(at: url), row.size > 0 { return row.size }
        return 0
    }

    /// Node for a job row. Inserts a placeholder when the map has not listed it.
    func jobNode(url: URL, size: Int64, kind: NodeKind) -> FileNode {
        if let existing = node(at: url) { return existing }
        let made = FileNode.jobItem(url: url, size: size, kind: kind)
        nodes[url] = made
        return made
    }

    /// Opens the Homebrew / Docker command sheet. Not Trash.
    func beginCommand(_ command: ExternalCommand) {
        commandReclaimTask?.cancel()
        commandReclaimGeneration += 1
        commandError = nil
        commandBusy = false
        commandAwaitingSecondConfirm = false
        commandAcknowledgedExtra = false
        commandReclaimItems = []
        commandIncludedIDs = []
        isListingCommandReclaim = false
        commandPreview = command
        if case .dockerPrune(let volumes) = command {
            startListingDockerPrune(volumes: volumes)
        }
    }

    /// Closes the command sheet without running anything.
    func cancelCommand() {
        commandReclaimTask?.cancel()
        commandReclaimGeneration += 1
        commandPreview = nil
        commandBusy = false
        commandError = nil
        commandAwaitingSecondConfirm = false
        commandAcknowledgedExtra = false
        commandReclaimItems = []
        commandIncludedIDs = []
        isListingCommandReclaim = false
    }

    /// First confirm: show the second warning. Does not run the command.
    func requestCommandRun() {
        guard let command = commandPreview, !commandBusy else { return }
        if command.needsExtraAcknowledgement, !commandAcknowledgedExtra { return }
        if case .dockerPrune = command {
            if isListingCommandReclaim { return }
            if includedReclaimItems.isEmpty { return }
        }
        commandAwaitingSecondConfirm = true
        commandError = nil
    }

    /// Checked Docker prune rows, in list order.
    var includedReclaimItems: [DockerReclaimItem] {
        commandReclaimItems.filter { commandIncludedIDs.contains($0.id) }
    }

    /// Second confirm: run the allowed command through DeletionService.
    func confirmCommandRun() {
        guard let command = commandPreview, !commandBusy else { return }
        guard commandAwaitingSecondConfirm else { return }
        let commands: [ExternalCommand]
        if case .dockerPrune = command {
            commands = DockerPruneCatalog.removalCommands(for: includedReclaimItems)
            if commands.isEmpty { return }
        } else {
            commands = [command]
        }
        commandBusy = true
        commandError = nil
        Task { @MainActor in
            do {
                _ = try await Task.detached(priority: .userInitiated) {
                    for item in commands {
                        _ = try DeletionService.runExternal(item)
                    }
                }.value
                commandPreview = nil
                commandBusy = false
                commandAwaitingSecondConfirm = false
                commandAcknowledgedExtra = false
                commandReclaimItems = []
                commandIncludedIDs = []
                isListingCommandReclaim = false
            } catch let refusal as ExternalRefusal {
                commandBusy = false
                commandError = commandMessage(refusal)
            } catch {
                commandBusy = false
                commandError = error.localizedDescription
            }
        }
    }

    /// Read-only `docker` lists for the prune sheet. Does not prune.
    private func startListingDockerPrune(volumes: Bool) {
        if ProcessInfo.processInfo.environment["HESTIA_SCREENSHOT_DOCKER_PRUNE"] == "1" {
            replaceCommandReclaimItems(DockerPruneCatalog.sampleItems(volumes: volumes))
            return
        }
        isListingCommandReclaim = true
        let generation = commandReclaimGeneration
        commandReclaimTask = Task.detached { [weak self] in
            let loaded = DockerPruneCatalog.items(volumes: volumes)
            if Task.isCancelled { return }
            await self?.applyDockerPruneList(loaded, generation: generation)
        }
    }

    /// Cancels listing and sets prune rows. For tests.
    func replaceCommandReclaimItems(_ items: [DockerReclaimItem]) {
        commandReclaimTask?.cancel()
        commandReclaimGeneration += 1
        applyDockerPruneList((items, nil), generation: commandReclaimGeneration)
    }

    /// Publishes unused Docker rows, all checked.
    private func applyDockerPruneList(
        _ loaded: (items: [DockerReclaimItem], error: String?),
        generation: Int
    ) {
        if generation != commandReclaimGeneration { return }
        commandReclaimItems = loaded.items
        commandIncludedIDs = Set(loaded.items.map(\.id))
        isListingCommandReclaim = false
        if commandReclaimItems.isEmpty {
            commandError = loaded.error ?? "Nothing unused to prune."
        } else {
            commandError = nil
        }
    }

    /// Copy for a refused external command.
    private func commandMessage(_ refusal: ExternalRefusal) -> String {
        switch refusal {
        case .invalidName(let name):
            return "\(name) is not a package name Hestia will pass to brew."
        case .missingTool(let tool):
            return "\(tool) is not installed."
        case .failed(let message):
            if DockerPruneCatalog.looksLikeDockerNotRunning(message) {
                return "Docker is not running."
            }
            return message
        }
    }

    /// Adds or removes `node` from the Trash selection. Does not nest.
    /// Clicking an already-selected item drops only that item.
    func toggleSelection(of node: FileNode) {
        if selectedURLs.contains(node.url) {
            selectedURLs.remove(node.url)
            if selectedURL == node.url {
                selectedURL = selectedURLs.first
            }
            if selectedURLs.isEmpty {
                isSelecting = false
                selectedURL = nil
            }
        } else {
            selectedURLs.insert(node.url)
            selectedURL = node.url
        }
    }

    /// Nodes currently in the multi-select set, size descending.
    var selectedNodes: [FileNode] {
        _ = treeRevision
        return selectedURLs.compactMap { nodes[$0] }.sorted { $0.size > $1.size }
    }

    /// Nests children inside the tile. Does not navigate.
    func nest(_ node: FileNode) {
        remember(node)
        selectedURL = node.url
        if !isSelecting {
            selectedURLs = [node.url]
        }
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
            selectedURLs = []
            return
        }
        guard let node = nodes[url], node.isDirectory else { return }
        currentURL = url
        nested = []
        listOpen = []
        selectedURL = nil
        selectedURLs = []
        revealImmediateChildren(of: url, prefetchNextLevel: true)
    }

    /// Whether the inspect bar may offer Move to Trash for `node`.
    func canTrash(_ node: FileNode) -> Bool {
        if node.isRollup { return false }
        if node.kind == .volume { return false }
        if node.url == HestiaURLs.volumes { return false }
        if ProtectedPaths.isProtected(node.url) { return false }
        return FileManager.default.fileExists(atPath: node.url.path)
    }

    /// Opens the preview sheet for one selected node.
    func beginTrash(of node: FileNode) {
        beginTrash(of: [node])
    }

    /// Opens the preview sheet for every trashable node in `nodes`.
    /// Protected paths stay out of the list — the denylist still blocks them.
    ///
    /// A deletable `.app` also brings leftover files matched to its bundle ID.
    /// System apps never reach this list. Nothing moves until `confirmTrash`.
    func beginTrash(of nodes: [FileNode]) {
        let trashable = nodes.filter { canTrash($0) }
        var items = trashable.map { node in
            TrashItem(url: node.url, name: node.name, size: node.size, why: trashWhy(for: node.url))
        }
        var seen = Set(items.map { ApplicationCatalog.normalizedPath($0.url) })
        for hit in leftoverHits(forRemoving: trashable) {
            let path = ApplicationCatalog.normalizedPath(hit.url)
            if seen.contains(path) { continue }
            var isDirectory: ObjCBool = false
            FileManager.default.fileExists(atPath: hit.url.path, isDirectory: &isDirectory)
            let kind: NodeKind = isDirectory.boolValue ? .folder : .file
            let node = jobNode(url: hit.url, size: hit.size, kind: kind)
            guard canTrash(node) else { continue }
            seen.insert(path)
            items.append(
                TrashItem(
                    url: hit.url,
                    name: hit.url.lastPathComponent,
                    size: hit.size > 0 ? hit.size : node.size,
                    why: hit.uninstallWhyLine
                )
            )
        }
        guard !items.isEmpty else { return }
        trashError = nil
        trashBusy = false
        trashPreview = items
    }

    /// Bundle ID from the Applications catalog, or from the `.app` Info.plist.
    private func bundleIdentifier(ofAppAt url: URL) -> String? {
        let path = ApplicationCatalog.normalizedPath(url)
        if let app = installedApps.first(where: {
            ApplicationCatalog.normalizedPath($0.url) == path
        }) {
            return app.bundleIdentifier
        }
        return AppBundleMetadata.read(at: url).bundleIdentifier
    }

    /// Leftovers of apps in `nodes` that no remaining installed copy still needs.
    ///
    /// Matching is the same strict leftover rules: exact bundle ID or a known
    /// path. Display names are ignored. Another copy of the same ID keeps
    /// the leftovers off this preview.
    private func leftoverHits(forRemoving nodes: [FileNode]) -> [LeftoverHit] {
        let removingPaths = Set(nodes.map { ApplicationCatalog.normalizedPath($0.url) })
        var hits: [LeftoverHit] = []
        var seen: Set<String> = []
        var claimedIDs: Set<String> = []
        var listed: [String: [FileNode]] = [:]
        func childrenForLeftovers(of url: URL) -> [FileNode] {
            let key = ApplicationCatalog.normalizedPath(url)
            if let cached = listed[key] { return cached }
            // Disk first: Library leftover folders may not be in the map yet.
            let disk = LeftoverCatalog.childrenOnDisk(of: url)
            let kids = disk.isEmpty ? children(of: url) : disk
            listed[key] = kids
            return kids
        }
        for node in nodes {
            guard ApplicationCatalog.isApplicationBundle(node.url) else { continue }
            guard let bundleID = bundleIdentifier(ofAppAt: node.url), !bundleID.isEmpty else {
                continue
            }
            if claimedIDs.contains(bundleID) { continue }
            claimedIDs.insert(bundleID)
            let otherCopyStillInstalled = installedApps.contains { app in
                app.bundleIdentifier == bundleID
                    && !removingPaths.contains(ApplicationCatalog.normalizedPath(app.url))
            }
            if otherCopyStillInstalled { continue }
            let found = LeftoverCatalog.hits(
                matchingBundleID: bundleID,
                childrenOf: childrenForLeftovers(of:),
                sizeOf: { sizeOf($0) }
            )
            for hit in found {
                let path = ApplicationCatalog.normalizedPath(hit.url)
                if seen.contains(path) { continue }
                if removingPaths.contains(path) { continue }
                seen.insert(path)
                hits.append(hit)
            }
        }
        return hits
    }

    /// Why this path is on the Trash sheet for the current job.
    private func trashWhy(for url: URL) -> String {
        switch job {
        case .applications:
            return "Selected in Applications"
        case .storage:
            return viewMode == .list ? "Selected in the list" : "Selected on the storage map"
        case .leftovers:
            return leftoverGroups.flatMap(\.hits).first { $0.url == url }?.whyLine
                ?? "Name equals bundle ID · app not installed"
        case .largeFiles:
            return "100 MB or larger"
        case .developer:
            return developerJunk.first { $0.url == url }?.whyLine ?? "named developer folder"
        case .plugins:
            return pluginItems.first { $0.url == url }?.whyLine ?? "Plugin, login item, or system extension"
        case .homebrew:
            return "Selected"
        }
    }

    /// Closes the preview without moving anything.
    func cancelTrash() {
        trashPreview = []
        trashBusy = false
        trashError = nil
    }

    /// Re-checks the denylist, then moves the checked paths to Trash.
    func confirmTrash(urls: [URL]) {
        guard !trashBusy else { return }
        let unique = urls
        guard !unique.isEmpty else { return }
        trashBusy = true
        trashError = nil
        Task { @MainActor in
            do {
                let moved = try await Task.detached(priority: .userInitiated) {
                    try DeletionService.trash(unique)
                }.value
                for url in moved {
                    dropTrashed(url)
                }
                leaveSelecting()
                trashPreview = []
                trashBusy = false
            } catch let refusal as DeletionRefusal {
                trashBusy = false
                trashError = trashMessage(refusal)
            } catch {
                trashBusy = false
                trashError = error.localizedDescription
            }
        }
    }

    /// Copy for a refused Trash request.
    private func trashMessage(_ refusal: DeletionRefusal) -> String {
        switch refusal {
        case .protected(_, let reason):
            return reason
        case .missing(let url):
            return "\(url.lastPathComponent) is already gone."
        case .failed(let url, let message):
            return "Could not move \(url.lastPathComponent) to Trash. \(message)"
        }
    }

    /// Drops a trashed path from the in-memory map and subtracts its size.
    /// Does not walk the disk again.
    private func dropTrashed(_ url: URL) {
        let size = nodes[url]?.size ?? 0
        let parentURL = storedParent(of: url)
        var ancestor = parentURL
        while let parent = ancestor, parent != HestiaURLs.volumes {
            if var node = nodes[parent] {
                node.size = max(0, node.size - size)
                node.logicalSize = max(0, node.logicalSize - size)
                nodes[parent] = node
            }
            ancestor = storedParent(of: parent)
        }
        let wasCurrent = currentURL == url || isUnder(currentURL, parent: url)
        largeFiles.removeAll { $0.url == url }
        developerJunk.removeAll { $0.url == url }
        removeSubtree(url)
        nested.remove(url)
        nested = nested.filter { !isUnder($0, parent: url) }
        listOpen.remove(url)
        listOpen = listOpen.filter { !isUnder($0, parent: url) }
        if selectedURL == url || (selectedURL.map { isUnder($0, parent: url) } ?? false) {
            selectedURL = nil
        }
        selectedURLs = selectedURLs.filter { $0 != url && !isUnder($0, parent: url) }
        if wasCurrent, let up = parentURL {
            enter(up)
        }
        publishTree()
    }

    /// Removes `url` and every stored child under it.
    private func removeSubtree(_ url: URL) {
        if nodes[url]?.kind == .volume { return }
        if url == HestiaURLs.volumes { return }
        let path = url.path
        let gone = nodes.keys.filter { $0 == url || $0.path.hasPrefix(path + "/") }
        for child in gone {
            nodes.removeValue(forKey: child)
            childrenOf.removeValue(forKey: child)
        }
        for (parent, kids) in childrenOf {
            let trimmed = kids.filter { $0 != url && !$0.path.hasPrefix(path + "/") }
            if trimmed.count != kids.count {
                childrenOf[parent] = trimmed
            }
        }
    }

    /// Remeasures the open folder, then relists it.
    func refreshCurrentFolder() {
        listedFolders.remove(currentURL)
        for url in nested {
            listedFolders.remove(url)
        }
        let urls = [currentURL] + nested.filter { $0 != currentURL }
        Task { [weak self] in
            guard let self else { return }
            if let cache = self.sizeCache {
                for url in urls where url != HestiaURLs.volumes {
                    await self.refreshFolder(url, mustScan: false, cache: cache)
                }
            }
            self.revealImmediateChildren(of: self.currentURL, prefetchNextLevel: true, force: true)
            for url in self.nested {
                self.revealImmediateChildren(of: url, prefetchNextLevel: false, force: true)
            }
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

    /// Copies `url` for Finder Go to Folder and shows a short confirmation.
    func copyFinderPath(_ url: URL) {
        guard PasteboardPath.copy(url) else { return }
        copiedPathNotice = PasteboardPath.copiedNotice
        copiedPathNoticeTask?.cancel()
        copiedPathNoticeTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: PasteboardPath.noticeDurationNanoseconds)
            guard !Task.isCancelled else { return }
            self?.copiedPathNotice = nil
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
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
        case .progress(let folders, let path):
            scanFolderCount = folders
            scanProgressPath = path
        case .skipped(let path):
            if !skipped.contains(path) { skipped.append(path) }
        case .volumeFinished(_, let extra):
            for path in extra where !skipped.contains(path) {
                skipped.append(path)
            }
        case .finished(let isPartial):
            let generation = scanGeneration
            Task { await finishInitialScan(partial: isPartial, generation: generation) }
        }
    }

    /// Lists files and folders in `url`. When `prefetchNextLevel` is true,
    /// each child folder is listed in the background so the next click is ready.
    ///
    /// Does not remeasure. Waiting on `remeasureOneLevel` was what made
    /// Application Support sit on "Reading folder…" at every enter.
    private func revealImmediateChildren(
        of url: URL,
        prefetchNextLevel: Bool,
        force: Bool = false,
        childLimit: Int? = DirectoryWalk.immediateChildLimit,
        includeHidden: Bool = false
    ) {
        if url == HestiaURLs.volumes { return }
        if !force, listedFolders.contains(url) {
            if prefetchNextLevel {
                prefetchChildFolders(of: url)
            }
            return
        }
        if !force {
            paintCachedChildren(of: url)
        }
        let hasKids = !(childrenOf[url] ?? []).isEmpty
        if !hasKids {
            listingFolders.insert(url)
            publishTree()
        }
        let generation = scanGeneration
        let shouldPrefetch = prefetchNextLevel
        let limit = childLimit
        let hidden = includeHidden
        Task.detached(priority: .userInitiated) { [weak self] in
            let listing = DirectoryWalk.listImmediate(
                url: url,
                childLimit: limit,
                includeHidden: hidden
            )
            let overlay = await self?.overlayCacheSizes(listing) ?? listing
            await self?.applyListing(overlay, parent: url, generation: generation, prefetchNextLevel: shouldPrefetch)
        }
    }

    /// Paints cached children so the map is not empty while `listImmediate` runs.
    private func paintCachedChildren(of url: URL) {
        guard let cache = sizeCache, let identity = FileIdentity.record(for: url) else { return }
        if let existing = childrenOf[url], !existing.isEmpty { return }
        let kids = (try? cache.children(of: identity)) ?? []
        for folder in kids {
            if DirectoryWalk.skipNames.contains(folder.name) { continue }
            if folder.name.hasPrefix(".") { continue }
            upsert(fileNode(from: folder), parent: url, publishes: false)
        }
        if !(childrenOf[url] ?? []).isEmpty {
            publishTree()
        }
    }

    /// Fills folder drafts with cached allocated sizes.
    private func overlayCacheSizes(_ listing: ImmediateListing) -> ImmediateListing {
        guard let cache = sizeCache else { return listing }
        var nodes: [NodeDraft] = []
        for draft in listing.nodes {
            var next = draft
            let isApp = ApplicationCatalog.isApplicationBundle(next.url)
            if next.kind != .file || isApp, let row = try? cache.folder(at: next.url) {
                next.size = row.size
                next.logicalSize = row.logicalSize
                next.usesPhysical = true
            }
            nodes.append(next)
        }
        return ImmediateListing(nodes: nodes, overflow: listing.overflow, skipped: listing.skipped)
    }

    /// Merges a capped directory listing into the tree on the main actor.
    private func applyListing(
        _ listing: ImmediateListing,
        parent: URL,
        generation: Int,
        prefetchNextLevel: Bool
    ) {
        guard generation == scanGeneration else { return }
        var listedURLs: [URL] = []
        for draft in listing.nodes {
            upsert(makeFileNode(from: draft), parent: draft.parentURL ?? parent, publishes: false)
            listedURLs.append(draft.url)
        }
        if !listing.overflow.isEmpty {
            let leftovers = listing.overflow.map { makeFileNode(from: $0) }
            let rollup = FileNode.makeRollup(named: "other", parent: parent, nodes: leftovers)
            remember(rollup)
            upsert(rollup, parent: parent, publishes: false)
            listedURLs.append(rollup.url)
        }
        replaceListedChildren(of: parent, keeping: listedURLs)
        syncListedFolderSize(of: parent)
        listedFolders.insert(parent)
        listingFolders.remove(parent)
        let listedPaths = Set(listedURLs.map { $0.standardizedFileURL.path })
        let parentPath = parent.standardizedFileURL.path
        skipped.removeAll { item in
            let path = item.url.standardizedFileURL.path
            return path == parentPath || listedPaths.contains(path)
        }
        for path in listing.skipped where !skipped.contains(path) {
            skipped.append(path)
        }
        publishTree()
        if prefetchNextLevel {
            prefetchChildFolders(of: parent)
        }
        if job == .applications, ApplicationCatalog.shouldListEveryChild(of: parent) {
            ensureAppBundleSizes()
        }
    }

    /// Drops children that the latest listing did not return, such as a folder
    /// that was deleted while the cache still remembered it.
    private func replaceListedChildren(of parent: URL, keeping urls: [URL]) {
        let keep = Set(urls)
        for url in childrenOf[parent] ?? [] where !keep.contains(url) {
            if url == parent { continue }
            if nodes[url]?.kind == .volume { continue }
            removeSubtree(url)
        }
        childrenOf[parent] = urls
    }

    /// Sets a folder's size after a listing. Prefer the cache row written by
    /// `remeasureOneLevel` — listings skip dot-folders such as `.next`, so
    /// summing only visible tiles would shrink a folder that still holds them.
    /// Volume tiles stay on `statfs`.
    private func syncListedFolderSize(of url: URL) {
        guard var node = nodes[url], node.kind != .volume, url != HestiaURLs.volumes else { return }
        if volumes.contains(where: { $0.url == url }) { return }
        if let cached = try? sizeCache?.folder(at: url), cached.size > 0 {
            node.size = cached.size
            node.logicalSize = cached.logicalSize
            nodes[url] = node
            return
        }
        let kids = children(of: url)
        node.size = kids.reduce(Int64(0)) { $0 + $1.size }
        node.logicalSize = kids.reduce(Int64(0)) { $0 + $1.logicalSize }
        nodes[url] = node
    }

    /// Lists each visible child folder once, without going deeper.
    private func prefetchChildFolders(of url: URL) {
        let folders = children(of: url).filter { $0.isDirectory && !$0.isRollup }
        for folder in folders.prefix(FolderReveal.prefetchLimit) {
            if listedFolders.contains(folder.url) || listingFolders.contains(folder.url) {
                continue
            }
            let uncap = ApplicationCatalog.shouldListEveryChild(of: folder.url)
            revealImmediateChildren(
                of: folder.url,
                prefetchNextLevel: false,
                childLimit: uncap ? nil : DirectoryWalk.immediateChildLimit
            )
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
        if let old = nodes[node.url], old.kind == .volume, node.kind != .volume {
            return
        }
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

    /// Writes the finished cache, fills the map, and starts FSEvents.
    private func finishInitialScan(partial: Bool, generation: Int) async {
        guard generation == scanGeneration else { return }
        guard let cache = sizeCache else { return }
        let eventID = UInt64(FSEventsGetCurrentEventId())
        try? cache.markComplete(
            finishedWithFullDiskAccess: scanBeganWithFullDiskAccess,
            lastEventID: eventID
        )
        hydrateFromCache()
        scanPhase = partial || !hasFullDiskAccess ? .incomplete : .complete
        startChangeStream()
        if viewMode == .map, let primary = primaryVolumeURL {
            currentURL = primary
            revealImmediateChildren(of: primary, prefetchNextLevel: true)
        }
    }

    /// Rebuilds the in-memory tree from volume stats plus cached top-level folders.
    private func hydrateFromCache() {
        guard let cache = sizeCache else { return }
        let list = VolumeProbe.mountedVolumes()
        volumes = list
        nodes = [:]
        childrenOf = [:]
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
                parent: HestiaURLs.volumes,
                publishes: false
            )
            guard let identity = FileIdentity.record(for: volume.url) else { continue }
            let kids = (try? cache.children(of: identity)) ?? []
            for folder in kids {
                if DirectoryWalk.skipNames.contains(folder.name) { continue }
                if folder.name.hasPrefix(".") { continue }
                if volume.url.path == "/", ["Volumes", "dev", "cores"].contains(folder.name) {
                    continue
                }
                upsert(fileNode(from: folder), parent: volume.url, publishes: false)
            }
        }
        publishTree()
        prepareApplicationsJob()
    }

    /// `FileNode` for a cached folder.
    private func fileNode(from folder: CachedFolder) -> FileNode {
        FileNode(
            url: URL(fileURLWithPath: folder.path, isDirectory: true),
            name: folder.name,
            size: folder.size,
            logicalSize: folder.logicalSize,
            usesPhysicalSize: true,
            kind: .folder,
            capacity: nil,
            available: nil,
            isInternal: false,
            isReadable: true,
            isRollup: false,
            children: []
        )
    }

    /// Starts a directory-level FSEventStream on local volumes.
    private func startChangeStream() {
        stopChangeStream()
        guard let cache = sizeCache else { return }
        let roots = volumes.filter { $0.isLocal && !$0.isBackup }.map(\.url.path)
        guard !roots.isEmpty else { return }
        let ignored = SizeCache.directory().path
        let since = FSEventStreamEventId(cache.lastEventID)
        let stream = FolderChangeStream(
            paths: roots,
            sinceWhen: since,
            ignoredPrefix: ignored,
            handler: { [weak self] batch in
                Task { @MainActor in
                    self?.noteFilesystemChanges(batch)
                }
            }
        )
        changeStream = stream
        stream.start()
    }

    /// Stops the FSEventStream if one is running.
    private func stopChangeStream() {
        changeStream?.stop()
        changeStream = nil
    }

    /// Records dirty paths. Does not walk the disk.
    private func noteFilesystemChanges(_ batch: FolderChangeBatch) {
        if batch.lastEventID > pendingEventID {
            pendingEventID = batch.lastEventID
        }
        for path in batch.paths {
            let url = URL(fileURLWithPath: FileIdentity.path(fromFSEvents: path))
            var isDir: ObjCBool = false
            FileManager.default.fileExists(atPath: path, isDirectory: &isDir)
            let folder = isDir.boolValue ? url : url.deletingLastPathComponent()
            dirtyURLs.insert(standardizing(folder))
            if batch.mustScan {
                dirtyMustScan.insert(standardizing(folder))
            }
        }
        if batch.paths.isEmpty, batch.lastEventID > 0, dirtyURLs.isEmpty {
            let id = pendingEventID
            Task { try? sizeCache?.storeLastEventID(id) }
            return
        }
        scheduleDirtyRefresh()
    }

    /// Waits two seconds so a burst of events becomes one refresh.
    /// Does not cancel an in-flight refresh — extra paths wait for the next pass.
    private func scheduleDirtyRefresh() {
        if dirtyTask != nil { return }
        dirtyTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            await self?.refreshDirtyFolders()
            self?.dirtyTask = nil
            if let self, !self.dirtyURLs.isEmpty {
                self.scheduleDirtyRefresh()
            }
        }
    }

    /// Remeasures dirty folders, bubbles sizes, and relists open ones.
    private func refreshDirtyFolders() async {
        guard let cache = sizeCache else { return }
        let targets = dirtyURLs
        let must = dirtyMustScan
        dirtyURLs = []
        dirtyMustScan = []
        let ordered = Array(targets.sorted { $0.path.count > $1.path.count }.prefix(40))
        for url in ordered {
            await refreshFolder(url, mustScan: must.contains(url), cache: cache)
        }
        if pendingEventID > 0 {
            try? cache.storeLastEventID(pendingEventID)
        }
        refreshVolumeStats()
        publishTree()
    }

    /// Remeasures `url` one level, or walks it when the kernel dropped events.
    private func refreshFolder(_ url: URL, mustScan: Bool, cache: SizeCache) async {
        if Task.isCancelled { return }
        let old = (try? cache.folder(at: url))?.size ?? nodes[url]?.size ?? 0
        if mustScan {
            await rewalk(url, cache: cache)
        } else {
            await remeasureOneLevel(url, cache: cache)
        }
        let newSize = (try? cache.folder(at: url))?.size ?? 0
        let newLogical = (try? cache.folder(at: url))?.logicalSize ?? newSize
        if var node = nodes[url], node.kind != .volume {
            node.size = newSize
            node.logicalSize = newLogical
            nodes[url] = node
        }
        await bubble(from: url, delta: newSize - old, cache: cache)
        if FolderReveal.shouldRelistDirty(
            url,
            current: currentURL,
            nested: nested,
            listed: listedFolders
        ) {
            listedFolders.remove(url)
            revealImmediateChildren(of: url, prefetchNextLevel: false, force: true)
        }
    }

    /// Sums immediate files plus cached (or newly walked) child folders.
    private func remeasureOneLevel(_ url: URL, cache: SizeCache) async {
        if Task.isCancelled { return }
        let snap: (
            filesPhysical: Int64,
            filesLogical: Int64,
            directories: [URL],
            skipped: [SkippedPath]
        )
        do {
            snap = try DirectoryWalk.measureImmediate(url: url)
        } catch {
            return
        }
        var physical = snap.filesPhysical
        var logical = snap.filesLogical
        var live = Set(snap.directories.map { $0.standardizedFileURL.path })
        for dir in snap.directories {
            live.insert(FileIdentity.path(fromFSEvents: dir.path))
            if let row = try? cache.folder(at: dir) {
                physical += row.size
                logical += row.logicalSize
            } else {
                await rewalk(dir, cache: cache)
                if let row = try? cache.folder(at: dir) {
                    physical += row.size
                    logical += row.logicalSize
                }
            }
        }
        if let identity = FileIdentity.record(for: url),
           let cachedKids = try? cache.children(of: identity) {
            for row in cachedKids {
                let path = FileIdentity.path(fromFSEvents: row.path)
                if live.contains(path) { continue }
                try? cache.deleteTree(at: row.path)
            }
        }
        guard let identity = FileIdentity.record(for: url) else { return }
        let parentURL = url.deletingLastPathComponent()
        let parentID = parentURL.path == url.path ? nil : FileIdentity.record(for: parentURL)
        try? cache.upsert(
            CachedFolder(
                volumeUUID: identity.volumeUUID,
                inode: identity.inode,
                parentVolumeUUID: parentID?.volumeUUID,
                parentInode: parentID?.inode,
                path: url.path,
                name: url.path == "/" ? (nodes[url]?.name ?? "Macintosh HD") : url.lastPathComponent,
                size: physical,
                logicalSize: logical
            )
        )
    }

    /// Walks `url` and writes every descendant folder into `cache`.
    private func rewalk(_ url: URL, cache: SizeCache) async {
        let gate = WalkGate(limit: 4)
        let parent = url.deletingLastPathComponent()
        let volumeRoot = volumeRoot(containing: url)
        do {
            let result = try await DirectoryWalk.measure(
                url: url,
                parent: parent.path == url.path ? nil : parent,
                volumeRoot: volumeRoot,
                kind: .folder,
                gate: gate,
                shouldCancel: { false },
                emit: { draft in
                    if let row = CachedFolder.fromDraft(draft) {
                        try? cache.upsert(row)
                    }
                }
            )
            if let row = CachedFolder.fromDraft(result.node) {
                try? cache.upsert(row)
            }
            cache.flush()
        } catch {
            return
        }
    }

    /// Adds `delta` to each cached ancestor. Volume tiles stay on `statfs`.
    private func bubble(from url: URL, delta: Int64, cache: SizeCache) async {
        if delta == 0 { return }
        var here = url.deletingLastPathComponent()
        var guardCount = 0
        while guardCount < 64 {
            guardCount += 1
            if here.path.isEmpty { break }
            if nodes[here]?.kind == .volume { break }
            if var row = try? cache.folder(at: here) {
                row.size = max(0, row.size + delta)
                row.logicalSize = max(0, row.logicalSize + delta)
                try? cache.upsert(row)
                if var node = nodes[here], node.kind != .volume {
                    node.size = row.size
                    node.logicalSize = row.logicalSize
                    nodes[here] = node
                }
            }
            if here.path == "/" { break }
            let up = here.deletingLastPathComponent()
            if up.path == here.path { break }
            here = up
        }
    }

    /// Re-reads volume capacity and free space.
    private func refreshVolumeStats() {
        let list = VolumeProbe.mountedVolumes()
        volumes = list
        for volume in list {
            guard var node = nodes[volume.url] else { continue }
            node.size = volume.used
            node.logicalSize = volume.used
            node.capacity = volume.capacity
            node.available = volume.available
            nodes[volume.url] = node
        }
    }

    /// Volume root that contains `url`.
    private func volumeRoot(containing url: URL) -> URL {
        for volume in volumes {
            if url.path == volume.url.path { return volume.url }
            if url.path.hasPrefix(volume.url.path == "/" ? "/" : volume.url.path + "/") {
                return volume.url
            }
        }
        return URL(fileURLWithPath: "/")
    }

    /// Standardized file URL so dirty sets merge.
    private func standardizing(_ url: URL) -> URL {
        URL(fileURLWithPath: url.standardizedFileURL.path)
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
