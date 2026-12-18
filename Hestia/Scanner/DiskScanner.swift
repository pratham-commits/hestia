// Background disk scan. The window must stay clickable while this runs.
// Swift note: an `actor` is a type that runs its methods one at a time. The
// scanner lives off the main thread; it sends `ScanEvent` values to the UI.

internal import Foundation

/// One update from the background walker.
enum ScanEvent: Sendable {
    case volumes([VolumeDraft])
    case node(NodeDraft)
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

/// Background volume walk. Yields `ScanEvent` values for the UI.
actor DiskScanner {
    private let cancelFlag = CancelFlag()

    /// Stops the in-flight walk.
    func cancel() {
        cancelFlag.set()
    }

    /// Walks every mounted volume and yields tree updates.
    func scanAllVolumes(isPartial: Bool, emit: @escaping @Sendable (ScanEvent) async -> Void) async {
        cancelFlag.reset()
        let volumes = VolumeProbe.mountedVolumes()
        await emit(.volumes(volumes))
        if volumes.isEmpty {
            await emit(.finished(partial: true))
            return
        }

        let gate = WalkGate(limit: 6)
        let flag = cancelFlag
        for volume in volumes {
            if cancelFlag.isSet() { break }
            // Show the volume row immediately, then fill its children.
            await emit(
                .node(
                    NodeDraft(
                        url: volume.url,
                        parentURL: HestiaURLs.volumes,
                        name: volume.name,
                        size: volume.used,
                        logicalSize: volume.used,
                        usesPhysical: true,
                        kind: .volume,
                        capacity: volume.capacity,
                        available: volume.available,
                        isInternal: volume.isInternal,
                        isReadable: true
                    )
                )
            )

            let listed: [NodeDraft]
            let listSkipped: [SkippedPath]
            (listed, listSkipped) = await Task.detached(priority: .userInitiated) {
                DirectoryWalk.listImmediate(url: volume.url)
            }.value
            for skip in listSkipped { await emit(.skipped(skip)) }
            // Show every immediate child before measuring, or one huge folder
            // walk would leave the map empty except a 0 B stub.
            for child in listed {
                if cancelFlag.isSet() { break }
                await emit(.node(child))
            }

            var skipped: [SkippedPath] = listSkipped
            await withTaskGroup(of: [SkippedPath].self) { group in
                for child in listed where child.kind != .file {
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
                                emit: { draft in await emit(.node(draft)) }
                            )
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

            await emit(.volumeFinished(volume.url, skipped: skipped))
        }

        await emit(.finished(partial: isPartial || cancelFlag.isSet()))
    }
}
