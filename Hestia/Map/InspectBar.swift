// Path and size for the selected tile. Milestone 1 is read-only: no Trash.
// Swift note: this view only *shows* data. It never deletes.

internal import SwiftUI

/// Selected tile or row: name, size, path. Read only.
struct InspectBar: View {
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
                Text("Listed, not removable")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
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
}
