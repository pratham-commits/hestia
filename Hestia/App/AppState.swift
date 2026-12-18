// App-wide state: which job is open, where we are in the map, scan results.
// Swift note: `@MainActor` means this class is only touched from the UI thread.
// `@Published` tells SwiftUI "redraw views that read this property."

import Foundation
import SwiftUI

enum JobSection: String, CaseIterable, Identifiable, Sendable {
    case storage
    case applications
    case leftovers
    case largeFiles
    case developer
    case homebrew
    case plugins

    var id: String { rawValue }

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

    var isBuilt: Bool { self == .storage }
}

enum StorageViewMode: String, Sendable {
    case map
    case list
}

@MainActor
final class AppState: ObservableObject {
    @Published var job: JobSection = .storage
    @Published var viewMode: StorageViewMode = .map
    @Published var hasFullDiskAccess: Bool
    @Published var dismissedFDAGate = false
    @Published var scanPhase: ScanPhase = .idle
    @Published var skipped: [SkippedPath] = []
    @Published var volumes: [VolumeDraft] = []

    /// Path we have entered (double-click). Volumes list uses `HestiaURLs.volumes`.
    @Published var currentURL: URL
    /// Map tiles that are nested open (single-click). Does not change currentURL.
    @Published var nested: Set<URL> = []
    /// List rows that are expanded (single-click).
    @Published var listOpen: Set<URL> = []
    @Published var selectedURL: URL?

    /// Directory and file records keyed by path. The scanner fills this.
    /// Not `@Published` so we can redraw a few times per second, not per folder.
    private(set) var nodes: [URL: FileNode] = [:]
    private(set) var childrenOf: [URL: [URL]] = [:]

    private var scanner: DiskScanner?
    private var scanTask: Task<Void, Never>?
    private var lastPublish = Date.distantPast

    init() {
        let fda = FullDiskAccess.isGranted()
        self.hasFullDiskAccess = fda
        self.currentURL = HestiaURLs.volumes
        // Map opens on the internal disk once volumes arrive.
    }

    var showFDAGate: Bool {
        !hasFullDiskAccess && !dismissedFDAGate
    }

    var isPartial: Bool {
        !hasFullDiskAccess || scanPhase == .incomplete || !skipped.isEmpty
    }

    var primaryVolumeURL: URL? {
        volumes.first(where: \.isInternal)?.url ?? volumes.first?.url
    }

    var currentNode: FileNode? {
        if currentURL == HestiaURLs.volumes {
            return volumesRootNode()
        }
        return nodes[currentURL]
    }

    func children(of url: URL) -> [FileNode] {
        let ids = childrenOf[url] ?? []
        return ids.compactMap { nodes[$0] }.sorted { $0.size > $1.size }
    }

    func displayChildren(of url: URL) -> [FileNode] {
        children(of: url)
    }

    func refreshFDA() {
        let granted = FullDiskAccess.isGranted()
        let wasOff = !hasFullDiskAccess
        hasFullDiskAccess = granted
        if granted && wasOff {
            dismissedFDAGate = true
            startScan(force: true)
        }
    }

    func continuePartialScan() {
        dismissedFDAGate = true
        startScan(force: true)
    }

    func startScan(force: Bool = false) {
        if scanTask != nil, !force { return }
        scanTask?.cancel()
        let old = scanner
        scanTask = Task { await old?.cancel() }

        nodes = [:]
        childrenOf = [:]
        skipped = []
        nested = []
        listOpen = []
        selectedURL = nil
        scanPhase = .scanning

        let newScanner = DiskScanner()
        scanner = newScanner
        let partial = !hasFullDiskAccess
        scanTask = Task { [weak self] in
            await newScanner.scanAllVolumes(partial: partial) { [weak self] event in
                await self?.apply(event)
            }
        }
    }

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

