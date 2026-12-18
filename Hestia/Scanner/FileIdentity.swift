// Volume UUID plus inode. Paths rename; this pair is the cache key.
// Swift note: `lstat` is the POSIX call that reads an inode without
// following a symlink. We need Darwin for that C struct.

internal import Darwin
internal import Foundation

/// The stable identity of a file or folder on one volume.
struct FileIdentity: Sendable, Hashable {
    /// `URLResourceValues.volumeUUIDString`, or a path fallback in tests.
    var volumeUUID: String
    /// POSIX inode (`st_ino`).
    var inode: UInt64

    /// Drops the `/.nofollow` prefix FSEvents adds on recent macOS.
    static func path(fromFSEvents path: String) -> String {
        var trimmed = path
        if trimmed.hasPrefix("/.nofollow/") {
            trimmed = String(trimmed.dropFirst("/.nofollow".count))
        } else if trimmed.hasPrefix("/.nofollow") {
            trimmed = String(trimmed.dropFirst("/.nofollow".count))
            if !trimmed.hasPrefix("/") {
                trimmed = "/" + trimmed
            }
        }
        return URL(fileURLWithPath: trimmed).standardizedFileURL.path
    }

    /// Reads volume UUID and inode for `url`.
    ///
    /// - Returns: `nil` when the path cannot be stated.
    static func record(for url: URL) -> FileIdentity? {
        var st = stat()
        let ok = url.path.withCString { lstat($0, &st) == 0 }
        guard ok else { return nil }
        let uuid = (try? url.resourceValues(forKeys: [.volumeUUIDStringKey]))?.volumeUUIDString
            ?? "path:\(url.path)"
        return FileIdentity(volumeUUID: uuid, inode: UInt64(st.st_ino))
    }
}
