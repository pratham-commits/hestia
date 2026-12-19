// On-disk folder sizes, keyed by volume UUID and inode.
// Swift note: SQLite is part of macOS. This actor is the only code that
// talks to the database, so the UI never shares a connection.

internal import Foundation
internal import SQLite3

/// One folder row in the size cache.
struct CachedFolder: Sendable, Hashable {
    /// Volume UUID of this folder.
    var volumeUUID: String
    /// Inode of this folder.
    var inode: UInt64
    /// Volume UUID of the parent folder, if any.
    var parentVolumeUUID: String?
    /// Inode of the parent folder, if any.
    var parentInode: UInt64?
    /// Absolute path, used as a label and for FSEvents.
    var path: String
    /// Display name.
    var name: String
    /// Allocated size of the tree under this folder.
    var size: Int64
    /// Catalog size of the tree under this folder.
    var logicalSize: Int64

    /// Cache key.
    var identity: FileIdentity {
        FileIdentity(volumeUUID: volumeUUID, inode: inode)
    }
}

/// Folder-size SQLite cache. Incomplete caches are ignored on the next launch.
///
/// A class with a lock, not an actor, so opening the file can happen in `init`.
final class SizeCache: @unchecked Sendable {
    private let lock = NSRecursiveLock()
    private var db: OpaquePointer?
    private var pendingUpserts = 0
    private var inTransaction = false

    /// Whether a finished first scan is stored.
    private(set) var isComplete = false
    /// Whether that finished scan had Full Disk Access.
    private(set) var finishedWithFullDiskAccess = false
    /// Last FSEvents id we consumed. Zero means none.
    private(set) var lastEventID: UInt64 = 0

    /// Directory that holds `size-cache.sqlite`.
    static func directory() -> URL {
        if let override = ProcessInfo.processInfo.environment["HESTIA_CACHE_DIRECTORY"],
           !override.isEmpty {
            return URL(fileURLWithPath: override, isDirectory: true)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Hestia", isDirectory: true)
    }

    /// Opens (or creates) the cache at `directory`.
    ///
    /// - Throws: When SQLite cannot open the file.
    init(directory: URL = SizeCache.directory()) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("size-cache.sqlite")
        var opened: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let status = file.path.withCString { path in
            sqlite3_open_v2(path, &opened, flags, nil)
        }
        guard status == SQLITE_OK, let opened else {
            if let opened { sqlite3_close(opened) }
            throw SizeCacheError.openFailed(status)
        }
        db = opened
        sqlite3_busy_timeout(opened, 5000)
        try exec("PRAGMA journal_mode=WAL;")
        try exec("PRAGMA synchronous=NORMAL;")
        try exec(
            """
            CREATE TABLE IF NOT EXISTS folders (
              volume_uuid TEXT NOT NULL,
              inode INTEGER NOT NULL,
              parent_volume_uuid TEXT,
              parent_inode INTEGER,
              path TEXT NOT NULL,
              name TEXT NOT NULL,
              size INTEGER NOT NULL,
              logical_size INTEGER NOT NULL,
              PRIMARY KEY (volume_uuid, inode)
            );
            """
        )
        try exec(
            """
            CREATE INDEX IF NOT EXISTS folders_parent
            ON folders (parent_volume_uuid, parent_inode);
            """
        )
        try exec(
            """
            CREATE TABLE IF NOT EXISTS meta (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            );
            """
        )
        isComplete = (try meta("complete")) == "1"
        finishedWithFullDiskAccess = (try meta("fda")) == "1"
        lastEventID = UInt64(try meta("last_event_id") ?? "0") ?? 0
    }

    /// Closes the database.
    func close() {
        lock.lock()
        defer { lock.unlock() }
        commitIfNeeded()
        if let db {
            sqlite3_close(db)
            self.db = nil
        }
    }

    /// Clears folders and marks the cache incomplete so the next launch waits.
    func resetForFullScan() throws {
        lock.lock()
        defer { lock.unlock() }
        isComplete = false
        finishedWithFullDiskAccess = false
        lastEventID = 0
        try exec("DELETE FROM folders;")
        try setMeta("complete", "0")
        try setMeta("fda", "0")
        try setMeta("last_event_id", "0")
    }

