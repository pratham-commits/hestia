// First-launch wait. The map is hidden until the disk has been measured.
// Swift note: this is the same kind of View as the Full Disk Access screen.

internal import SwiftUI

/// Full-window first scan. The user cannot skip it.
struct ScanWaitView: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        VStack(alignment: .leading, spacing: 16) {
            ShrineImage(icon: .tiles, size: 48, color: Hearth.ember(dark: dark))
            Text("Measuring this Mac")
                .font(Hearth.title(28, display: true))
                .foregroundStyle(Hearth.text(dark: dark))
            Text("The first open walks the disk so later opens can be instant. This window stays here until that walk finishes.")
                .font(Hearth.ui(14))
                .foregroundStyle(Hearth.text(dark: dark))
                .fixedSize(horizontal: false, vertical: true)
            if !state.hasFullDiskAccess {
                Text("Full Disk Access is off, so this will be a partial map. Grant it later and Hestia will wait through one more full walk.")
                    .font(Hearth.ui(14))
                    .foregroundStyle(Hearth.text(dark: dark))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(state.scanProgressPath.isEmpty ? "Starting…" : state.scanProgressPath)
                .font(Hearth.mono(12))
                .foregroundStyle(Hearth.muted(dark: dark))
                .lineLimit(2)
                .textSelection(.enabled)
            Text(folderCopy)
                .font(Hearth.ui(13))
                .monospacedDigit()
                .foregroundStyle(Hearth.muted(dark: dark))
            Spacer()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Hearth.windowBackground(dark: dark))
    }

    private var folderCopy: String {
        let n = state.scanFolderCount
        if n == 0 { return "Waiting on the first folders…" }
        if n == 1 { return "1 folder measured" }
        return "\(n) folders measured"
    }
}
