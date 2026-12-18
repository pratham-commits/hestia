// One folder, file, or volume in the in-memory map.
// Swift note: `struct` is a value. Copying a FileNode copies its stored properties, not the disk.

import Foundation

enum NodeKind: String, Sendable, Hashable {
    case volume
    case folder
    case file
}

struct FileNode: Identifiable, Hashable, Sendable {
    /// `id` is the path. SwiftUI lists need Identifiable.
    var id: URL { url }

    var url: URL
    var name: String
    var size: Int64
    var logicalSize: Int64
    var usesPhysicalSize: Bool
    var kind: NodeKind
    /// Volume capacity. Nil for files and folders.
    var capacity: Int64?
    var available: Int64?
    var isInternal: Bool
    var isReadable: Bool
    /// True when this node is a rolled-up "other" group, not a real path.
    var isRollup: Bool
    /// Immediate children, size descending. Directories we have scanned plus files we listed.
    var children: [FileNode]

    var isDirectory: Bool { kind != .file }

    var displaySize: Int64 { size }

    static func rollup(named name: String, parent: URL, nodes: [FileNode]) -> FileNode {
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

struct SkippedPath: Identifiable, Hashable, Sendable {
    var id: URL { url }
    var url: URL
    var reason: String
}

enum ScanPhase: Equatable, Sendable {
    case idle
    case scanning
    case complete
    case incomplete
}

/// Synthetic URL for the volumes list. Not a real folder on disk.
enum HestiaURLs {
    static let volumes = URL(string: "hestia://volumes")!
}
