// Path, size, and Move to Trash for the selected tiles or rows.
// Swift note: this view only *asks* AppState to open the preview. It never
// calls FileManager.

internal import AppKit
internal import SwiftUI

/// Selected tile or row: name, size, path, and Trash when allowed.
struct InspectBar: View {
    @Environment(AppState.self) private var state
    var dark: Bool
    /// Show in Finder, used by the Applications job.
    var showsReveal = false
    /// Job-specific why-line. When set, replaces the generic size subtitle.
    var extraWhy: String? = nil

    var body: some View {
        let nodes = inspectNodes
        if !nodes.isEmpty {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(pathLine(nodes))
                        .font(Hearth.mono(11.5))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .textSelection(.enabled)
                    Text(extraWhy ?? whyLine(nodes))
                        .font(Hearth.ui(12))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                if showsReveal, nodes.count == 1 {
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([nodes[0].url])
                    }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.ember(dark: dark))
                }
                if nodes.contains(where: { state.canTrash($0) }) {
                    Button(trashTitle(nodes)) {
                        state.beginTrash(of: nodes)
                    }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(12, weight: .semibold))
                    .foregroundStyle(Hearth.ember(dark: dark))
                } else if let node = nodes.first {
                    Text(blockedCopy(node))
                        .font(Hearth.ui(12))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
            }
            .padding(.top, 10)
        }
    }

    /// Multi-select set, or the single inspect target.
    private var inspectNodes: [FileNode] {
        let many = state.selectedNodes
        if !many.isEmpty { return many }
        if state.isSelecting { return [] }
        if let url = state.selectedURL, let node = state.node(at: url) {
            return [node]
        }
        return []
    }

    private func pathLine(_ nodes: [FileNode]) -> String {
        if nodes.count == 1 { return nodes[0].url.path }
        return "\(nodes.count) items selected"
    }

    private func whyLine(_ nodes: [FileNode]) -> String {
        if nodes.count == 1 { return whyLine(nodes[0]) }
        let total = nodes.reduce(Int64(0)) { $0 + $1.size }
        return "\(ByteSize.format(total)) on disk"
    }

    private func trashTitle(_ nodes: [FileNode]) -> String {
        let n = nodes.filter { state.canTrash($0) }.count
        if n <= 1 { return "Move to Trash" }
        return "Move \(n) to Trash"
    }

    private func whyLine(_ node: FileNode) -> String {
        let size = node.capacity.map { ByteSize.formatUsed(node.size, of: $0) } ?? ByteSize.format(node.size)
        if node.isRollup {
            return "Rolled-up smaller items · \(size) on disk"
        }
        let sizeLine: String
        if !node.usesPhysicalSize {
            sizeLine = "\(size) logical"
        } else {
            sizeLine = "\(size) on disk"
        }
        if let owner = state.owner(of: node.url) {
            return "\(owner.ownedByLine) · \(sizeLine)"
        }
        return sizeLine
    }

    private func blockedCopy(_ node: FileNode) -> String {
        if node.isRollup {
            return "Listed, not removable"
        }
        if let reason = ProtectedPaths.blockReason(for: node.url) {
            return reason
        }
        return "Listed, not removable"
    }
}
