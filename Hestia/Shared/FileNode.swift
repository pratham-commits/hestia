// One folder, file, or volume in the in-memory map.
// Swift note: `struct` is a value. Copying a FileNode copies its stored properties, not the disk.

internal import Darwin
internal import Foundation

/// Folder, file, or volume.
enum NodeKind: String, Sendable, Hashable {
    case volume
    case folder
    case file
}

/// One folder, file, or volume in the in-memory map.
struct FileNode: Identifiable, Hashable, Sendable {
    /// Path, used as the SwiftUI identity.
    var id: URL { url }

    /// Absolute path.
    var url: URL
    /// Display name.
    var name: String
    /// On-disk size when known, else logical size.
    var size: Int64
    /// Catalog size, which can be smaller than allocated size.
    var logicalSize: Int64
    /// Whether `size` came from allocated size.
    var usesPhysicalSize: Bool
    /// Volume, folder, or file.
    var kind: NodeKind
    /// Volume capacity. Nil for files and folders.
    var capacity: Int64?
    /// Remaining volume space. Nil for files and folders.
    var available: Int64?
    /// Whether this is the internal system disk.
    var isInternal: Bool
    /// Whether the process can read this path.
    var isReadable: Bool
    /// True when this node is a rolled-up "other" group, not a real path.
    var isRollup: Bool
    /// Immediate children, size descending. Directories we have scanned plus files we listed.
    var children: [FileNode]

    /// Whether this node can contain children.
    var isDirectory: Bool { kind != .file }

    /// Size shown in the UI (on-disk when known).
    var displaySize: Int64 { size }

    /// Creates an "other" folder that holds leftover small items.
    static func makeRollup(named name: String, parent: URL, nodes: [FileNode]) -> FileNode {
        let total = nodes.reduce(Int64(0)) { $0 + $1.size }
        let logical = nodes.reduce(Int64(0)) { $0 + $1.logicalSize }
        return FileNode(
            url: parent.appendingPathComponent(name, isDirectory: true),
            name: name,
            size: total,
            logicalSize: logical,
            usesPhysicalSize: nodes.contains(where: \.usesPhysicalSize),
            kind: .folder,
            capacity: nil,
            available: nil,
            isInternal: false,
            isReadable: true,
            isRollup: true,
            children: nodes.sorted { $0.size > $1.size }
        )
    }
}

/// A path the walker could not read.
struct SkippedPath: Identifiable, Hashable, Sendable {
    /// Path identity.
    var id: URL { url }
    /// Unreadable location.
    var url: URL
    /// Short reason such as `unreadable`.
    var reason: String

    /// Folder name for the checklist row.
    var title: String { url.lastPathComponent }

