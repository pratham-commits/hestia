// Homebrew formulae and casks. Uninstall is a command, not Trash.
// Swift note: this view never calls brew itself. The deletion service does.

internal import AppKit
internal import SwiftUI

/// Homebrew job: list packages, then show `brew uninstall --zap`.
struct HomebrewPane: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme
    @State private var query = ""

    var body: some View {
        let dark = scheme == .dark
        let packages = visiblePackages
        let groups = HomebrewCatalog.grouped(packages)
        VStack(alignment: .leading, spacing: 0) {
            Text("Homebrew")
                .font(Hearth.ui(11))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 4)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Homebrew")
                        .font(Hearth.title(28, display: true))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text(summaryLine)
                        .font(Hearth.ui(13))
                        .monospacedDigit()
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                Button {
                    state.refreshHomebrew()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .labelStyle(.iconOnly)
                        .font(Hearth.ui(13, weight: .medium))
                        .foregroundStyle(Hearth.ember(dark: dark))
                }
                .buttonStyle(.plain)
                .help("Refresh")
                .accessibilityLabel("Refresh")
            }
            .padding(.bottom, 8)

            Text("Uninstall is Homebrew’s own command. It is not Trash. Hestia shows the exact command, asks you to check that zap is permanent, then asks a second confirm before it runs.")
                .font(Hearth.ui(12))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, 10)

            TextField("Filter formulae and casks", text: $query)
                .textFieldStyle(.plain)
                .font(Hearth.ui(13))
                .foregroundStyle(Hearth.text(dark: dark))
                .accessibilityLabel("Filter formulae and casks")
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .background(Hearth.sidebarBackground(dark: dark))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Hearth.hair(dark: dark), lineWidth: 1)
                )
                .padding(.bottom, 10)

            if JobListStatus.showsLoadingBanner(
                isListing: state.isListingHomebrew,
                isEmpty: packages.isEmpty
            ) {
                Text("Reading brew list…")
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 8)
            } else if let message = state.homebrewError {
                Text(message)
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.permanent(dark: dark))
                    .padding(.bottom, 8)
            }

            Group {
                if packages.isEmpty {
                    emptyCopy(dark: dark)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            ForEach(groups, id: \.kind) { pair in
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(pair.kind.title)
                                        .font(Hearth.ui(12, weight: .medium))
                                        .foregroundStyle(Hearth.muted(dark: dark))
                                        .padding(.bottom, 4)
                                    ForEach(pair.packages) { package in
                                        row(package, dark: dark)
                                    }
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .padding(28)
        .background(Hearth.windowBackground(dark: dark))
        .task {
            state.prepareHomebrewJob()
        }
    }

    private var visiblePackages: [HomebrewPackage] {
        HomebrewCatalog.matching(state.homebrewPackages, query: query)
    }

    private var summaryLine: String {
        let formulae = state.homebrewPackages.filter { $0.kind == .formula }.count
        let casks = state.homebrewPackages.filter { $0.kind == .cask }.count
        return "\(formulae) formulae · \(casks) casks · prefix \(state.homebrewPrefix.path)"
    }

    private func row(_ package: HomebrewPackage, dark: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(package.name)
                    .font(Hearth.ui(13.5))
                    .foregroundStyle(Hearth.text(dark: dark))
                Text(package.uninstallCommand.display)
                    .font(Hearth.mono(11))
                    .foregroundStyle(Hearth.muted(dark: dark))
            }
            Spacer(minLength: 12)
            if package.size > 0 {
                Text(ByteSize.format(package.size))
                    .font(Hearth.ui(13))
                    .monospacedDigit()
                    .foregroundStyle(Hearth.text(dark: dark))
                    .padding(.trailing, 8)
            }
            Button("Uninstall…") {
                state.beginCommand(package.uninstallCommand)
            }
            .buttonStyle(.plain)
            .font(Hearth.ui(12, weight: .medium))
            .foregroundStyle(Hearth.permanent(dark: dark))
            .accessibilityLabel("Uninstall \(package.name)")
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(height: 1)
        }
    }

    private func emptyCopy(dark: Bool) -> some View {
        let text: String
        if state.homebrewError != nil,
           query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !state.isListingHomebrew {
            text = "Homebrew did not return a list."
        } else {
            text = JobListStatus.emptyText(
                query: query,
                isListing: state.isListingHomebrew,
                loading: "Reading brew list…",
                noMatch: "No packages match.",
                idle: "No formulae or casks."
            )
        }
        return Text(text)
            .font(Hearth.ui(13))
            .foregroundStyle(Hearth.muted(dark: dark))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 8)
    }
}
