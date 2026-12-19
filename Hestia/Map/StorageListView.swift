// Finder-style list of the current folder. Volumes first at the top.
// Single-click expands children under the row. Double-click enters.
// Swift note: we flatten the open rows into one array so SwiftUI does not
// have to recurse into `some View` (that makes the compiler give up).

internal import AppKit
internal import SwiftUI

/// Finder-style outline of the current folder.
struct StorageListView: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let rows = flattened(parent: state.currentURL, depth: 0)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if rows.isEmpty {
                    Text(emptyCopy)
                        .font(Hearth.ui(12))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .padding(.vertical, 12)
                }
                ForEach(rows, id: \.node.id) { row in
                    ListRow(
                        node: row.node,
                        depth: row.depth,
                        selected: state.selectedURLs.contains(row.node.url)
                            || (!state.isSelecting && state.selectedURL == row.node.url),
                        expanded: state.listOpen.contains(row.node.url),
                        dark: dark,
                        onSingle: {
                            if NSEvent.modifierFlags.contains(.command) || state.isSelecting {
                                state.toggleSelection(of: row.node)
                            } else {
                                state.selectedURL = row.node.url
                                state.toggleListExpansion(of: row.node.url)
                            }
                        },
                        onDouble: { if row.node.isDirectory { state.enter(row.node) } }
                    )
                }
            }
        }
    }

    private struct OutlineRow {
        var node: FileNode
        var depth: Int
    }

    private func flattened(parent: URL, depth: Int) -> [OutlineRow] {
        var out: [OutlineRow] = []
        let kids: [FileNode]
        if let rollup = state.node(at: parent), rollup.isRollup {
            kids = rollup.children.sorted { $0.size > $1.size }
        } else {
            kids = state.displayChildren(of: parent)
        }
        for node in kids {
            out.append(OutlineRow(node: node, depth: depth))
            if state.listOpen.contains(node.url), node.isDirectory {
                out.append(contentsOf: flattened(parent: node.url, depth: depth + 1))
            }
        }
        return out
    }

    private var emptyCopy: String {
        if state.isListingCurrent {
            return "Reading folder…"
        }
        if state.scanPhase == .scanning {
            return "Scanning…"
        }
        return "This folder has no children we can list."
    }
}

private struct ListRow: View {
    var node: FileNode
    var depth: Int
    var selected: Bool
    var expanded: Bool
    var dark: Bool
    var onSingle: () -> Void
    var onDouble: () -> Void

    @State private var clickWork: DispatchWorkItem?

    var body: some View {
        Button(action: handleClick) {
            HStack(spacing: 8) {
                Text(node.isDirectory ? (expanded ? "−" : "+") : " ")
                    .font(Hearth.ui(12, weight: .semibold))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .frame(width: 14)
                KindGlyph(
                    isFile: NodeKindStyle.isFile(node),
                    size: 14,
                    color: Hearth.text(dark: dark)
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text(node.name)
                        .font(Hearth.ui(13))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .lineLimit(1)
                    if node.kind == .volume {
                        Text(node.isInternal ? "Internal · APFS" : "External · APFS")
                            .font(Hearth.ui(11))
                            .foregroundStyle(Hearth.muted(dark: dark))
                    }
                }
                Spacer(minLength: 8)
                Text(sizeText)
                    .font(Hearth.ui(12))
                    .monospacedDigit()
                    .foregroundStyle(Hearth.text(dark: dark))
            }
            .padding(.vertical, 7)
            .padding(.trailing, 8)
            .padding(.leading, 8 + CGFloat(depth) * 16)
            .background(selected ? Hearth.ember(dark: dark).opacity(0.16) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(height: 1)
        }
    }

    private var sizeText: String {
        if let cap = node.capacity {
            return ByteSize.formatUsed(node.size, of: cap)
        }
        return ByteSize.format(node.size)
    }

    private func handleClick() {
        // Two quick clicks are a double-click. Wait the system interval
        // before expanding so the second click can enter instead.
        let count = NSApp.currentEvent?.clickCount ?? 1
        if count >= 2 || clickWork != nil {
            clickWork?.cancel()
            clickWork = nil
            onDouble()
            return
        }
        let work = DispatchWorkItem {
            self.clickWork = nil
            onSingle()
        }
        clickWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + FolderClickTiming.singleClickDelay, execute: work)
    }
}
