// Preview for Homebrew and Docker commands. Not Trash.
// Swift note: this sheet only *asks*. The deletion service runs the command.

internal import AppKit
internal import SwiftUI

/// Warning, exact command, copy, cancel, then a second confirm before run.
struct CommandPreviewSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        if let command = state.commandPreview {
            sheet(command, dark: dark)
        }
    }

    private func sheet(_ command: ExternalCommand, dark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(state.commandAwaitingSecondConfirm ? "Run the command?" : command.title)
                .font(Hearth.title(22, display: true))
                .foregroundStyle(Hearth.text(dark: dark))
                .padding(.bottom, 12)

            Text(state.commandAwaitingSecondConfirm ? command.secondWarning : command.warning)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.permanent(dark: dark))
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Hearth.permanent(dark: dark).opacity(0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Hearth.permanent(dark: dark).opacity(0.45), lineWidth: 1)
                )
                .padding(.bottom, 16)

            Text("Command")
                .font(Hearth.ui(11))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 4)
            Text(command.display)
                .font(Hearth.mono(13))
                .foregroundStyle(Hearth.text(dark: dark))
                .textSelection(.enabled)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Hearth.sidebarBackground(dark: dark))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Hearth.hair(dark: dark), lineWidth: 1)
                )
                .accessibilityLabel("Command \(command.display)")
                .padding(.bottom, 8)

            if command.needsExtraAcknowledgement, !state.commandAwaitingSecondConfirm {
                Toggle(isOn: Bindable(state).commandAcknowledgedExtra) {
                    Text(command.extraAcknowledgement)
                        .font(Hearth.ui(12))
                        .foregroundStyle(Hearth.text(dark: dark))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .toggleStyle(.checkbox)
                .accessibilityLabel(command.extraAcknowledgement)
                .padding(.bottom, 8)
            }

            if let message = state.commandError {
                Text(message)
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.permanent(dark: dark))
                    .padding(.top, 8)
            }

            HStack {
                Button("Copy command") {
                    copy(command.display)
                }
                .buttonStyle(.plain)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.ember(dark: dark))
                .accessibilityLabel("Copy command")
                Button("Cancel") { state.cancelCommand() }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(13))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .accessibilityLabel("Cancel command")
                Spacer()
                if state.commandAwaitingSecondConfirm {
                    Button(command.runTitle) {
                        state.confirmCommandRun()
                    }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(13, weight: .semibold))
                    .foregroundStyle(Hearth.plaster)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(
                        state.commandBusy
                            ? Hearth.muted(dark: dark).opacity(0.4)
                            : Hearth.permanent(dark: dark)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .disabled(state.commandBusy)
                    .accessibilityLabel(command.runTitle)
                    .accessibilityHint("Runs the command. This is permanent and is not Trash.")
                } else {
                    let extraBlocked = command.needsExtraAcknowledgement
                        && !state.commandAcknowledgedExtra
                    Button(command.firstConfirmTitle) {
                        state.requestCommandRun()
                    }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(13, weight: .semibold))
                    .foregroundStyle(Hearth.plaster)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(
                        extraBlocked
                            ? Hearth.muted(dark: dark).opacity(0.4)
                            : Hearth.permanent(dark: dark)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .disabled(extraBlocked)
                    .accessibilityLabel(command.firstConfirmTitle)
                    .accessibilityHint(
                        extraBlocked
                            ? "Check the extra confirmation first."
                            : "Shows a second confirm. Does not run the command yet."
                    )
                }
            }
            .padding(.top, 18)
        }
        .padding(24)
        .frame(minWidth: 520, minHeight: 240)
        .background(Hearth.windowBackground(dark: dark))
    }

    private func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
