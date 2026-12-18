// Folder vs file outline glyphs used on map tiles and list rows.
// Swift note: a `View` is a piece of UI. This one picks the shrine folder or file mark.

internal import SwiftUI

/// Folder or file outline mark for tiles and list rows.
struct KindGlyph: View {
    var isFile: Bool
    var size: CGFloat = 13
    var color: Color

    var body: some View {
        ShrineImage(icon: isFile ? .file : .folder, size: size, color: color)
    }
}

/// Whether a node should draw as a file glyph.
enum NodeKindStyle {
    /// Packages (.app) and names with a file extension count as files.
    static func isFile(_ node: FileNode) -> Bool {
        if node.kind == .file { return true }
        if node.kind == .volume { return false }
        if !node.children.isEmpty { return false }
        return hasFileExtension(node.name)
    }

    static func hasFileExtension(_ name: String) -> Bool {
        // ".gitignore" is not a file extension in the Finder sense we want.
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return false }
        let ext = name[name.index(after: dot)...]
        return (1...12).contains(ext.count) && ext.allSatisfy { $0.isLetter || $0.isNumber }
    }
}
