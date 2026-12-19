// Left job list. Storage map and Applications are live; the rest are placeholders.
// Swift note: pin the footer with `safeAreaInset` instead of `Spacer()`.
// A spacer here plus an unbounded detail column pushes both panes off-screen.

internal import SwiftUI

/// Left job list. Storage map and Applications are live; the rest are placeholders.
struct SidebarView: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                ShrineImage(icon: .mark, size: 32, color: Hearth.ember(dark: dark))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Hestia")
                        .font(Hearth.title(16))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text(state.primaryVolumeURL.flatMap { state.node(at: $0)?.name } ?? "Macintosh HD")
                        .font(Hearth.ui(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 16)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(JobSection.allCases) { job in
                    jobRow(job, dark: dark)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(volumeFoot)
                    .font(Hearth.ui(11))
                    .foregroundStyle(Hearth.muted(dark: dark))
                Text(volumePath)
                    .font(Hearth.mono(11))
                    .foregroundStyle(Hearth.muted(dark: dark))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Hearth.sidebarBackground(dark: dark))
        }
        .background(Hearth.sidebarBackground(dark: dark))
    }

    private func jobRow(_ job: JobSection, dark: Bool) -> some View {
        let on = state.job == job
        return Button {
            state.openJob(job)
        } label: {
            HStack(spacing: 9) {
                ShrineImage(
                    icon: job.icon,
                    size: 22,
                    color: on ? Hearth.ember(dark: dark) : Hearth.muted(dark: dark)
                )
                Text(job.title)
                    .font(Hearth.title(13.5))
                    .foregroundStyle(Hearth.text(dark: dark))
                Spacer()
            }
            .padding(.vertical, 7)
            .padding(.leading, 10)
            .padding(.trailing, 8)
            .background(on ? Hearth.ember(dark: dark).opacity(0.16) : Color.clear)
            .overlay(alignment: .leading) {
                if on {
                    Rectangle()
                        .fill(Hearth.ember(dark: dark))
                        .frame(width: 3)
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: 2, topTrailingRadius: 2))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(job.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var volumeFoot: String {
        guard let url = state.primaryVolumeURL, let vol = state.volumes.first(where: { $0.url == url }) else {
            return "APFS"
        }
        return "\(vol.fileSystem) · \(ByteSize.format(vol.capacity))"
    }

    private var volumePath: String {
        guard let url = state.primaryVolumeURL else { return "/" }
        if url.path == "/" { return "/Volumes/Macintosh HD" }
        return url.path
    }
}
