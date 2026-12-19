// Sidebar jobs that are not built yet. Visible, not implemented.
// Swift note: fill the pane with a `GeometryReader` so this view cannot
// ask the window for more height than it was given.

internal import SwiftUI

/// Placeholder for jobs that are not built yet.
struct JobPlaceholderView: View {
    /// Sidebar job the user selected.
    var job: JobSection
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        GeometryReader { _ in
            VStack(alignment: .leading, spacing: 12) {
                ShrineImage(icon: job.icon, size: 28, color: Hearth.ember(dark: dark))
                Text(job.title)
                    .font(Hearth.title(28, display: true))
                    .foregroundStyle(Hearth.text(dark: dark))
                Text("This job is not built yet. Storage map is the live job, including Trash.")
                    .font(Hearth.ui(14))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .fixedSize(horizontal: false, vertical: true)
                Button("Back to Storage map") {
                    state.job = .storage
                }
                .buttonStyle(.plain)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.ember(dark: dark))
                .padding(.top, 4)
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Hearth.windowBackground(dark: dark))
        }
    }
}