    /// Single-click map tile: nest children inside the tile. Never navigates.
    func nest(_ node: FileNode) {
        remember(node)
        selectedURL = node.url
        guard node.isDirectory else { return }
        nested.insert(node.url)
    }

    func enter(_ node: FileNode) {
        remember(node)
        enter(node.url)
    }

    func collapse(_ url: URL) {
        nested.remove(url)
        nested = nested.filter { !isUnder($0, parent: url) }
    }

    /// Double-click header: enter that folder as the whole map/list.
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
    }

    func goBack() {
        guard let up = parentURL(currentURL) else { return }
        enter(up)
    }

    func toggleListRow(_ url: URL) {
        selectedURL = url
        guard let node = nodes[url], node.isDirectory else { return }
        if listOpen.contains(url) {
            listOpen.remove(url)
            listOpen = listOpen.filter { !isUnder($0, parent: url) }
        } else {
            listOpen.insert(url)
        }
    }

    func parentURL(_ url: URL) -> URL? {
        if url == HestiaURLs.volumes { return nil }
        if let primary = primaryVolumeURL, url == primary {
            return viewMode == .list ? HestiaURLs.volumes : nil
        }
        if let node = nodes[url], let parent = parentOf(node.url) {
            return parent
        }
        let parent = url.deletingLastPathComponent()
        if parent.path == url.path { return nil }
        return parent
    }

    func crumbs() -> [(name: String, url: URL)] {
        var rows: [(String, URL)] = []
        var url: URL? = currentURL
        var guardCount = 0
        while let here = url, guardCount < 32 {
            guardCount += 1
            if here == HestiaURLs.volumes {
                rows.append(("Volumes", here))
                break
            }
            let name = nodes[here]?.name ?? here.lastPathComponent
            rows.append((name, here))
            url = parentURL(here)
            if url == here { break }
        }
        return rows.reversed()
    }

    private func parentOf(_ url: URL) -> URL? {
        for (parent, kids) in childrenOf where kids.contains(url) {
            return parent
        }
        return nil
    }

    private func isUnder(_ child: URL, parent: URL) -> Bool {
        if parent == HestiaURLs.volumes { return child != parent }
        return child.path.hasPrefix(parent.path + "/")
    }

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
            }
        case .node(let draft):
            upsert(fileNode(from: draft), parent: draft.parentURL)
        case .skipped(let path):
            if !skipped.contains(path) { skipped.append(path) }
        case .volumeFinished(let url, let extra):
            for path in extra where !skipped.contains(path) {
                skipped.append(path)
            }
            objectWillChange.send()
            _ = url
        case .finished(let partial):
            scanPhase = partial || !hasFullDiskAccess ? .incomplete : .complete
        }
    }

    private func fileNode(from draft: NodeDraft) -> FileNode {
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

    private func remember(_ node: FileNode) {
        if node.isRollup {
            nodes[node.url] = node
            childrenOf[node.url] = node.children.map(\.url)
            for child in node.children {
                nodes[child.url] = child
            }
        }
    }

    private func upsert(_ node: FileNode, parent: URL?) {
        var stored = node
        if let old = nodes[node.url] {
            // Keep a larger size if a later emit is still 0 (placeholder).
            if stored.size == 0, old.size > 0 { stored.size = old.size }
            if stored.capacity == nil { stored.capacity = old.capacity }
            if stored.available == nil { stored.available = old.available }
            if !stored.isInternal { stored.isInternal = old.isInternal }
        }
        nodes[stored.url] = stored
        if let parent {
            var kids = childrenOf[parent] ?? []
            if !kids.contains(stored.url) {
                kids.append(stored.url)
                childrenOf[parent] = kids
            }
        }
        // Throttle SwiftUI to a few redraws per second, not per folder.
        let now = Date()
        if now.timeIntervalSince(lastPublish) > 0.2 {
            lastPublish = now
            objectWillChange.send()
        }
    }

    private func volumesRootNode() -> FileNode {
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
