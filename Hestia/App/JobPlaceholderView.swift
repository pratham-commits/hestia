// Sidebar jobs that are not in milestone 1. Visible, not implemented.
// Swift note: we still draw the section so the shell matches the design.

internal import SwiftUI

/// Placeholder for jobs that are not in this milestone.
struct JobPlaceholderView: View {
    var job: JobSection
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        VStack(alignment: .leading, spacing: 12) {
            ShrineImage(icon: job.icon, size: 28, color: Hearth.ember(dark: dark))
            Text(job.title)
                .font(Hearth.title(28, display: true))
                .foregroundStyle(Hearth.text(dark: dark))
            Text("This job is not in milestone 1. The storage map is read-only: no Trash, no leftover matching, no Homebrew commands.")
                .font(Hearth.ui(14))
                .foregroundStyle(Hearth.muted(dark: dark))
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Hearth.windowBackground(dark: dark))
    }
}
