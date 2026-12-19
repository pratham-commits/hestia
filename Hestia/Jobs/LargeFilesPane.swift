// Large files job: 100 MB floor, Trash through the same preview sheet.
// Swift note: this view only lists and asks. It never calls FileManager.

internal import AppKit
internal import SwiftUI

/// Large files: search, select, and Move to Trash.
struct LargeFilesPane: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme
    @State private var query = ""

    var body: some View {
        let dark = scheme == .dark
        let files = visibleFiles
        VStack(alignment: .leading, spacing: 0) {
            Text("Large files")
                .font(Hearth.ui(11))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 4)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Large files")
                        .font(Hearth.title(28, display: true))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text(summaryLine(files))
                        .font(Hearth.ui(13))
                        .monospacedDigit()
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                Button {
                    state.refreshLargeFiles()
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

            Text("Files 100 MB and up. Documents, Desktop, Pictures, Movies, Music, and Library stay out of this list.")
                .font(Hearth.ui(12))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 10)

            TextField("Filter large files", text: $query)
                .textFieldStyle(.plain)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.text(dark: dark))
                .accessibilityLabel("Filter large files")
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .background(Hearth.sidebarBackground(dark: dark))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Hearth.hair(dark: dark), lineWidth: 1)
                )
                .padding(.bottom, 10)

            if JobListStatus.showsLoadingBanner(
                isListing: state.isListingLargeFiles,
                isEmpty: files.isEmpty
            ) {
                Text("Looking for files 100 MB and up…")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            }

            Group {
                if files.isEmpty {
                    emptyCopy(dark: dark)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(files) { file in
                                row(file, dark: dark)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            InspectBar(dark: dark, showsReveal: true, extraWhy: "100 MB or larger")
        }
        .padding(28)
        .background(Hearth.windowBackground(dark: dark))
        .task {
            state.prepareLargeFilesJob()
        }
        .onChange(of: query) {
            dropHiddenSelection()
        }
    }

    private var visibleFiles: [LargeFile] {
        LargeFileCatalog.matching(state.largeFiles, query: query)
    }

    private func row(_ file: LargeFile, dark: Bool) -> some View {
        JobRowButton(
            onSingle: { handleClick(file) },
            onDouble: { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }
        ) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(file.url.lastPathComponent)
                        .font(Hearth.ui(13.5))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .lineLimit(1)
                    Text(file.url.path)
                        .font(Hearth.mono(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .lineLimit(1)
                }
                Spacer(minLength: 12)
                Text(ByteSize.format(file.size))
                    .font(Hearth.ui(13))
                    .monospacedDigit()
                    .foregroundStyle(Hearth.text(dark: dark))
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .background(isHighlighted(file.url) ? Hearth.ember(dark: dark).opacity(0.16) : Color.clear)
        }
        .accessibilityLabel("\(file.url.lastPathComponent), \(ByteSize.format(file.size))")
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(height: 1)
        }
    }

    private func emptyCopy(dark: Bool) -> some View {
        let text = JobListStatus.emptyText(
            query: query,
            isListing: state.isListingLargeFiles,
            loading: "Looking for files 100 MB and up…",
            noMatch: "No large files match.",
            idle: "No files 100 MB or larger in Downloads, Shared, or the trash lab."
        )
        return Text(text)
            .font(Hearth.ui(13))
            .foregroundStyle(Hearth.muted(dark: dark))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 8)
    }

    private func summaryLine(_ files: [LargeFile]) -> String {
        let total = files.reduce(Int64(0)) { $0 + $1.size }
        let n = files.count
        let noun = n == 1 ? "file" : "files"
        if total > 0 {
            return "\(n) \(noun) · 100 MB floor · \(ByteSize.format(total))"
        }
        return "\(n) \(noun) · 100 MB floor"
    }

    private func handleClick(_ file: LargeFile) {
        let node = state.jobNode(url: file.url, size: file.size, kind: .file)
        if NSEvent.modifierFlags.contains(.command) {
            state.toggleSelection(of: node)
            return
        }
        if state.isSelecting {
            state.toggleSelection(of: node)
        } else {
            state.selectedURL = file.url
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
        let visible = Set(visibleFiles.map(\.url))
        if let url = state.selectedURL, !visible.contains(url) {
            state.selectedURL = nil
        }
        state.selectedURLs = state.selectedURLs.filter { visible.contains($0) }
        if state.isSelecting, state.selectedURLs.isEmpty {
            state.leaveSelecting()
        }
    }
}
