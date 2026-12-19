// Developer junk: named caches and project folders. Docker prune is a command.
// Swift note: this view only lists and asks. It never calls FileManager.

internal import AppKit
internal import SwiftUI

/// Developer junk job: curated folders to Trash, Docker prune as a command.
struct DeveloperJunkPane: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme
    @State private var query = ""

    var body: some View {
        let dark = scheme == .dark
        let hits = visibleHits
        let groups = DeveloperJunkCatalog.grouped(hits)
        VStack(alignment: .leading, spacing: 0) {
            Text("Developer junk")
                .font(Hearth.ui(11))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 4)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Developer junk")
                        .font(Hearth.title(28, display: true))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text(summaryLine(hits))
                        .font(Hearth.ui(13))
                        .monospacedDigit()
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                Button {
                    state.refreshDeveloperJunk()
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
            }
            .padding(.bottom, 8)

            Text("Each row is a known path. Cache folders that can move go to Trash. Docker images and volumes use the command path below, not this list.")
                .font(Hearth.ui(12))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 10)

            TextField("Filter developer junk", text: $query)
                .textFieldStyle(.plain)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.text(dark: dark))
                .accessibilityLabel("Filter developer junk")
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .background(Hearth.sidebarBackground(dark: dark))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Hearth.hair(dark: dark), lineWidth: 1)
                )
                .padding(.bottom, 10)

            if JobListStatus.showsLoadingBanner(
                isListing: state.isListingDeveloperJunk,
                isEmpty: hits.isEmpty
            ) {
                Text("Reading developer folders…")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            }

            Group {
                if hits.isEmpty {
                    emptyCopy(dark: dark)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            ForEach(groups, id: \.group) { pair in
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(pair.group.title)
                                        .font(Hearth.ui(12, weight: .medium))
                                        .foregroundStyle(Hearth.muted(dark: dark))
                                        .padding(.bottom, 4)
                                    ForEach(pair.hits) { hit in
                                        row(hit, dark: dark)
                                    }
                                }
                            }
                            dockerBlock(dark: dark)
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
            state.prepareDeveloperJob()
        }
        .onChange(of: query) {
            dropHiddenSelection()
        }
    }

    private var visibleHits: [DeveloperJunkHit] {
        DeveloperJunkCatalog.matching(state.developerJunk, query: query)
    }

    private var selectedWhy: String? {
        let hits = visibleHits
        if let url = state.selectedURLs.first ?? state.selectedURL,
           let hit = hits.first(where: { $0.url == url }) {
            return hit.whyLine
        }
        return nil
    }

    private func row(_ hit: DeveloperJunkHit, dark: Bool) -> some View {
        JobRowButton(
            onSingle: { handleClick(hit) },
            onDouble: { NSWorkspace.shared.activateFileViewerSelecting([hit.url]) }
        ) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(hit.title)
                        .font(Hearth.ui(13.5))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .lineLimit(1)
                    Text(hit.url.path)
                        .font(Hearth.mono(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .lineLimit(1)
                    Text(hit.whyLine)
                        .font(Hearth.ui(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer(minLength: 12)
                Text(ByteSize.format(hit.size))
                    .font(Hearth.ui(13))
                    .monospacedDigit()
                    .foregroundStyle(Hearth.text(dark: dark))
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .background(isHighlighted(hit.url) ? Hearth.ember(dark: dark).opacity(0.16) : Color.clear)
        }
        .accessibilityLabel("\(hit.title), \(hit.whyLine)")
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(height: 1)
        }
    }

    private func dockerBlock(dark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Docker command")
                .font(Hearth.ui(12, weight: .medium))
                .foregroundStyle(Hearth.muted(dark: dark))
            Text("Docker images, containers, and volumes are not moved to Trash. Hestia lists what a prune would remove so you can uncheck items. Prune with volumes needs an extra checkbox, then a second confirm.")
                .font(Hearth.ui(12))
                .foregroundStyle(Hearth.muted(dark: dark))
            HStack(spacing: 12) {
                Button("Show docker system prune") {
                    state.beginCommand(.dockerPrune(volumes: false))
                }
                .buttonStyle(.plain)
                .font(Hearth.ui(12, weight: .medium))
                .foregroundStyle(Hearth.ember(dark: dark))
                .accessibilityLabel("Show docker system prune")
                Button("Show prune --volumes") {
                    state.beginCommand(.dockerPrune(volumes: true))
                }
                .buttonStyle(.plain)
                .font(Hearth.ui(12, weight: .medium))
                .foregroundStyle(Hearth.ember(dark: dark))
                .accessibilityLabel("Show docker prune with volumes")
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    private func emptyCopy(dark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(emptyText)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.muted(dark: dark))
            dockerBlock(dark: dark)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 8)
    }

    private var emptyText: String {
        JobListStatus.emptyText(
            query: query,
            isListing: state.isListingDeveloperJunk,
            loading: "Reading developer folders…",
            noMatch: "No developer folders match.",
            idle: "No named developer folders found."
        )
    }

    private func summaryLine(_ hits: [DeveloperJunkHit]) -> String {
        let total = hits.reduce(Int64(0)) { $0 + $1.size }
        if total > 0 {
            return "\(hits.count) named folders · \(ByteSize.format(total)) · not a System Data blob"
        }
        return "\(hits.count) named folders · not a System Data blob"
    }

    private func handleClick(_ hit: DeveloperJunkHit) {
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

    private func dropHiddenSelection() {
        let visible = Set(visibleHits.map(\.url))
        if let url = state.selectedURL, !visible.contains(url) {
            state.selectedURL = nil
        }
        state.selectedURLs = state.selectedURLs.filter { visible.contains($0) }
        if state.isSelecting, state.selectedURLs.isEmpty {
            state.leaveSelecting()
        }
    }
}
