// Storage job: Map | List, back, crumbs, and the incomplete-scan banner.
// Swift note: `@Environment(AppState.self)` is the shared window state.

internal import AppKit
internal import SwiftUI

/// Storage job: Map | List, crumbs, inspect bar, and incomplete-scan banner.
struct StorageMapPane: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let node = state.currentNode
        VStack(alignment: .leading, spacing: 0) {
            Text("Storage")
                .font(Hearth.ui(11))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 4)

            crumbRow(dark: dark)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(node?.name ?? "Storage")
                        .font(Hearth.title(28, display: true))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text(totalCopy(node))
                        .font(Hearth.ui(13))
                        .monospacedDigit()
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                Button {
                    state.refreshCurrentFolder()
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
                .padding(.trailing, 10)
                .accessibilityLabel(state.isSelecting ? "Deselect all" : "Select items")
                viewToggle(dark: dark)
            }
            .padding(.bottom, 10)

            if state.isSelecting {
                Text("Click a selected tile or row again to drop just that one.")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
                    .accessibilityLabel("Click a selected tile or row again to deselect that item")
            }

            if state.isScanPartial || !state.skippedChecklist.isEmpty {
                partialBanner(dark: dark)
            }

            if state.isListingCurrent, state.children(of: state.currentURL).isEmpty {
                Text("Reading folder…")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            } else if state.scanPhase == .scanning {
                Text("Scanning…")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            }

            Group {
                if state.viewMode == .map {
                    GeometryReader { geo in
                        TreemapView(
                            nodes: state.displayChildren(of: state.currentURL),
                            nested: state.nested,
                            selected: state.selectedURL,
                            selectedURLs: state.selectedURLs,
                            isSelecting: state.isSelecting,
                            parentURL: state.currentURL,
                            childrenOf: { state.displayChildren(of: $0) },
                            onSelect: { state.selectedURL = $0.url },
                            onToggleSelect: { state.toggleSelection(of: $0) },
                            onNest: { state.nest($0) },
                            onEnter: { state.enter($0) },
                            onCollapse: { state.collapse($0) },
                            ownerOf: { state.owner(of: $0) }
                        )
                        .frame(width: geo.size.width, height: geo.size.height)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    InspectBar(dark: dark)
                    MapLegendView(dark: dark, owners: visibleOwners)
                } else {
                    StorageListView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    InspectBar(dark: dark)
                }
            }
        }
        .padding(28)
        .background(Hearth.windowBackground(dark: dark))
        .task {
            state.prepareApplicationsJob()
        }
    }

    private func crumbRow(dark: Bool) -> some View {
        let crumbs = state.breadcrumbs()
        let canGoBack = state.parent(of: state.currentURL) != nil
        return HStack(spacing: 10) {
            if canGoBack {
                Button("Back") { state.goBack() }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.ember(dark: dark))
            }
            HStack(spacing: 6) {
                ForEach(Array(crumbs.enumerated()), id: \.offset) { i, crumb in
                    if i > 0 {
                        Text("›")
                            .foregroundStyle(Hearth.muted(dark: dark))
                    }
                    let last = i == crumbs.count - 1
                    if last {
                        Button(crumb.name) { state.copyFinderPath(crumb.url) }
                            .buttonStyle(.plain)
                            .foregroundStyle(
                                state.copiedPathNotice == nil
                                    ? Hearth.text(dark: dark)
                                    : Hearth.ember(dark: dark)
                            )
                            .contentShape(Rectangle())
                            .help("Copy path")
                            .accessibilityLabel("Copy path")
                    } else {
                        Button(crumb.name) {
                            state.copyFinderPath(crumb.url)
                            state.enter(crumb.url)
                        }
                            .buttonStyle(.plain)
                            .foregroundStyle(Hearth.ember(dark: dark))
                            .contentShape(Rectangle())
                    }
                }
            }
            .font(Hearth.ui(12))
            .contentShape(Rectangle())
            .onTapGesture { state.copyFinderPath(state.currentURL) }
            Spacer(minLength: 8)
            if let notice = state.copiedPathNotice {
                Text(notice)
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.ember(dark: dark))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(
                        Hearth.ashFill(dark: dark),
                        in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Hearth.hair(dark: dark), lineWidth: 1)
                    )
                    .accessibilityLabel(notice)
                    .accessibilityIdentifier("copied-path-notice")
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: state.copiedPathNotice)
        .padding(.bottom, 8)
    }

    private func viewToggle(dark: Bool) -> some View {
        HStack(spacing: 0) {
            toggleButton("Map", mode: .map, dark: dark)
            toggleButton("List", mode: .list, dark: dark)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Hearth.hair(dark: dark), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .padding(.trailing, 10)
    }

    private func toggleButton(_ title: String, mode: StorageViewMode, dark: Bool) -> some View {
        Button(title) { state.setView(mode) }
            .buttonStyle(.plain)
            .font(Hearth.ui(11))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(state.viewMode == mode ? Hearth.text(dark: dark) : Hearth.muted(dark: dark))
            .background(state.viewMode == mode ? Hearth.sidebarBackground(dark: dark) : Color.clear)
    }

    private func totalCopy(_ node: FileNode?) -> String {
        guard let node else { return "" }
        if let cap = node.capacity {
            var line = ByteSize.formatUsed(node.size, of: cap)
            if node.kind == .volume { line += " used" }
            if node.kind == .volume, state.scanPhase == .complete {
                line += " · scan complete"
            }
            return line
        }
        return ByteSize.format(node.size) + " on disk"
    }

    private func partialBanner(dark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    if state.isScanPartial {
                        Text(partialBannerCopy)
                            .font(Hearth.ui(12))
                            .foregroundStyle(Hearth.text(dark: dark))
                    }
                    if let summary = SkippedPath.summaryLine(state.skipped, under: state.currentURL) {
                        Text(summary)
                            .font(Hearth.ui(12))
                            .foregroundStyle(
                                state.isScanPartial
                                    ? Hearth.muted(dark: dark)
                                    : Hearth.text(dark: dark)
                            )
                            .accessibilityIdentifier("skipped-folder-summary")
                    }
                }
                Spacer(minLength: 8)
                if state.isScanPartial {
                    Button("Relaunch") {
                        FullDiskAccess.relaunchApp()
                    }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.permanent(dark: dark))
                    .underline()
                }
                if !state.skippedChecklist.isEmpty {
                    Button {
                        state.skippedListExpanded.toggle()
                    } label: {
                        Image(systemName: state.skippedListExpanded ? "minus" : "plus")
                            .font(Hearth.ui(11, weight: .medium))
                            .foregroundStyle(Hearth.ember(dark: dark))
                            .frame(width: 18, height: 18)
                    }
                    .buttonStyle(.plain)
                    .help(state.skippedListExpanded ? "Hide unread folders" : "Show unread folders")
                    .accessibilityLabel(
                        state.skippedListExpanded ? "Collapse skipped folders" : "Expand skipped folders"
                    )
                    .accessibilityIdentifier("skipped-folder-toggle")
                }
            }
            if state.skippedListExpanded, !state.skippedChecklist.isEmpty {
                SkippedFolderListView(
                    items: state.skippedChecklist,
                    dark: dark,
                    hasFullDiskAccess: state.hasFullDiskAccess
                )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            (state.isScanPartial
                ? Hearth.permanent(dark: dark).opacity(0.12)
                : Hearth.ashFill(dark: dark)),
            in: RoundedRectangle(cornerRadius: 4, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(
                    state.isScanPartial
                        ? Hearth.permanent(dark: dark).opacity(0.45)
                        : Hearth.hair(dark: dark),
                    lineWidth: 1
                )
        )
        .padding(.bottom, 8)
        .accessibilityIdentifier("skipped-folder-banner")
    }

    private var partialBannerCopy: String {
        if state.hasFullDiskAccess {
            return "This scan started before Full Disk Access was on. Relaunch once to include Mail and other protected folders."
        }
        return "Protected folders are omitted until Full Disk Access is on. Grant it, then relaunch once."
    }

    /// Owners of the tiles on screen, largest first, capped at six chips.
    private var visibleOwners: [FolderOwner] {
        var seen: Set<String> = []
        var owners: [FolderOwner] = []
        for node in state.displayChildren(of: state.currentURL) {
            guard let owner = state.owner(of: node.url) else { continue }
            if seen.insert(owner.bundleID).inserted {
                owners.append(owner)
            }
            if owners.count == 6 { break }
        }
        return owners
    }
}
