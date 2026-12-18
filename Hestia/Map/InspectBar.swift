// Path, size, and Move to Trash for the selected tile.
// Swift note: this view only *asks* AppState to open the preview. It never
// calls FileManager.

internal import SwiftUI

/// Selected tile or row: name, size, path, and Trash when allowed.
struct InspectBar: View {
    @Environment(AppState.self) private var state
    var node: FileNode?
    var dark: Bool

    var body: some View {
        if let node, node.url != HestiaURLs.volumes {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(node.url.path)
                        .font(Hearth.mono(11.5))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .textSelection(.enabled)
                    Text(whyLine(node))
                        .font(Hearth.ui(12))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                if state.canTrash(node) {
                    Button("Move to Trash") {
                        state.beginTrash(of: node)
                    }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(12, weight: .semibold))
                    .foregroundStyle(Hearth.ember(dark: dark))
                } else {
                    Text(blockedCopy(node))
                        .font(Hearth.ui(12))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
            }
            .padding(.top, 10)
        }
    }

    private func whyLine(_ node: FileNode) -> String {
        let size = node.capacity.map { ByteSize.formatUsed(node.size, of: $0) } ?? ByteSize.format(node.size)
        if node.isRollup {
            return "Rolled-up smaller items · \(size) on disk"
        }
        if !node.usesPhysicalSize {
            return "\(size) logical"
        }
        return "\(size) on disk"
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
