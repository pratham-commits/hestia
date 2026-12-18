// Rasterize ShrineIcon.makeAppIcon into an .iconset, then iconutil writes .icns.
// Swift note: `@main` is the entry for this tiny helper binary.

internal import AppKit
internal import Foundation

@main
enum MakeIcon {
    static func main() {
        _ = NSApplication.shared
        guard CommandLine.arguments.count >= 2 else {
            fputs("usage: make-icon <AppIcon.appiconset>\n", stderr)
            exit(1)
        }
        let dest = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try? FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)

        let specs: [(Int, String)] = [
            (16, "icon_16x16.png"),
            (32, "icon_16x16@2x.png"),
            (32, "icon_32x32.png"),
            (64, "icon_32x32@2x.png"),
            (128, "icon_128x128.png"),
            (256, "icon_128x128@2x.png"),
            (256, "icon_256x256.png"),
            (512, "icon_256x256@2x.png"),
            (512, "icon_512x512.png"),
            (1024, "icon_512x512@2x.png"),
        ]
        for (px, name) in specs {
            let image = ShrineIcon.makeAppIcon(pixelSize: px)
            guard let tiff = image.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:])
            else {
                fputs("failed to rasterize \(name)\n", stderr)
                exit(1)
            }
            try? png.write(to: dest.appendingPathComponent(name))
        }

        let iconset = dest.deletingLastPathComponent().appendingPathComponent("AppIcon.iconset")
        try? FileManager.default.removeItem(at: iconset)
        try? FileManager.default.copyItem(at: dest, to: iconset)
        let icns = dest.appendingPathComponent("AppIcon.icns")
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
        proc.arguments = ["-c", "icns", "-o", icns.path, iconset.path]
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            fputs("iconutil launch failed: \(error)\n", stderr)
            exit(1)
        }
        try? FileManager.default.removeItem(at: iconset)
        if proc.terminationStatus != 0 {
            fputs("iconutil failed\n", stderr)
            exit(1)
        }
        fputs("wrote \(icns.path)\n", stdout)
    }
}
