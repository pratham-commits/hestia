// One folder, file, or volume in the in-memory map.
// Swift note: `struct` is a value. Copying a FileNode copies its stored properties, not the disk.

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
