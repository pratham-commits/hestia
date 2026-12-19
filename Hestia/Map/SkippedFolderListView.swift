// Checklist of folders the disk walk could not read.
// Swift note: this is a plain view so tests can host it without the whole map.

internal import SwiftUI

/// Named skipped folders plus a one-line reason for each.
struct SkippedFolderListView: View {
    /// Unique folders to list. Parents already collapsed.
    var items: [SkippedPath]
    /// Light or dark hearth colors.
    var dark: Bool
    /// When true, a TCC-path skip is shown as permission, not Full Disk Access.
    var hasFullDiskAccess = false
    /// Home folder used to shorten paths to `~`.
    var home: URL = FileManager.default.homeDirectoryForCurrentUser

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if items.count > 6 {
                ScrollView {
                    rowStack
                }
                .frame(maxHeight: 120)
            } else {
                rowStack
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Skipped folders")
        .accessibilityIdentifier("skipped-folder-list")
    }

    private var rowStack: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(items) { item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.title)
                        .font(Hearth.ui(12, weight: .medium))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .lineLimit(1)
                    Text(item.displayLocation(home: home))
                        .font(Hearth.mono(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(item.displayReason(hasFullDiskAccess: hasFullDiskAccess))
                        .font(Hearth.mono(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .lineLimit(1)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(
                    "\(item.title), \(item.displayLocation(home: home)), \(item.displayReason(hasFullDiskAccess: hasFullDiskAccess))"
                )
                .accessibilityIdentifier("skipped-folder-\(item.title)")
                .help(item.url.path)
            }
        }
    }
}
