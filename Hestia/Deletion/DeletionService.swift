// The only code in Hestia that may move files to Trash.
// Swift note: UI and the scanner call this. They never call FileManager themselves.

internal import Foundation

/// One path the user confirmed for Trash.
struct TrashItem: Identifiable, Hashable, Sendable {
    /// Path identity.
    var id: URL { url }
    /// File or folder to move.
    var url: URL
    /// Display name.
    var name: String
    /// On-disk size shown in the preview.
    var size: Int64
    /// Why this row is in the preview, in one short line.
    var why: String
}

/// Why a Trash request was refused.
enum DeletionRefusal: Error, Equatable {
    /// Path sits on the denylist.
    case protected(URL, reason: String)
    /// Path is gone before we could move it.
    case missing(URL)
    /// `FileManager.trashItem` failed after we already checked the denylist.
    case failed(URL, message: String)
}

/// Moves confirmed, unprotected paths to Trash. Nothing else in the app does this.
enum DeletionService {
    /// Checks every URL. Stops on the first protected or missing path.
    ///
    /// - Throws: `DeletionRefusal` for the first path that cannot go to Trash.
    static func validate(
        _ urls: [URL],
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        hestiaBundle: URL = Bundle.main.bundleURL,
        fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) throws {
        for url in urls {
            if let reason = ProtectedPaths.blockReason(
                for: url,
                home: home,
                hestiaBundle: hestiaBundle
            ) {
                throw DeletionRefusal.protected(url, reason: reason)
            }
            if !fileExists(url) {
                throw DeletionRefusal.missing(url)
            }
        }
    }

    /// Moves each path to Trash, in order. Validates the whole list first.
    ///
    /// Finder Put Back still works because this uses `trashItem`, not `removeItem`.
    ///
    /// - Returns: Paths that actually moved.
    /// - Throws: `DeletionRefusal` if validation fails, or if a move fails.
    ///   Paths moved before a mid-list failure stay in Trash.
    static func trash(
        _ urls: [URL],
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        hestiaBundle: URL = Bundle.main.bundleURL,
        fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) },
        moveToTrash: (URL) throws -> Void = { url in
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        }
    ) throws -> [URL] {
        try validate(
            urls,
            home: home,
            hestiaBundle: hestiaBundle,
            fileExists: fileExists
        )
        var moved: [URL] = []
        for url in urls {
            do {
                try moveToTrash(url)
                moved.append(url)
            } catch let refusal as DeletionRefusal {
                throw refusal
            } catch {
                throw DeletionRefusal.failed(url, message: error.localizedDescription)
            }
        }
        return moved
    }
}
