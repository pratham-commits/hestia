// Hearth colors, type, and window chrome.
// Swift note: an `enum` with no cases is just a namespace. You never make a Hearth value.

internal import SwiftUI
internal import AppKit

/// Plaster, ember, sage, and type for the window.
enum Hearth {
    // Plaster (light) and pit (dark). Hex values are locked in docs/design.md.
    static let plaster = Color(hex: 0xF3EDE3)
    static let linen = Color(hex: 0xE8DFD2)
    static let soot = Color(hex: 0x2C261E)
    static let dust = Color(hex: 0x6F675C)
    static let ember = Color(hex: 0xC45C32)
    static let sage = Color(hex: 0x5E7350)
    static let ash = Color(hex: 0xA39A8C)
    static let stone = Color(hex: 0x7D8B8A)
    static let permanent = Color(hex: 0x7A2E2E)
    static let tileAsh = Color(hex: 0xCFC6B8)
    static let tileStone = Color(hex: 0x8B9897)

    static let pit = Color(hex: 0x161310)
    static let char = Color(hex: 0x1E1A16)
    static let bone = Color(hex: 0xE7DCCE)
    static let dustDark = Color(hex: 0x9A9084)
    static let emberDark = Color(hex: 0xE07A48)
    static let sageDark = Color(hex: 0x8AA078)
    static let ashDark = Color(hex: 0x3A342C)
    static let stoneDark = Color(hex: 0x4A5554)
    static let permanentDark = Color(hex: 0xE8A0A0)
    static let tileAshDark = Color(hex: 0x3A342C)
    static let tileStoneDark = Color(hex: 0x4A5554)

    // Owner pigments. The storage map fills a claimed folder with one of these.
    static let ownerClay = Color(hex: 0xC17F59)
    static let ownerOchre = Color(hex: 0xB8963A)
    static let ownerOlive = Color(hex: 0x6B7A3A)
    static let ownerRust = Color(hex: 0xA34A32)
    static let ownerTeal = Color(hex: 0x5A7A78)
    static let ownerBrown = Color(hex: 0x8B5E3C)

    /// Light-mode fills for the six owner pigments, in pigment-index order.
    static let ownerFillsLight: [UInt32] = [
        0xC17F59, 0xB8963A, 0x6B7A3A, 0xA34A32, 0x5A7A78, 0x8B5E3C,
    ]
    /// Dark-mode fills. Slightly lifted so tiles still read on pit.
    static let ownerFillsDark: [UInt32] = [
        0xA56845, 0x9A7C2E, 0x7A8A48, 0xB4543A, 0x6A8A88, 0xA07050,
    ]

    /// Map and legend fill for `FolderOwner.pigment`.
    static func ownerFill(pigment: Int, dark: Bool) -> Color {
        let fills = dark ? ownerFillsDark : ownerFillsLight
        return Color(hex: fills[pigment % fills.count])
    }

    static func windowBackground(dark: Bool) -> Color { dark ? pit : plaster }
    static func sidebarBackground(dark: Bool) -> Color { dark ? char : linen }
    static func text(dark: Bool) -> Color { dark ? bone : soot }
    static func muted(dark: Bool) -> Color { dark ? dustDark : dust }
    static func ember(dark: Bool) -> Color { dark ? emberDark : ember }
    static func sage(dark: Bool) -> Color { dark ? sageDark : sage }
    static func ashFill(dark: Bool) -> Color { dark ? tileAshDark : tileAsh }
    static func stoneFill(dark: Bool) -> Color { dark ? tileStoneDark : tileStone }
    static func permanent(dark: Bool) -> Color { dark ? permanentDark : permanent }
    static func hair(dark: Bool) -> Color {
        (dark ? bone : soot).opacity(dark ? 0.16 : 0.14)
    }

    /// New York for titles. `design: .serif` is how SwiftUI picks New York on macOS.
    static func title(_ size: CGFloat, display: Bool = false) -> Font {
        if display {
            return .system(size: size, weight: .medium, design: .serif)
        }
        return .system(size: size, weight: .regular, design: .serif)
    }

    /// SF Pro for UI chrome.
    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    /// SF Mono for paths.
    static func mono(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .monospaced)
    }
}

extension Color {
    /// Build a Color from a 6-digit hex like 0xF3EDE3.
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    func nsColor(dark: Bool) -> NSColor {
        NSColor(self).usingColorSpace(.sRGB) ?? (dark ? .white : .black)
    }
}

extension NSColor {
    /// Same hex helper for AppKit drawing (the map is an NSView).
    static func hearthHex(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    /// Same owner pigment the SwiftUI legend uses.
    static func hearthOwnerFill(pigment: Int, dark: Bool) -> NSColor {
        let fills = dark ? Hearth.ownerFillsDark : Hearth.ownerFillsLight
        return hearthHex(fills[pigment % fills.count])
    }
}
