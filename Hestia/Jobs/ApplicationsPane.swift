// Applications job: installed apps from the scan tree, Trash through the
// same preview sheet as the map.
// Swift note: this view only lists and asks. It never calls FileManager.

internal import AppKit
internal import SwiftUI

/// Filter chips for the Applications list.
private enum AppListScope: String, CaseIterable, Identifiable {
    case all
    case computer
    case home
    case system

    var id: String { rawValue }

    /// Chip label.
    var title: String {
        switch self {
        case .all: return "All"
        case .computer: return "This Mac"
        case .home: return "Home"
        case .system: return "System"
        }
    }

    /// Whether `app` belongs in this chip.
    func contains(_ app: InstalledApp) -> Bool {
        switch self {
        case .all: return true
        case .computer: return app.location == .computer
        case .home: return app.location == .home
        case .system: return app.location == .system
        }
    }
}

/// Applications job: search, select, and Move to Trash.
struct ApplicationsPane: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme
    @State private var query = ""
    @State private var scope: AppListScope = .all

    var body: some View {
        let dark = scheme == .dark
        let apps = visibleApps
        let home = FileManager.default.homeDirectoryForCurrentUser
        VStack(alignment: .leading, spacing: 0) {
            Text("Applications")
                .font(Hearth.ui(11))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 4)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Applications")
                        .font(Hearth.title(28, display: true))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text(summaryLine(apps))
                        .font(Hearth.ui(13))
                        .monospacedDigit()
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                Button {
                    state.refreshApplications()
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
                .accessibilityLabel(state.isSelecting ? "Deselect all" : "Select apps")
            }
            .padding(.bottom, 10)

            filterRow(dark: dark)
                .padding(.bottom, 10)

            if state.isSelecting {
                Text("Click a selected app again to drop just that one.")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            }

            if JobListStatus.showsLoadingBanner(
                isListing: state.isListingApplications,
                isEmpty: apps.isEmpty
            ) {
                Text("Reading Applications…")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            } else if !state.measuringAppURLs.isEmpty {
                Text("Measuring bundle sizes…")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            }

            Group {
                if apps.isEmpty {
                    emptyCopy(dark: dark)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(apps) { app in
                                AppRow(
                                    app: app,
                                    home: home,
                                    dark: dark,
                                    selected: isHighlighted(app),
                                    sizeText: sizeText(for: app),
                                    onSingle: { handleClick(app) },
                                    onDouble: { revealInFinder(app.url) }
                                )
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            InspectBar(dark: dark, showsReveal: true)
        }
        .padding(28)
        .background(Hearth.windowBackground(dark: dark))
        .task {
            state.prepareApplicationsJob()
        }
        .onChange(of: state.treeRevision) {
            state.ensureAppBundleSizes()
        }
        .onChange(of: query) {
            dropHiddenSelection()
        }
        .onChange(of: scope) {
            dropHiddenSelection()
        }
    }

    /// Clears inspect when the highlighted app is no longer in the list.
    private func dropHiddenSelection() {
        let visible = Set(visibleApps.map(\.url))
        if let url = state.selectedURL, !visible.contains(url) {
            state.selectedURL = nil
        }
        state.selectedURLs = state.selectedURLs.filter { visible.contains($0) }
        if state.isSelecting, state.selectedURLs.isEmpty {
            state.leaveSelecting()
        }
    }

    /// Apps after chip + search filter, still size descending.
    private var visibleApps: [InstalledApp] {
        let scoped = state.installedApps.filter { scope.contains($0) }
        return ApplicationCatalog.matching(scoped, query: query)
    }

    private func filterRow(dark: Bool) -> some View {
        HStack(spacing: 10) {
            TextField("Filter apps", text: $query)
                .textFieldStyle(.plain)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.text(dark: dark))
                .accessibilityLabel("Filter apps")
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .background(Hearth.sidebarBackground(dark: dark))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Hearth.hair(dark: dark), lineWidth: 1)
                )
            HStack(spacing: 0) {
                ForEach(AppListScope.allCases) { item in
                    Button(item.title) { scope = item }
                        .buttonStyle(.plain)
                        .font(Hearth.ui(11))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .foregroundStyle(scope == item ? Hearth.text(dark: dark) : Hearth.muted(dark: dark))
                        .background(scope == item ? Hearth.sidebarBackground(dark: dark) : Color.clear)
                        .accessibilityLabel(item.title)
                        .accessibilityAddTraits(scope == item ? .isSelected : [])
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Hearth.hair(dark: dark), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }

    private func emptyCopy(dark: Bool) -> some View {
        let text: String
        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            text = "No apps match."
        } else if state.isListingApplications {
            text = "Reading Applications…"
        } else {
            switch scope {
            case .all:
                text = "No applications found in /Applications, ~/Applications, or /System/Applications."
            case .computer:
                text = "No applications in /Applications."
            case .home:
                text = "No applications in ~/Applications."
            case .system:
                text = "No applications in /System/Applications."
            }
        }
        return Text(text)
            .font(Hearth.ui(13))
            .foregroundStyle(Hearth.muted(dark: dark))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 8)
    }

    private func summaryLine(_ apps: [InstalledApp]) -> String {
        let total = apps.reduce(Int64(0)) { $0 + $1.size }
        let n = apps.count
        let noun = n == 1 ? "app" : "apps"
        if total > 0 {
            return "\(n) \(noun) · \(ByteSize.format(total)) on disk"
        }
        return "\(n) \(noun)"
    }

    private func isHighlighted(_ app: InstalledApp) -> Bool {
        if state.selectedURLs.contains(app.url) { return true }
        if state.isSelecting { return false }
        return state.selectedURL == app.url
    }

    private func sizeText(for app: InstalledApp) -> String {
        if state.measuringAppURLs.contains(app.url), app.size < 8_000 {
            return "Measuring"
        }
        if app.size <= 0 {
            return "—"
        }
        return ByteSize.format(app.size)
    }

    private func handleClick(_ app: InstalledApp) {
        guard let node = state.node(at: app.url) else {
            state.selectedURL = app.url
            return
        }
        if NSEvent.modifierFlags.contains(.command) {
            state.toggleSelection(of: node)
            return
        }
        if state.isSelecting {
            state.toggleSelection(of: node)
        } else {
            state.selectedURL = app.url
            if !state.selectedURLs.isEmpty {
                state.selectedURLs = []
            }
        }
    }

    private func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

