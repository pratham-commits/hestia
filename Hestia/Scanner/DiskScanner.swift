// Background disk scan. The window must stay clickable while this runs.
// Swift note: an `actor` is a type that runs its methods one at a time. The
// scanner lives off the main thread; it sends `ScanEvent` values to the UI.

internal import Foundation

/// One update from the background walker.
enum ScanEvent: Sendable {
    case volumes([VolumeDraft])
    case progress(folders: Int, path: String)
    case skipped(SkippedPath)
    case volumeFinished(URL, skipped: [SkippedPath])
    case finished(partial: Bool)
}

/// Shared yes/no flag the walker can read from any task.
/// Swift note: the scanner is an actor, but the walk runs in many child tasks.
/// They cannot all ask the actor "are we cancelled?" without waiting in line,
/// so this tiny class holds the flag behind a lock.
final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    /// Marks the walk cancelled.
    func set() {
        lock.lock()
        value = true
        lock.unlock()
    }

    /// Clears the flag for a new walk.
    func reset() {
        lock.lock()
        value = false
        lock.unlock()
    }

    /// Whether the walk should stop.
    func isSet() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return value
    }
}

/// Folder count for the wait screen. Safe to tick from many walk tasks.
final class ScanProgress: @unchecked Sendable {
    private let lock = NSLock()
    private var folders = 0
    private var lastSent = Date.distantPast

    /// Records one folder. Returns the count when the UI should refresh.
    func tick() -> Int? {
        lock.lock()
        defer { lock.unlock() }
        folders += 1
        let now = Date()
        if now.timeIntervalSince(lastSent) < 0.15 { return nil }
        lastSent = now
        return folders
    }

    /// Latest count without throttling.
    func total() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return folders
    }
}

extension CachedFolder {
    /// Builds a row from a measured draft.
    static func fromDraft(_ draft: NodeDraft) -> CachedFolder? {
        guard draft.kind != .file, draft.inode != 0 else { return nil }
        return CachedFolder(
            volumeUUID: draft.volumeUUID,
            inode: draft.inode,
            parentVolumeUUID: draft.parentVolumeUUID,
            parentInode: draft.parentInode == 0 ? nil : draft.parentInode,
            path: draft.url.path,
            name: draft.name,
            size: draft.size,
            logicalSize: draft.logicalSize
        )
    }
}

/// Background volume walk. Yields `ScanEvent` values for the UI.
actor DiskScanner {
    private let cancelFlag = CancelFlag()

    /// Stops the in-flight walk.
    func cancel() {
        cancelFlag.set()
    }

    /// Walks local volumes, writes folder sizes into `cache`, and reports progress.
    /// Does not stream every folder to the UI — the wait screen only needs a count.
    func scanAllVolumes(
        cache: SizeCache,
        isPartial: Bool,
        emit: @escaping @Sendable (ScanEvent) async -> Void
    ) async {
        cancelFlag.reset()
        let volumes = VolumeProbe.mountedVolumes()
        await emit(.volumes(volumes))
        if volumes.isEmpty {
            await emit(.finished(partial: true))
            return
        }

        do {
            try cache.resetForFullScan()
        } catch {
            await emit(.finished(partial: true))
            return
        }

        let gate = WalkGate(limit: 6)
        let flag = cancelFlag
        let progress = ScanProgress()

        for volume in volumes {
            if cancelFlag.isSet() { break }
            if !volume.isLocal || volume.isBackup {
                await emit(.volumeFinished(volume.url, skipped: []))
                continue
            }

            let listing = await Task.detached(priority: .userInitiated) {
                DirectoryWalk.listImmediate(url: volume.url)
            }.value
            for skip in listing.skipped { await emit(.skipped(skip)) }

            let volumeIdentity = FileIdentity.record(for: volume.url)
            var skipped: [SkippedPath] = listing.skipped
            await withTaskGroup(of: [SkippedPath].self) { group in
                for child in listing.nodes where child.kind != .file {
                    if cancelFlag.isSet() { break }
                    group.addTask {
                        do {
                            let result = try await DirectoryWalk.measure(
                                url: child.url,
                                parent: volume.url,
                                volumeRoot: volume.url,
                                kind: .folder,
                                gate: gate,
                                shouldCancel: { flag.isSet() },
                                emit: { draft in
                                    if let row = CachedFolder.fromDraft(draft) {
                                        try? cache.upsert(row)
                                        if let count = progress.tick() {
                                            await emit(.progress(folders: count, path: draft.url.path))
                                        }
                                    }
                                }
                            )
                            if let row = CachedFolder.fromDraft(result.node) {
                                try? cache.upsert(row)
                            } else if let identity = FileIdentity.record(for: child.url) {
                                try? cache.upsert(
                                    CachedFolder(
                                        volumeUUID: identity.volumeUUID,
                                        inode: identity.inode,
                                        parentVolumeUUID: volumeIdentity?.volumeUUID,
                                        parentInode: volumeIdentity?.inode,
                                        path: child.url.path,
                                        name: child.name,
                                        size: result.node.size,
                                        logicalSize: result.node.logicalSize
                                    )
                                )
                            }
                            if let count = progress.tick() {
                                await emit(.progress(folders: count, path: child.url.path))
                            }
                            return result.skipped
                        } catch {
                            return []
                        }
                    }
                }
                for await extra in group {
                    skipped.append(contentsOf: extra)
                }
            }
            cache.flush()
            await emit(.volumeFinished(volume.url, skipped: skipped))
        }

        cache.flush()
        await emit(.finished(partial: isPartial || cancelFlag.isSet()))
    }
}
