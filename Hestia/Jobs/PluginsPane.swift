// Plugins, login items, and system extensions. Trash the file; do not unload.
// Swift note: this view only lists and asks. It never calls FileManager.

internal import AppKit
internal import SwiftUI

/// Plugins and services job.
struct PluginsPane: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme
    @State private var query = ""

    var body: some View {
        let dark = scheme == .dark
        let items = visibleItems
        let groups = PluginCatalog.grouped(items)
        VStack(alignment: .leading, spacing: 0) {
            Text("Plugins and services")
                .font(Hearth.ui(11))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 4)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Plugins and services")
                        .font(Hearth.title(28, display: true))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text("Plugins, login items, and system extensions we can name by bundle ID · Hestia does not unload or disable them")
                        .font(Hearth.ui(13))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                Button {
                    state.refreshPlugins()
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
            .padding(.bottom, 10)

            TextField("Filter plugins", text: $query)
                .textFieldStyle(.plain)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.text(dark: dark))
                .accessibilityLabel("Filter plugins")
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .background(Hearth.sidebarBackground(dark: dark))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Hearth.hair(dark: dark), lineWidth: 1)
                )
                .padding(.bottom, 10)

            if JobListStatus.showsLoadingBanner(
                isListing: state.isListingPlugins,
                isEmpty: items.isEmpty
            ) {
                Text("Reading plugins…")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            }

            Group {
                if items.isEmpty {
                    emptyCopy(dark: dark)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            ForEach(groups, id: \.kind) { pair in
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(pair.kind.title)
                                        .font(Hearth.ui(12, weight: .medium))
                                        .foregroundStyle(Hearth.muted(dark: dark))
                                        .padding(.bottom, 4)
                                    ForEach(pair.items) { item in
                                        row(item, dark: dark)
                                    }
                                }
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
            state.preparePluginsJob()
        }
        .onChange(of: query) {
            dropHiddenSelection()
        }
    }

    private var visibleItems: [PluginItem] {
        PluginCatalog.matching(state.pluginItems, query: query)
    }

    private var selectedWhy: String? {
        if let url = state.selectedURLs.first ?? state.selectedURL,
           let item = visibleItems.first(where: { $0.url == url }) {
            return item.whyLine
        }
        return nil
    }

    private func row(_ item: PluginItem, dark: Bool) -> some View {
        JobRowButton(
            onSingle: { handleClick(item) },
            onDouble: { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
        ) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(Hearth.ui(13.5))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .lineLimit(1)
                    Text(item.url.path)
                        .font(Hearth.mono(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .lineLimit(1)
                    Text(item.whyLine)
                        .font(Hearth.ui(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer(minLength: 12)
                Text(item.size > 0 ? ByteSize.format(item.size) : "—")
                    .font(Hearth.ui(13))
                    .monospacedDigit()
                    .foregroundStyle(Hearth.text(dark: dark))
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .background(isHighlighted(item.url) ? Hearth.ember(dark: dark).opacity(0.16) : Color.clear)
        }
        .accessibilityLabel("\(item.title), \(item.whyLine)")
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(height: 1)
        }
    }

    private func emptyCopy(dark: Bool) -> some View {
        let text = JobListStatus.emptyText(
            query: query,
            isListing: state.isListingPlugins,
            loading: "Reading plugins…",
            noMatch: "No plugins match.",
            idle: "No plugins, login items, or system extensions we can name by bundle ID."
        )
        return Text(text)
            .font(Hearth.ui(13))
            .foregroundStyle(Hearth.muted(dark: dark))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 8)
    }

    private func handleClick(_ item: PluginItem) {
        let node = state.jobNode(url: item.url, size: item.size, kind: .file)
        if NSEvent.modifierFlags.contains(.command) {
            state.toggleSelection(of: node)
            return
        }
        if state.isSelecting {
            state.toggleSelection(of: node)
        } else {
            state.selectedURL = item.url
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
        let visible = Set(visibleItems.map(\.url))
        if let url = state.selectedURL, !visible.contains(url) {
            state.selectedURL = nil
        }
        state.selectedURLs = state.selectedURLs.filter { visible.contains($0) }
        if state.isSelecting, state.selectedURLs.isEmpty {
            state.leaveSelecting()
        }
    }
}