    /// Parent path with the home folder shown as `~`, so two LoginItems
    /// folders can be told apart.
    func displayLocation(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String {
        let parent = url.deletingLastPathComponent().path
        let homePath = home.path
        if parent == homePath { return "~" }
        if parent.hasPrefix(homePath + "/") {
            return "~" + String(parent.dropFirst(homePath.count))
        }
        return parent
    }

    /// Line under the name: why this folder was skipped.
    var displayReason: String { displayReason(hasFullDiskAccess: false) }

    /// Line under the name: why this folder was skipped.
    ///
    /// When Full Disk Access is already on, a TCC-path skip is POSIX, not FDA.
    func displayReason(hasFullDiskAccess: Bool) -> String {
        switch reason {
        case "other volume":
            return "On another volume"
        case "sip":
            return "Protected by SIP"
        case "full disk access":
            return hasFullDiskAccess ? "Permission denied" : "Needs Full Disk Access"
        case "permission":
            return "Permission denied"
        default:
            return "Could not read this folder"
        }
    }

    /// Picks a stored reason from the path, POSIX flags, and the thrown error.
    ///
    /// SIP, Full Disk Access, permission, then a generic unreadable fallback.
    static func classify(
        url: URL,
        error: Error? = nil,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> String {
        if isSealedSystem(url) || isRestrictedBySIP(url) { return "sip" }
        if isFullDiskAccessPath(url, home: home) { return "full disk access" }
        if isPermissionDenied(url, error: error) { return "permission" }
        return "unreadable"
    }

    /// Sealed signed-system paths. The walker never enters `/System`.
    static func isSealedSystem(_ url: URL) -> Bool {
        let path = url.path
        return path == "/System" || path.hasPrefix("/System/")
    }

    /// `SF_RESTRICTED` means System Integrity Protection owns this inode.
    static func isRestrictedBySIP(_ url: URL) -> Bool {
        var st = stat()
        let ok = url.path.withCString { lstat($0, &st) == 0 }
        guard ok else { return false }
        return (st.st_flags & UInt32(SF_RESTRICTED)) != 0
    }

    /// Well-known TCC / Full Disk Access locations, not a live FDA check.
    static func isFullDiskAccessPath(
        _ url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> Bool {
        let path = url.standardizedFileURL.path
        if path.hasPrefix("/Library/Application Support/com.apple.TCC") {
            return true
        }
        let homePath = home.standardizedFileURL.path
        let tccFolders = [
            "/Desktop", "/Documents", "/Downloads", "/Pictures", "/Movies",
        ]
        for folder in tccFolders {
            let prefix = homePath + folder
            if path == prefix || path.hasPrefix(prefix + "/") { return true }
        }
        let library = homePath + "/Library/"
        guard path.hasPrefix(library) else { return false }
        let rest = String(path.dropFirst(library.count))
        let first = rest.split(separator: "/").first.map(String.init) ?? rest
        let protected = Set([
            "Mail", "Messages", "Safari", "Cookies", "Calendars", "Reminders",
            "HomeKit", "IdentityServices", "Suggestions", "Accounts", "Metadata",
            "Containers", "Group Containers", "DoNotDisturb", "StatusKit",
            "PersonalizationPortrait", "Shortcuts",
        ])
        if protected.contains(first) { return true }
        return rest.hasPrefix("Application Support/AddressBook")
            || rest.hasPrefix("Application Support/CallHistory")
            || rest.hasPrefix("Application Support/Knowledge")
            || rest.hasPrefix("Application Support/com.apple.TCC")
    }

    /// POSIX `EACCES`/`EPERM` or Cocoa "no permission" (257).
    static func isPermissionDenied(_ url: URL, error: Error?) -> Bool {
        if let error = error as NSError? {
            if error.domain == NSPOSIXErrorDomain,
               error.code == Int(EACCES) || error.code == Int(EPERM) {
                return true
            }
            if error.domain == NSCocoaErrorDomain, error.code == 257 {
                return true
            }
        }
        if access(url.path, R_OK) != 0 {
            let code = errno
            return code == EACCES || code == EPERM
        }
        return false
    }

    /// Unique skipped folders, parents only, path order.
    ///
    /// If Mail is skipped, Mail/V3 is not listed again. Same URL twice
    /// collapses to one row. Nested map folders only see skips under that
    /// folder, so Macintosh HD's `/private/var` rows do not follow you into
    /// Application Support. `/private/var/folders` is per-user cache noise.
    static func checklist(_ skipped: [SkippedPath], under current: URL? = nil) -> [SkippedPath] {
        var seen: Set<URL> = []
        var unique: [SkippedPath] = []
        for item in skipped where seen.insert(item.url).inserted {
            if isHiddenSystemSkip(item.url) { continue }
            unique.append(item)
        }
        let sorted = unique.sorted {
            $0.url.path.localizedCaseInsensitiveCompare($1.url.path) == .orderedAscending
        }
        let scoped = scopedSkips(sorted, under: current)
        return scoped.filter { item in
            let path = item.url.path
            return !scoped.contains { parent in
                parent.url != item.url && path.hasPrefix(parent.url.path + "/")
            }
        }
    }

    /// Banner count: "3 folders could not be read."
    static func summaryLine(_ skipped: [SkippedPath], under current: URL? = nil) -> String? {
        let rows = checklist(skipped, under: current)
        switch rows.count {
        case 0:
            return nil
        case 1:
            return "1 folder could not be read."
        default:
            return "\(rows.count) folders could not be read."
        }
    }

    /// Per-user cache dirs that fail POSIX by design. Not a user unread folder.
    static func isHiddenSystemSkip(_ url: URL) -> Bool {
        let path = url.path
        return path == "/private/var/folders" || path.hasPrefix("/private/var/folders/")
    }

    /// Whole-disk skips stay on the volume root. Deeper folders see only their tree.
    static func scopedSkips(_ skipped: [SkippedPath], under current: URL?) -> [SkippedPath] {
        guard let current, current != HestiaURLs.volumes else { return skipped }
        let currentPath = current.path
        if currentPath == "/" { return skipped }
        return skipped.filter { item in
            let path = item.url.path
            return path == currentPath || path.hasPrefix(currentPath + "/")
        }
    }
}

/// Rules for opening a folder on the map. Listing is cheap; remeasure is not.
enum FolderReveal {
    /// Enter never waits on `remeasureOneLevel`. Sizes come from the cache.
    static let remeasureBeforeShowingListing = false

    /// Child folders to list in the background after the current folder paints.
    static let prefetchLimit = 4

    /// Relist a dirty folder when it is the one on screen or already expanded.
    static func shouldRelistDirty(
        _ url: URL,
        current: URL,
        nested: Set<URL>,
        listed: Set<URL>
    ) -> Bool {
        url == current || nested.contains(url) || listed.contains(url)
    }

    /// A change inside a child must not force-relist the parent. That was
    /// Application Support loading on every Slack write.
    static let relistParentWhenChildChanges = false
}

/// Progress of the background walk.
enum ScanPhase: Equatable, Sendable {
    case idle
    case scanning
    case complete
    case incomplete
}

/// Synthetic URLs that do not exist on disk.
enum HestiaURLs {
    /// Root of the volumes list.
    static let volumes = URL(string: "hestia://volumes")!

    /// POSIX path for Finder Go to Folder. Nil for the synthetic volumes root.
    static func finderPastePath(for url: URL) -> String? {
        if url == volumes { return nil }
        if url.scheme == "hestia" { return nil }
        return url.path
    }

    /// Throwaway folder for live Trash tests. Never Pratham's real files.
    static var trashLab: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("prods/hestia-trash-lab", isDirectory: true)
    }
}

extension FileNode {
    /// A one-off node for a job row that is not yet in the map tree.
    static func jobItem(
        url: URL,
        size: Int64,
        kind: NodeKind = .file
    ) -> FileNode {
        FileNode(
            url: url,
            name: url.lastPathComponent,
            size: size,
            logicalSize: size,
            usesPhysicalSize: true,
            kind: kind,
            capacity: nil,
            available: nil,
            isInternal: false,
            isReadable: true,
            isRollup: false,
            children: []
        )
    }
}
