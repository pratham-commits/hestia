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
        let dockerPrune = isDockerPrune(command)
        let listing = dockerPrune && state.isListingCommandReclaim
        let extraBlocked = command.needsExtraAcknowledgement && !state.commandAcknowledgedExtra
        let emptySelection = dockerPrune && state.includedReclaimItems.isEmpty
        let firstBlocked = extraBlocked || listing || emptySelection
        let commandText = displayedCommand(command)
        return VStack(alignment: .leading, spacing: 0) {
            Text(state.commandAwaitingSecondConfirm ? "Run the command?" : command.title)
                .font(Hearth.title(22, display: true))
                .foregroundStyle(Hearth.text(dark: dark))
                .padding(.bottom, 12)

            Text(state.commandAwaitingSecondConfirm ? command.secondWarning : command.warning)
                .font(Hearth.ui(13))
                .foregroundStyle(warningColor(command, dark: dark))
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(warningColor(command, dark: dark).opacity(0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(warningColor(command, dark: dark).opacity(0.45), lineWidth: 1)
                )
                .padding(.bottom, 16)

            if dockerPrune {
                pruneList(dark: dark)
                    .padding(.bottom, 12)
            }

            Text(dockerPrune ? "Will run" : "Command")
                .font(Hearth.ui(11))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 4)
            Text(commandText)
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
                .accessibilityLabel("Command \(commandText)")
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
                    copy(commandText)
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
                            : Hearth.ember(dark: dark)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .disabled(state.commandBusy)
                    .accessibilityLabel(command.runTitle)
                    .accessibilityHint("Runs the command. This is permanent and is not Trash.")
                } else {
                    Button(command.firstConfirmTitle) {
                        state.requestCommandRun()
                    }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(13, weight: .semibold))
                    .foregroundStyle(Hearth.plaster)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(
                        firstBlocked
                            ? Hearth.muted(dark: dark).opacity(0.4)
                            : Hearth.ember(dark: dark)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .disabled(firstBlocked)
                    .accessibilityLabel(command.firstConfirmTitle)
                    .accessibilityHint(firstHint(firstBlocked: firstBlocked, listing: listing, empty: emptySelection))
                }
            }
            .padding(.top, 18)
        }
        .padding(24)
        .frame(minWidth: 560, minHeight: dockerPrune ? 520 : 240)
        .background(Hearth.windowBackground(dark: dark))
    }

    /// Unused Docker rows the user may uncheck.
    @ViewBuilder
    private func pruneList(dark: Bool) -> some View {
        Text("What will be pruned")
            .font(Hearth.ui(11))
            .foregroundStyle(Hearth.muted(dark: dark))
            .padding(.bottom, 4)
        if state.isListingCommandReclaim {
            Text("Listing unused Docker objects…")
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.vertical, 12)
        } else if state.commandReclaimItems.isEmpty, state.commandError == nil {
            Text("Nothing unused to prune.")
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.vertical, 12)
        } else if !state.commandReclaimItems.isEmpty {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(DockerReclaimKind.allCases, id: \.self) { kind in
                        let rows = state.commandReclaimItems.filter { $0.kind == kind }
                        if !rows.isEmpty {
                            Text(kind.title)
                                .font(Hearth.ui(11, weight: .medium))
                                .foregroundStyle(Hearth.sage(dark: dark))
                                .padding(.top, 8)
                                .padding(.bottom, 2)
                            ForEach(rows) { item in
                                pruneRow(item, dark: dark)
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 280)
        }
    }

    private func pruneRow(_ item: DockerReclaimItem, dark: Bool) -> some View {
        let frozen = state.commandAwaitingSecondConfirm
        return Toggle(isOn: Binding(
            get: { state.commandIncludedIDs.contains(item.id) },
            set: { checked in
                if frozen { return }
                if checked {
                    state.commandIncludedIDs.insert(item.id)
                } else {
                    state.commandIncludedIDs.remove(item.id)
                }
            }
        )) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(Hearth.ui(13))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text(item.detail)
                        .font(Hearth.mono(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer(minLength: 12)
                Text(ByteSize.format(item.size))
                    .font(Hearth.ui(12))
                    .monospacedDigit()
                    .foregroundStyle(Hearth.text(dark: dark))
            }
        }
        .toggleStyle(.checkbox)
        .disabled(frozen)
        .padding(.vertical, 5)
        .accessibilityLabel(
            state.commandIncludedIDs.contains(item.id)
                ? "Include \(item.title) in prune, \(ByteSize.format(item.size))"
                : "Exclude \(item.title) from prune, \(ByteSize.format(item.size))"
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(height: 1)
        }
    }

    private func displayedCommand(_ command: ExternalCommand) -> String {
        if isDockerPrune(command) {
            return DockerPruneCatalog.display(for: state.includedReclaimItems)
        }
        return command.display
    }

    private func isDockerPrune(_ command: ExternalCommand) -> Bool {
        if case .dockerPrune = command { return true }
        return false
    }

    /// Ember for Homebrew and plain prune. Permanent stays on named volumes.
    private func warningColor(_ command: ExternalCommand, dark: Bool) -> Color {
        if case .dockerPrune(true) = command {
            return Hearth.permanent(dark: dark)
        }
        return Hearth.ember(dark: dark)
    }

    private func firstHint(firstBlocked: Bool, listing: Bool, empty: Bool) -> String {
        if listing { return "Wait until unused Docker objects are listed." }
        if empty { return "Check at least one item to prune." }
        if firstBlocked { return "Check the extra confirmation first." }
        return "Shows a second confirm. Does not run the command yet."
    }

    private func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
