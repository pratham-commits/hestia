// One row of clay-chip swatches under the map. Not a stack of widgets.

internal import SwiftUI

/// Clay-chip swatches under the map.
struct MapLegendView: View {
    var dark: Bool
    /// Apps that own tiles in the current folder. Empty when none match.
    var owners: [FolderOwner] = []

    var body: some View {
        HStack(spacing: 14) {
            chip(Hearth.ashFill(dark: dark), "No owner")
            chip(Hearth.stoneFill(dark: dark), "System, not removable")
            ForEach(owners, id: \.bundleID) { owner in
                chip(Hearth.ownerFill(pigment: owner.pigment, dark: dark), owner.appName)
            }
            Spacer()
        }
        .padding(.top, 10)
    }

    private func chip(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
                .font(Hearth.ui(11))
                .foregroundStyle(Hearth.muted(dark: dark))
        }
        .accessibilityLabel(label)
    }
}
