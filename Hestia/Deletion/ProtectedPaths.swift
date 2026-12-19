// Paths Hestia must never move to Trash.
// Swift note: this is a table of rules, not a list copied into every screen.

internal import Foundation

/// The denylist. Map, list, and the deletion service all ask this one type.
enum ProtectedPaths {
    /// Why a path is blocked, if it is.
    ///
    /// - Parameters:
    ///   - url: Path the user picked.
    ///   - home: Current user's home. Tests pass a fake home.
    ///   - hestiaBundle: This app's `.app` folder.
    /// - Returns: A short reason, or `nil` if Trash is allowed.
    static func blockReason(
        for url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        hestiaBundle: URL = Bundle.main.bundleURL
    ) -> String? {
        let path = normalize(url)
        if path.isEmpty || path == "/" {
            return "The disk root cannot go to Trash."
        }

        let homePath = normalize(home)
        let bundlePath = normalize(hestiaBundle)

        if path == homePath {
            return "Your home folder cannot go to Trash as a whole."
        }
        if path == "/Users" {
            return "The Users folder cannot go to Trash as a whole."
        }
        if path == "/Applications" {
            return "Applications cannot go to Trash as a whole. Pick one app."
        }

        if isThisApp(path: path, bundlePath: bundlePath) {
            return "Hestia cannot move itself to Trash."
        }

        for prefix in systemPrefixes {
            if isPath(path, under: prefix) {
                return "System paths stay where they are."
            }
        }

        for folder in userProtectedFolders {
            let locked = home.appendingPathComponent(folder, isDirectory: true)
            if isPath(path, under: normalize(locked)) {
                return "\(folder) is kept out of Trash."
            }
        }

        for name in hiddenUserFolders {
            let locked = home.appendingPathComponent(name, isDirectory: true)
            if isPath(path, under: normalize(locked)) {
                return "\(name) is kept out of Trash."
            }
        }

        return nil
    }

    /// Whether Trash is refused for `url`.
    static func isProtected(
        _ url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        hestiaBundle: URL = Bundle.main.bundleURL
    ) -> Bool {
        blockReason(for: url, home: home, hestiaBundle: hestiaBundle) != nil
    }

    /// Prefixes of the signed system and other volumes we never Trash.
    private static let systemPrefixes = [
        "/System",
        "/bin",
        "/sbin",
        "/usr",
        "/Library/Apple",
        "/Library/Application Support/com.apple.TCC",
        "/private/var/vm",
        "/opt/homebrew",
        "/Volumes/Preboot",
        "/Volumes/Recovery",
        "/System/Volumes/Preboot",
        "/System/Volumes/Update",
        "/System/Volumes/VM",
    ]

    /// Folders under the home directory whose contents stay put.
    private static let userProtectedFolders = [
        "Documents",
        "Desktop",
        "Pictures",
        "Movies",
        "Music",
        "Library/Mobile Documents",
        "Library/Keychains",
        "Library/Mail",
        "Library/Messages",
        "Library/Safari",
    ]

    /// Dot-folders under home that hold keys and cluster config.
    private static let hiddenUserFolders = [
        ".ssh",
        ".gnupg",
        ".aws",
        ".kube",
    ]

    /// Absolute path without a trailing slash (except `/`).
    static func normalize(_ url: URL) -> String {
        var path = url.resolvingSymlinksInPath().standardizedFileURL.path
        if path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }

    /// True when `path` is `prefix` or a file inside it.
    private static func isPath(_ path: String, under prefix: String) -> Bool {
        path == prefix || path.hasPrefix(prefix + "/")
    }

    /// True when `path` is the running app or a file inside it.
    private static func isThisApp(path: String, bundlePath: String) -> Bool {
        guard bundlePath.hasSuffix(".app") else { return false }
        return isPath(path, under: bundlePath)
    }
}
