// Checklist of folders the disk walk could not read.
// Swift note: this is a plain view so tests can host it without the whole map.

internal import SwiftUI

/// Named skipped folders plus a one-line reason for each.
struct SkippedFolderListView: View {
    /// Unique folders to list. Parents already collapsed.
    var items: [SkippedPath]
    /// Light or dark hearth colors.
    var dark: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Skipped folders")
                .font(Hearth.ui(11, weight: .medium))
                .foregroundStyle(Hearth.muted(dark: dark))
            if items.count > 8 {
                ScrollView {
                    rowStack
                }
                .frame(maxHeight: 160)
            } else {
                rowStack
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Skipped folders")
        .accessibilityIdentifier("skipped-folder-list")
    }

    private var rowStack: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(items) { item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.title)
                        .font(Hearth.ui(12, weight: .medium))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(item.displayReason)
                        .font(Hearth.mono(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .lineLimit(1)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(item.title), \(item.displayReason)")
                .accessibilityIdentifier("skipped-folder-\(item.title)")
                .help(item.url.path)
            }
        }
    }
}
