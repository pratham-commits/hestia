// SwiftUI wrapper around the AppKit treemap.
// Swift note: `NSViewRepresentable` is the bridge. SwiftUI owns the window;
// this type plants our NSView inside it and copies state across.

internal import SwiftUI

/// SwiftUI host for `TreemapNSView`.
struct TreemapView: NSViewRepresentable {
    var nodes: [FileNode]
    var nested: Set<URL>
    var selected: URL?
    var parentURL: URL
    var childrenOf: (URL) -> [FileNode]
    var onSelect: (FileNode) -> Void
    var onNest: (FileNode) -> Void
    var onEnter: (FileNode) -> Void
    var onCollapse: (URL) -> Void

    func makeNSView(context: Context) -> TreemapNSView {
        let view = TreemapNSView()
        view.onSelect = onSelect
        view.onNest = onNest
        view.onEnter = onEnter
        view.onCollapse = onCollapse
        return view
    }

    func updateNSView(_ view: TreemapNSView, context: Context) {
        view.onSelect = onSelect
        view.onNest = onNest
        view.onEnter = onEnter
        view.onCollapse = onCollapse
        view.selectedURL = selected
        view.sourceNodes = nodes
        view.nested = nested
        view.parentURL = parentURL
        view.childrenOf = childrenOf
        view.relayout()
    }
}
