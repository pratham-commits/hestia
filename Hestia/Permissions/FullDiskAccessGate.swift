// First-run Full Disk Access screen. We do not start a "complete" scan
// behind a denial. The user may continue with a partial scan; the banner stays.
// Swift note: a SwiftUI `View` is a description of UI, not a live window object.

internal import SwiftUI

/// First-run Full Disk Access explanation. Never pretends a partial walk is complete.
struct FullDiskAccessGate: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        VStack(alignment: .leading, spacing: 16) {
            ShrineImage(icon: .mark, size: 48, color: Hearth.ember(dark: dark))
            Text("Full Disk Access")
                .font(Hearth.title(28, display: true))
                .foregroundStyle(Hearth.text(dark: dark))
            Text("Hestia needs Full Disk Access to measure the disk and find leftovers.")
                .font(Hearth.ui(14))
                .foregroundStyle(Hearth.text(dark: dark))
            Text("Without it we cannot see Mail, Messages, other apps’ containers, or much of Library. We will not show a map that looks complete.")
                .font(Hearth.ui(14))
                .foregroundStyle(Hearth.text(dark: dark))
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 6) {
                step(1, "Click Open System Settings", dark: dark)
                step(2, "Privacy & Security → Full Disk Access", dark: dark)
                step(3, "Click + and choose the app at the path below, then turn it on", dark: dark)
                step(4, "Come back here. Click Relaunch this app. Do not turn the switch off and on again.", dark: dark)
            }
            Text(Bundle.main.bundlePath)
                .font(Hearth.mono(11))
                .foregroundStyle(Hearth.muted(dark: dark))
                .textSelection(.enabled)
            .padding(.vertical, 8)
            if state.openedFDASettings {
                Text("Turn the switch on, then click Relaunch this app. A grant does not apply to this already-running process. Do not toggle the switch twice.")
                    .font(Hearth.ui(13))
                    .foregroundStyle(Hearth.text(dark: dark))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 12) {
                Button("Open System Settings") {
                    state.noteOpenedSystemSettings()
                    FullDiskAccess.openSystemSettings()
                }
                .buttonStyle(EmberButtonStyle())
                .accessibilityLabel("Open System Settings")
                .accessibilityHint("Opens Full Disk Access. This screen stays until access is on or you continue with a partial scan.")
                if state.openedFDASettings {
                    Button("Relaunch this app") {
                        FullDiskAccess.relaunchApp()
                    }
                    .buttonStyle(EmberButtonStyle())
                    .accessibilityLabel("Relaunch this app")
                    .accessibilityHint("Quits and opens this same app so a Full Disk Access grant can apply.")
                }
                Button("Continue with a partial scan") {
                    state.continuePartialScan()
                }
                .buttonStyle(.plain)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.text(dark: dark))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Hearth.hair(dark: dark), lineWidth: 1)
                )
                .accessibilityLabel("Continue with a partial scan")
                .accessibilityHint("Skips Full Disk Access. The map will not look complete.")
            }
            Text("This screen stays until Full Disk Access is on, or you continue with a partial scan. After you turn the switch on, relaunch. Do not turn it off and on again.")
                .font(Hearth.ui(12))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.top, 8)
            Spacer()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Hearth.windowBackground(dark: dark))
    }

    private func step(_ n: Int, _ text: String, dark: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(n).")
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.muted(dark: dark))
            Text(text)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.text(dark: dark))
        }
    }
}

/// Filled ember button used on the Full Disk Access gate.
struct EmberButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let dark = scheme == .dark
        configuration.label
            .font(Hearth.ui(13))
            .foregroundStyle(Hearth.windowBackground(dark: dark))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Hearth.ember(dark: dark).opacity(configuration.isPressed ? 0.85 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
