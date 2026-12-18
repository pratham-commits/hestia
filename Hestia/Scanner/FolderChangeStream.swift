// Long-lived FSEvents mailbox. The callback only records paths.
// Swift note: this is a class, not an actor, because the C callback needs a
// stable pointer (`Unmanaged`) to the same object.

internal import CoreServices
internal import Foundation

/// One batch of directory changes from the kernel.
struct FolderChangeBatch: Sendable {
    /// Paths the kernel named.
    var paths: [String]
    /// True when we must walk a subtree, not just relist one folder.
    var mustScan: Bool
    /// Highest event id in this batch.
    var lastEventID: UInt64
}

/// Directory-level FSEventStream. No per-file events.
final class FolderChangeStream: @unchecked Sendable {
    private let queue = DispatchQueue(label: "app.hestia.fsevents")
    private var stream: FSEventStreamRef?
    private let handler: @Sendable (FolderChangeBatch) -> Void
    private let ignoredPrefix: String

    /// Creates a stream that reports coalesced directory changes.
    ///
    /// - Parameters:
    ///   - paths: Local volume roots to watch.
    ///   - sinceWhen: Last event id we persisted, or `0` for “now”.
    ///   - ignoredPrefix: Paths under this prefix are our cache, not user files.
    ///   - handler: Called off the main actor. Keep it cheap.
    init(
        paths: [String],
        sinceWhen: FSEventStreamEventId,
        ignoredPrefix: String,
        handler: @escaping @Sendable (FolderChangeBatch) -> Void
    ) {
        self.handler = handler
        self.ignoredPrefix = ignoredPrefix
        let cfPaths = paths as CFArray
        let since = sinceWhen == 0 ? FSEventStreamEventId(kFSEventStreamEventIdSinceNow) : sinceWhen
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagUseCFTypes
                | kFSEventStreamCreateFlagIgnoreSelf
                | kFSEventStreamCreateFlagWatchRoot
        )
        stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            hestiaFSEventsCallback,
            &context,
            cfPaths,
            since,
            2.0,
            flags
        )
        if let stream {
            FSEventStreamSetDispatchQueue(stream, queue)
        }
    }

    /// Starts delivering events.
    func start() {
        guard let stream else { return }
        FSEventStreamStart(stream)
    }

    /// Stops and releases the stream.
    func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    deinit {
        stop()
    }

    /// Caches, logs, and agent scratch. Remeasuring these would thrash the map.
    private static func isNoisy(_ path: String) -> Bool {
        let markers = [
            "/Library/Caches",
            "/Library/Logs",
            "/Library/Biome",
            "/Library/DuetExpertCenter",
            "/Application Support/Cursor",
            "/Containers/",
            "/Group Containers/",
            "/.cursor/",
            "/node_modules/",
            "/.sync",
            "/private/var/",
            "/var/",
            "/tmp/",
            "/.Trash",
        ]
        return markers.contains { path.contains($0) }
    }

    fileprivate func handle(
        numEvents: Int,
        eventPaths: UnsafeMutableRawPointer,
        eventFlags: UnsafePointer<FSEventStreamEventFlags>,
        eventIds: UnsafePointer<FSEventStreamEventId>
    ) {
        let array = Unmanaged<NSArray>.fromOpaque(eventPaths).takeUnretainedValue()
        var paths: [String] = []
        var mustScan = false
        var last: UInt64 = 0
        for index in 0..<numEvents {
            let flags = eventFlags[index]
            last = max(last, UInt64(eventIds[index]))
            if flags & UInt32(kFSEventStreamEventFlagHistoryDone) != 0 {
                continue
            }
            if flags & UInt32(
                kFSEventStreamEventFlagMustScanSubDirs
                    | kFSEventStreamEventFlagUserDropped
                    | kFSEventStreamEventFlagKernelDropped
            ) != 0 {
                mustScan = true
            }
            guard index < array.count, let rawPath = array[index] as? String else { continue }
            if rawPath == "/.nofollow" || rawPath == "/.resolve" { continue }
            let path = FileIdentity.path(fromFSEvents: rawPath)
            if path.hasPrefix(ignoredPrefix) { continue }
            if path.contains("/Application Support/Hestia") { continue }
            if Self.isNoisy(path) { continue }
            paths.append(path)
        }
        guard !paths.isEmpty || mustScan else {
            if last > 0 {
                handler(FolderChangeBatch(paths: [], mustScan: false, lastEventID: last))
            }
            return
        }
        handler(FolderChangeBatch(paths: paths, mustScan: mustScan, lastEventID: last))
    }
}

private func hestiaFSEventsCallback(
    stream: ConstFSEventStreamRef,
    clientCallBackInfo: UnsafeMutableRawPointer?,
    numEvents: Int,
    eventPaths: UnsafeMutableRawPointer,
    eventFlags: UnsafePointer<FSEventStreamEventFlags>,
    eventIds: UnsafePointer<FSEventStreamEventId>
) {
    guard let clientCallBackInfo else { return }
    let watcher = Unmanaged<FolderChangeStream>.fromOpaque(clientCallBackInfo).takeUnretainedValue()
    watcher.handle(
        numEvents: numEvents,
        eventPaths: eventPaths,
        eventFlags: eventFlags,
        eventIds: eventIds
    )
}
