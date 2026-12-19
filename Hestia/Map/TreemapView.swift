// SwiftUI wrapper around the AppKit treemap.
// Swift note: `NSViewRepresentable` is the bridge. SwiftUI owns the window;
// this type plants our NSView inside it and copies state across.

internal import SwiftUI

/// SwiftUI host for `TreemapNSView`.
struct TreemapView: NSViewRepresentable {
    var nodes: [FileNode]
    var nested: Set<URL>
    var selected: URL?
    var selectedURLs: Set<URL>
    var isSelecting: Bool
    var parentURL: URL
    var childrenOf: (URL) -> [FileNode]
    var onSelect: (FileNode) -> Void
    var onToggleSelect: (FileNode) -> Void
    var onNest: (FileNode) -> Void
    var onEnter: (FileNode) -> Void
    var onCollapse: (URL) -> Void
    var ownerOf: (URL) -> FolderOwner? = { _ in nil }

    func makeNSView(context: Context) -> TreemapNSView {
        let view = TreemapNSView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.layoutArea)
        view.setAccessibilityLabel("Storage map")
        view.onSelect = onSelect
        view.onToggleSelect = onToggleSelect
        view.onNest = onNest
        view.onEnter = onEnter
        view.onCollapse = onCollapse
        view.ownerOf = ownerOf
        return view
    }

    func updateNSView(_ view: TreemapNSView, context: Context) {
        view.onSelect = onSelect
        view.onToggleSelect = onToggleSelect
        view.onNest = onNest
        view.onEnter = onEnter
        view.onCollapse = onCollapse
        view.ownerOf = ownerOf
        view.selectedURL = selected
        view.selectedURLs = selectedURLs
        view.isSelecting = isSelecting
        view.sourceNodes = nodes
        view.nested = nested
        view.parentURL = parentURL
        view.childrenOf = childrenOf
        view.relayout()
    }
}
