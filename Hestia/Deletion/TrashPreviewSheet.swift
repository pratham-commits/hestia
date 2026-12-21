// Preview and confirm before anything moves to Trash.
// Swift note: this sheet only *asks*. The deletion service does the move.

internal import SwiftUI

/// Checkbox list of paths, then Cancel or Move to Trash.
struct TrashPreviewSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var scheme
    @State private var selected: Set<URL> = []

    var body: some View {
        let dark = scheme == .dark
        let items = state.trashPreview
        VStack(alignment: .leading, spacing: 0) {
            Text("Move to Trash")
                .font(Hearth.title(22, display: true))
                .foregroundStyle(Hearth.text(dark: dark))
                .padding(.bottom, 6)
            Text("Finder can Put Back these items. Nothing is deleted in place.")
                .font(Hearth.ui(12))
                .foregroundStyle(Hearth.muted(dark: dark))
                .padding(.bottom, leftoverHint == nil ? 16 : 6)
            if let leftoverHint {
                Text(leftoverHint)
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.muted(dark: dark))
                    .padding(.bottom, 16)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(items) { item in
                        row(item, dark: dark)
                    }
                }
            }
            .frame(maxHeight: 360)

            if let message = state.trashError {
                Text(message)
                    .font(Hearth.ui(12))
                    .foregroundStyle(Hearth.permanent(dark: dark))
                    .padding(.top, 10)
            }

            HStack {
                Button("Cancel") { state.cancelTrash() }
                    .buttonStyle(.plain)
                    .font(Hearth.ui(13))
                    .foregroundStyle(Hearth.muted(dark: dark))
                Spacer()
                Button(confirmTitle) {
                    state.confirmTrash(urls: items.map(\.url).filter { selected.contains($0) })
                }
                .buttonStyle(.plain)
                .font(Hearth.ui(13, weight: .semibold))
                .foregroundStyle(Hearth.plaster)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(canConfirm ? Hearth.ember(dark: dark) : Hearth.muted(dark: dark).opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .disabled(!canConfirm)
            }
            .padding(.top, 18)
        }
        .padding(24)
        .frame(minWidth: 520, minHeight: 280)
        .background(Hearth.windowBackground(dark: dark))
        .onAppear {
            selected = Set(items.map(\.url))
        }
    }

    /// Extra line when the preview includes leftovers of an app being removed.
    private var leftoverHint: String? {
        let hasLeftover = state.trashPreview.contains {
            $0.why.localizedCaseInsensitiveContains("leftover of this app")
        }
        guard hasLeftover else { return nil }
        return "Uncheck a leftover to leave it on disk. Nothing moves until you confirm."
    }

    private var confirmTitle: String {
        let n = selected.count
        if n == 1 { return "Move 1 item to Trash" }
        return "Move \(n) items to Trash"
    }

    private var canConfirm: Bool {
        !selected.isEmpty && !state.trashBusy
    }

    private func row(_ item: TrashItem, dark: Bool) -> some View {
        let on = selected.contains(item.url)
        return Toggle(isOn: Binding(
            get: { selected.contains(item.url) },
            set: { checked in
                if checked {
                    selected.insert(item.url)
                } else {
                    selected.remove(item.url)
                }
            }
        )) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(Hearth.ui(13))
                        .foregroundStyle(Hearth.text(dark: dark))
                    Text(item.url.path)
                        .font(Hearth.mono(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                        .textSelection(.enabled)
                    Text(item.why)
                        .font(Hearth.ui(11))
                        .foregroundStyle(Hearth.muted(dark: dark))
                }
                Spacer()
                Text(ByteSize.format(item.size))
                    .font(Hearth.ui(12))
                    .monospacedDigit()
                    .foregroundStyle(Hearth.text(dark: dark))
            }
        }
        .toggleStyle(.checkbox)
        .padding(.vertical, 8)
        .accessibilityLabel(on ? "Include \(item.name) in Trash" : "Exclude \(item.name) from Trash")
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Hearth.hair(dark: dark))
                .frame(height: 1)
        }
    }
}