    /// Writes `folder`, inserting or replacing by identity.
    func upsert(_ folder: CachedFolder) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { throw SizeCacheError.closed }
        beginIfNeeded()
        var statement: OpaquePointer?
        let sql = """
            INSERT OR REPLACE INTO folders
            (volume_uuid, inode, parent_volume_uuid, parent_inode, path, name, size, logical_size)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?);
            """
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw SizeCacheError.prepareFailed
        }
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, folder.volumeUUID)
        sqlite3_bind_int64(statement, 2, Int64(bitPattern: folder.inode))
        if let parentUUID = folder.parentVolumeUUID {
            bindText(statement, 3, parentUUID)
        } else {
            sqlite3_bind_null(statement, 3)
        }
        if let parentInode = folder.parentInode {
            sqlite3_bind_int64(statement, 4, Int64(bitPattern: parentInode))
        } else {
            sqlite3_bind_null(statement, 4)
        }
        bindText(statement, 5, folder.path)
        bindText(statement, 6, folder.name)
        sqlite3_bind_int64(statement, 7, folder.size)
        sqlite3_bind_int64(statement, 8, folder.logicalSize)
        guard sqlite3_step(statement) == SQLITE_DONE else { throw SizeCacheError.stepFailed }
        pendingUpserts += 1
        if pendingUpserts >= 200 {
            commitIfNeeded()
        }
    }

    /// Commits a pending write batch.
    func flush() {
        lock.lock()
        defer { lock.unlock() }
        commitIfNeeded()
    }

    /// Marks the first scan finished. Later launches may hydrate from this file.
    func markComplete(finishedWithFullDiskAccess: Bool, lastEventID: UInt64) throws {
        lock.lock()
        defer { lock.unlock() }
        commitIfNeeded()
        isComplete = true
        self.finishedWithFullDiskAccess = finishedWithFullDiskAccess
        self.lastEventID = lastEventID
        try setMeta("complete", "1")
        try setMeta("fda", finishedWithFullDiskAccess ? "1" : "0")
        try setMeta("last_event_id", String(lastEventID))
    }

    /// Stores the latest FSEvents id we handled.
    func storeLastEventID(_ value: UInt64) throws {
        lock.lock()
        defer { lock.unlock() }
        lastEventID = value
        try setMeta("last_event_id", String(value))
    }

    /// Folder row for `identity`, if we have one.
    func folder(_ identity: FileIdentity) throws -> CachedFolder? {
        lock.lock()
        defer { lock.unlock() }
        commitIfNeeded()
        guard let db else { throw SizeCacheError.closed }
        let sql = """
            SELECT volume_uuid, inode, parent_volume_uuid, parent_inode, path, name, size, logical_size
            FROM folders WHERE volume_uuid = ? AND inode = ? LIMIT 1;
            """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw SizeCacheError.prepareFailed
        }
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, identity.volumeUUID)
        sqlite3_bind_int64(statement, 2, Int64(bitPattern: identity.inode))
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return row(statement)
    }

    /// Folder row for `url`, if the path still exists and is cached.
    func folder(at url: URL) throws -> CachedFolder? {
        guard let identity = FileIdentity.record(for: url) else { return nil }
        return try folder(identity)
    }

    /// Drops a folder that is gone from disk, plus every cached descendant.
    ///
    /// - Parameter path: Absolute path as stored, or an FSEvents `/.nofollow` path.
    func deleteTree(at path: String) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { throw SizeCacheError.closed }
        beginIfNeeded()
        let normalized = FileIdentity.path(fromFSEvents: path)
        let nofollow = "/.nofollow" + normalized
        let sql = """
            DELETE FROM folders
            WHERE path = ?1
               OR path LIKE ?2
               OR path = ?3
               OR path LIKE ?4;
            """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw SizeCacheError.prepareFailed
        }
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, normalized)
        bindText(statement, 2, normalized + "/%")
        bindText(statement, 3, nofollow)
        bindText(statement, 4, nofollow + "/%")
        guard sqlite3_step(statement) == SQLITE_DONE else { throw SizeCacheError.stepFailed }
        pendingUpserts += 1
    }

    /// Immediate cached children of `parent`.
    func children(of parent: FileIdentity) throws -> [CachedFolder] {
        lock.lock()
        defer { lock.unlock() }
        commitIfNeeded()
        guard let db else { throw SizeCacheError.closed }
        let sql = """
            SELECT volume_uuid, inode, parent_volume_uuid, parent_inode, path, name, size, logical_size
            FROM folders
            WHERE parent_volume_uuid = ? AND parent_inode = ?
            ORDER BY size DESC;
            """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw SizeCacheError.prepareFailed
        }
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, parent.volumeUUID)
        sqlite3_bind_int64(statement, 2, Int64(bitPattern: parent.inode))
        var rows: [CachedFolder] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(row(statement))
        }
        return rows
    }

    private func row(_ statement: OpaquePointer) -> CachedFolder {
        CachedFolder(
            volumeUUID: string(statement, 0) ?? "",
            inode: UInt64(bitPattern: sqlite3_column_int64(statement, 1)),
            parentVolumeUUID: string(statement, 2),
            parentInode: sqlite3_column_type(statement, 3) == SQLITE_NULL
                ? nil
                : UInt64(bitPattern: sqlite3_column_int64(statement, 3)),
            path: string(statement, 4) ?? "",
            name: string(statement, 5) ?? "",
            size: sqlite3_column_int64(statement, 6),
            logicalSize: sqlite3_column_int64(statement, 7)
        )
    }

    private func meta(_ key: String) throws -> String? {
        guard let db else { throw SizeCacheError.closed }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT value FROM meta WHERE key = ? LIMIT 1;", -1, &statement, nil) == SQLITE_OK,
              let statement else {
            throw SizeCacheError.prepareFailed
        }
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, key)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return string(statement, 0)
    }

    private func setMeta(_ key: String, _ value: String) throws {
        guard let db else { throw SizeCacheError.closed }
        var statement: OpaquePointer?
        let sql = "INSERT OR REPLACE INTO meta (key, value) VALUES (?, ?);"
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw SizeCacheError.prepareFailed
        }
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, key)
        bindText(statement, 2, value)
        guard sqlite3_step(statement) == SQLITE_DONE else { throw SizeCacheError.stepFailed }
    }

    private func beginIfNeeded() {
        guard !inTransaction, let db else { return }
        sqlite3_exec(db, "BEGIN;", nil, nil, nil)
        inTransaction = true
        pendingUpserts = 0
    }

    private func commitIfNeeded() {
        guard inTransaction, let db else { return }
        sqlite3_exec(db, "COMMIT;", nil, nil, nil)
        inTransaction = false
        pendingUpserts = 0
    }

    private func exec(_ sql: String) throws {
        guard let db else { throw SizeCacheError.closed }
        var error: UnsafeMutablePointer<CChar>?
        let status = sqlite3_exec(db, sql, nil, nil, &error)
        if let error {
            sqlite3_free(error)
        }
        if status != SQLITE_OK {
            throw SizeCacheError.execFailed(status)
        }
    }

    private func bindText(_ statement: OpaquePointer, _ index: Int32, _ value: String) {
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        _ = value.withCString { pointer in
            sqlite3_bind_text(statement, index, pointer, -1, transient)
        }
    }

    private func string(_ statement: OpaquePointer, _ index: Int32) -> String? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else { return nil }
        guard let bytes = sqlite3_column_text(statement, index) else { return nil }
        return String(cString: bytes)
    }
}

/// Failures opening or writing the size cache.
enum SizeCacheError: Error {
    /// `sqlite3_open_v2` failed.
    case openFailed(Int32)
    /// The connection was already closed.
    case closed
    /// `sqlite3_prepare_v2` failed.
    case prepareFailed
    /// `sqlite3_step` failed.
    case stepFailed
    /// `sqlite3_exec` failed.
    case execFailed(Int32)
}