/// One installed app: icon, name, bundle ID, size.
private struct AppRow: View {
    var app: InstalledApp
    var home: URL
    var dark: Bool
    var selected: Bool
    var sizeText: String
    var onSingle: () -> Void
    var onDouble: () -> Void

    @State private var clickWork: DispatchWorkItem?

    var body: some View {
        Button(action: handleClick) {
            HStack(alignment: .center, spacing: 12) {
                AppIconView(url: app.url)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .font(Hearth.ui(13.5))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .lineLimit(1)
                    Text(app.metaLine(home: home))
                        .font(Hearth.ui(12))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .lineLimit(1)
                }
                Spacer(minLength: 12)
                Text(sizeText)
                    .font(Hearth.ui(13))
                    .monospacedDigit()
                    .foregroundStyle(Hearth.text(dark: dark))
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .background(selected ? Hearth.ember(dark: dark).opacity(0.16) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(app.name), \(sizeText)")
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(height: 1)
        }
    }

    private func handleClick() {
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

/// Finder icon for one `.app`, copied so we never resize the workspace cache.
private struct AppIconView: View {
    var url: URL

    var body: some View {
        Image(nsImage: icon)
            .resizable()
            .interpolation(.high)
            .frame(width: 36, height: 36)
    }

    private var icon: NSImage {
        let source = NSWorkspace.shared.icon(forFile: url.path)
        let image = (source.copy() as? NSImage) ?? NSImage(size: NSSize(width: 36, height: 36))
        image.size = NSSize(width: 36, height: 36)
        return image
    }
}
