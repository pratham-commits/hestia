// POSIX path onto the general pasteboard for Finder Go to Folder.
// Swift note: `writeObjects` is the AppKit write that actually lands on
// the clipboard. `setString` after `clearContents` can silently no-op.

internal import AppKit
internal import Foundation

/// Copies a folder path so it can be pasted into Finder.
enum PasteboardPath {
    /// Confirmation shown next to the storage crumbs after a successful copy.
    static let copiedNotice = "Copied path"

    /// How long the confirmation stays on screen.
    static let noticeDurationNanoseconds: UInt64 = 1_600_000_000

    /// Writes the POSIX path for `url`. False when the URL is the synthetic volumes root.
    @discardableResult
    static func copy(_ url: URL) -> Bool {
        guard let path = HestiaURLs.finderPastePath(for: url) else { return false }
        return copyPath(path)
    }

    /// Writes `path` onto the general pasteboard as plain text.
    @discardableResult
    static func copyPath(_ path: String) -> Bool {
        let board = NSPasteboard.general
        board.clearContents()
        let ok = board.writeObjects([path as NSString])
        if !ok {
            board.declareTypes([.string], owner: nil)
            return board.setString(path, forType: .string)
        }
        return board.string(forType: .string) == path
    }
}
