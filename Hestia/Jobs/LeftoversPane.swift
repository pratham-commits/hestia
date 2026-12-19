// Leftovers of apps that are gone. Trash through the same preview sheet.
// Swift note: this view only lists and asks. It never calls FileManager.

internal import AppKit
internal import SwiftUI

/// Leftovers job: groups of unused bundle IDs, each hit with a why-line.
struct LeftoversPane: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme
    @State private var query = ""
    @State private var expanded: Set<String> = []

    var body: some View {
        let dark = scheme == .dark
        let groups = visibleGroups
        VStack(alignment: .leading, spacing: 0) {
            Text("Leftovers")
                .font(Hearth.ui(11))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 4)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Leftovers")
                        .font(Hearth.title(28, display: true))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text(summaryLine(groups))
                        .font(Hearth.ui(13))
                        .monospacedDigit()
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                Button {
                    state.refreshLeftovers()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .labelStyle(.iconOnly)
                        .font(Hearth.ui(13, weight: .medium))
                        .foregroundStyle(Hearth.ember(dark: dark))
                }
                .buttonStyle(.plain)
                .help("Refresh")
                .accessibilityLabel("Refresh")
                .padding(.trailing, 10)
                Button(state.isSelecting ? "Deselect all" : "Select") {
                    if state.isSelecting {
                        state.deselectAll()
                    } else {
                        state.beginSelecting()
                    }
                }
                .buttonStyle(.plain)
                .font(Hearth.ui(12))
                .foregroundStyle(Hearth.ember(dark: dark))
                .accessibilityLabel(state.isSelecting ? "Deselect all" : "Select leftovers")
            }
            .padding(.bottom, 8)

            Text("These paths matched an exact reverse-DNS bundle ID or a known path (ByHost, team prefix, LaunchAgent Label, Cookies, Internet Plug-Ins, PreferencePanes, Services, installer packages, receipts), and that ID is not in the current installed-app list. Nothing here is a substring or display-name guess.")
                .font(Hearth.ui(12))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 10)

            filterField("Filter leftovers", text: $query, dark: dark)
                .padding(.bottom, 10)

            if state.isSelecting {
                Text("Click a selected leftover again to drop just that one.")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            }

            if JobListStatus.showsLoadingBanner(
                isListing: state.isListingLeftovers,
                isEmpty: groups.isEmpty
            ) {
                Text("Reading leftovers…")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            }

            Group {
                if groups.isEmpty {
                    emptyCopy(dark: dark)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(groups) { group in
                                groupBlock(group, dark: dark)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            InspectBar(dark: dark, showsReveal: true, extraWhy: selectedWhy)
        }
        .padding(28)
        .background(Hearth.windowBackground(dark: dark))
        .task {
            state.prepareLeftoversJob()
        }
        .onChange(of: query) {
            dropHiddenSelection()
        }
    }

    private var visibleGroups: [LeftoverGroup] {
        LeftoverCatalog.matching(state.leftoverGroups, query: query)
    }

    private var selectedWhy: String? {
        let hits = visibleGroups.flatMap(\.hits)
        let selected = hits.filter { state.selectedURLs.contains($0.url) }
        if selected.count == 1 { return selected[0].whyLine }
        if let url = state.selectedURL, let hit = hits.first(where: { $0.url == url }) {
            return hit.whyLine
        }
        return nil
    }

    private func groupBlock(_ group: LeftoverGroup, dark: Bool) -> some View {
        let open = expanded.contains(group.bundleID)
        return VStack(alignment: .leading, spacing: 0) {
            JobRowButton(
                onSingle: { toggleGroup(group) },
                onDouble: { NSWorkspace.shared.activateFileViewerSelecting(group.hits.map(\.url)) }
            ) {
                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: open ? "chevron.down" : "chevron.right")
                        .font(Hearth.ui(11, weight: .semibold))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .frame(width: 12)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.title)
                            .font(Hearth.ui(13.5))
                            .foregroundStyle(Hearth.text(dark: dark))
                        Text("\(group.bundleID) · \(group.hits.count) \(group.hits.count == 1 ? "path" : "paths")")
                            .font(Hearth.ui(12))
                            .foregroundStyle(Hearth.muted(dark: dark))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 12)
                    Text(group.size > 0 ? ByteSize.format(group.size) : "—")
                        .font(Hearth.ui(13))
                        .monospacedDigit()
                        .foregroundStyle(Hearth.text(dark: dark))
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 4)
                .background(groupIsHighlighted(group) ? Hearth.sage(dark: dark).opacity(0.16) : Color.clear)
            }
            .accessibilityLabel("\(group.title), \(group.hits.count) leftovers")
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Hearth.hair(dark: dark))
                    .frame(height: 1)
            }

            if open {
                ForEach(group.hits) { hit in
                    hitRow(hit, dark: dark)
                }
            }
        }
    }

    private func hitRow(_ hit: LeftoverHit, dark: Bool) -> some View {
        JobRowButton(
            onSingle: { handleHit(hit) },
            onDouble: { NSWorkspace.shared.activateFileViewerSelecting([hit.url]) }
        ) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(hit.url.lastPathComponent)
                        .font(Hearth.ui(13))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .lineLimit(1)
                    Text(hit.url.path)
                        .font(Hearth.mono(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .lineLimit(1)
                    Text(hit.whyLine)
                        .font(Hearth.ui(11))
                        .foregroundStyle(Hearth.sage(dark: dark))
                        .lineLimit(2)
                }
                Spacer(minLength: 12)
                Text(hit.size > 0 ? ByteSize.format(hit.size) : "—")
                    .font(Hearth.ui(12))
                    .monospacedDigit()
                    .foregroundStyle(Hearth.text(dark: dark))
            }
            .padding(.vertical, 8)
            .padding(.leading, 26)
            .padding(.trailing, 4)
            .background(isHighlighted(hit.url) ? Hearth.ember(dark: dark).opacity(0.16) : Color.clear)
        }
        .accessibilityLabel("\(hit.url.lastPathComponent), \(hit.whyLine)")
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(height: 1)
        }
    }

    private func filterField(_ label: String, text: Binding<String>, dark: Bool) -> some View {
        TextField(label, text: text)
            .textFieldStyle(.plain)
            .font(Hearth.ui(13))
            .foregroundStyle(Hearth.text(dark: dark))
            .accessibilityLabel(label)
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(Hearth.sidebarBackground(dark: dark))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Hearth.hair(dark: dark), lineWidth: 1)
            )
    }

    private func emptyCopy(dark: Bool) -> some View {
        let text = JobListStatus.emptyText(
            query: query,
            isListing: state.isListingLeftovers,
            loading: "Reading leftovers…",
            noMatch: "No leftovers match.",
            idle: "No leftovers of gone apps. Matching is exact bundle ID or a known path only."
        )
        return Text(text)
            .font(Hearth.ui(13))
            .foregroundStyle(Hearth.muted(dark: dark))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 8)
    }

    private func summaryLine(_ groups: [LeftoverGroup]) -> String {
        let n = groups.count
        let total = groups.reduce(Int64(0)) { $0 + $1.size }
        let noun = n == 1 ? "bundle ID" : "bundle IDs"
        if total > 0 {
            return "\(n) \(noun) with no matching .app · \(ByteSize.format(total))"
        }
        return "\(n) \(noun) with no matching .app on this Mac"
    }

    private func toggleGroup(_ group: LeftoverGroup) {
        if expanded.contains(group.bundleID) {
            expanded.remove(group.bundleID)
        } else {
            expanded.insert(group.bundleID)
        }
        if state.isSelecting {
            for hit in group.hits {
                handleHit(hit)
            }
        }
    }

    private func handleHit(_ hit: LeftoverHit) {
        let node = state.jobNode(url: hit.url, size: hit.size, kind: .folder)
        if NSEvent.modifierFlags.contains(.command) {
            state.toggleSelection(of: node)
            return
        }
        if state.isSelecting {
            state.toggleSelection(of: node)
        } else {
            state.selectedURL = hit.url
            if !state.selectedURLs.isEmpty {
                state.selectedURLs = []
            }
        }
    }

    private func isHighlighted(_ url: URL) -> Bool {
        if state.selectedURLs.contains(url) { return true }
        if state.isSelecting { return false }
        return state.selectedURL == url
    }

    private func groupIsHighlighted(_ group: LeftoverGroup) -> Bool {
        group.hits.contains { isHighlighted($0.url) }
    }

    private func dropHiddenSelection() {
        let visible = Set(visibleGroups.flatMap(\.hits).map(\.url))
        if let url = state.selectedURL, !visible.contains(url) {
            state.selectedURL = nil
        }
        state.selectedURLs = state.selectedURLs.filter { visible.contains($0) }
        if state.isSelecting, state.selectedURLs.isEmpty {
            state.leaveSelecting()
        }
    }
}
