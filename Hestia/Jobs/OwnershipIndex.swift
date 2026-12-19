// Longest-prefix owner for a Library folder or .app.
// Swift note: macOS has no "who owns this folder?" API. We build the map
// from installed bundle IDs and a short list of known Library parents.

internal import Foundation

/// App that owns a folder on the storage map.
struct FolderOwner: Hashable, Sendable {
    /// Bundle identifier used for matching.
    var bundleID: String
    /// Display name painted on the tile and inspect bar.
    var appName: String
    /// Which of the six hearth pigments to fill with. Stable per bundle ID.
    var pigment: Int

    /// Inspect-bar and hover line.
    var ownedByLine: String { "Owned by \(appName)" }

    /// Six owner pigments, looping. Same ID always lands on the same chip.
    static func pigment(for bundleID: String) -> Int {
        var hash = 0
        for byte in bundleID.utf8 {
            hash = hash &* 31 &+ Int(byte)
        }
        return abs(hash) % pigmentCount
    }

    /// Clay, ochre, olive, rust, teal, brown.
    static let pigmentCount = 6
}

/// Longest-prefix lookup from installed apps onto known Library paths.
struct OwnershipIndex: Sendable {
    /// Exact claimed paths. Lookup walks from the URL toward `/` so a nested
    /// folder hits the longest prefix without scanning every app.
    private var prefixes: [String: FolderOwner]
    /// Bundle ID → owner, for last-component matches inside Library.
    private var ownersByID: [String: FolderOwner]
    /// Lowercased display name → owner, only under Support and Caches.
    private var ownersByName: [String: FolderOwner]
    /// Known Library parent prefixes where a last-component ID may match.
    private var libraryRoots: [String]
    /// Support and Caches prefixes where a display-name folder may match.
    private var namedRoots: [String]

    /// Empty index. Tests start here and `make` fills it.
    static let empty = OwnershipIndex(
        prefixes: [:],
        ownersByID: [:],
        ownersByName: [:],
        libraryRoots: [],
        namedRoots: []
    )

    /// Builds the index from apps that are actually installed.
    ///
    /// - Parameters:
    ///   - apps: Installed `.app` rows. Apps without a bundle ID are skipped.
    ///   - home: Current user's home. Tests pass a fake home.
    ///   - lab: Throwaway lab Library, so tests never touch `~/Library`.
    static func make(
        apps: [InstalledApp],
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> OwnershipIndex {
        var prefixes: [String: FolderOwner] = [:]
        var ownersByID: [String: FolderOwner] = [:]
        var ownersByName: [String: FolderOwner] = [:]
        let libraries = libraryRoots(home: home, lab: lab)
        let named = namedRoots(home: home, lab: lab)
        for app in apps {
            guard let bundleID = app.bundleIdentifier, !bundleID.isEmpty else { continue }
            let owner = FolderOwner(
                bundleID: bundleID,
                appName: app.name,
                pigment: FolderOwner.pigment(for: bundleID)
            )
            ownersByID[bundleID] = owner
            ownersByName[app.name.lowercased()] = owner
            prefixes[ApplicationCatalog.normalizedPath(app.url)] = owner
            for root in libraries {
                prefixes[root + "/" + bundleID] = owner
                prefixes[root + "/group." + bundleID] = owner
            }
            for root in named {
                prefixes[root + "/" + app.name] = owner
            }
            for path in companionPaths(bundleID: bundleID, libraries: libraries) {
                prefixes[path] = owner
            }
        }
        return OwnershipIndex(
            prefixes: prefixes,
            ownersByID: ownersByID,
            ownersByName: ownersByName,
            libraryRoots: libraries,
            namedRoots: named
        )
    }

    /// Owner of `url`, or `nil` when no installed app claims it.
    ///
    /// - Complexity: O(depth of `url`). Does not scan every installed app.
    func owner(of url: URL) -> FolderOwner? {
        let path = ApplicationCatalog.normalizedPath(url)
        var cursor = path
        while true {
            if let owner = prefixes[cursor] { return owner }
            guard let parent = Self.parentPath(cursor) else { break }
            cursor = parent
        }
        guard isUnderLibrary(path) else { return nil }
        return ownerFromLastComponent(url.lastPathComponent, path: path)
    }

    /// Parent of a normalized path. `nil` at `/`.
    private static func parentPath(_ path: String) -> String? {
        if path == "/" { return nil }
        guard let slash = path.lastIndex(of: "/") else { return nil }
        if slash == path.startIndex { return "/" }
        return String(path[..<slash])
    }

    /// Last-component match inside a known Library folder.
    private func ownerFromLastComponent(_ rawName: String, path: String) -> FolderOwner? {
        let name = strippedName(rawName)
        if let owner = ownersByID[name] { return owner }
        if name.hasPrefix("group."), let owner = ownersByID[String(name.dropFirst(6))] {
            return owner
        }
        if let owner = ownerFromTeamPrefix(name) { return owner }
        if isUnderNamedRoot(path), let owner = ownersByName[name.lowercased()] {
            return owner
        }
        return nil
    }

    /// `TEAMID.<bundleID>` where TEAMID is ten alphanumeric characters.
    private func ownerFromTeamPrefix(_ name: String) -> FolderOwner? {
        guard let dot = name.firstIndex(of: ".") else { return nil }
        let team = name[..<dot]
        guard team.count == 10, team.allSatisfy(\.isTeamPrefixCharacter) else { return nil }
        let rest = String(name[name.index(after: dot)...])
        return ownersByID[rest]
    }

    private func isUnderLibrary(_ path: String) -> Bool {
        libraryRoots.contains { path == $0 || path.hasPrefix($0 + "/") }
    }

    private func isUnderNamedRoot(_ path: String) -> Bool {
        namedRoots.contains { path == $0 || path.hasPrefix($0 + "/") }
    }

    /// Drops leftover-style suffixes so `com.foo.plist` still matches.
    private func strippedName(_ name: String) -> String {
        let suffixes = [".plist", ".savedState", ".log", ".binarycookies"]
        for suffix in suffixes where name.hasSuffix(suffix) {
            return String(name.dropLast(suffix.count))
        }
        return name
    }

    private static func libraryRoots(home: URL, lab: URL) -> [String] {
        let user = home.appendingPathComponent("Library", isDirectory: true)
        let system = URL(fileURLWithPath: "/Library", isDirectory: true)
        let labLibrary = lab.appendingPathComponent("Library", isDirectory: true)
        let names = [
            "Containers", "Group Containers", "Application Support", "Caches",
            "Logs", "HTTPStorages", "WebKit", "Application Scripts",
            "Saved Application State", "Preferences", "Preferences/ByHost",
            "LaunchAgents",
        ]
        var roots: [String] = []
        for library in [user, system, labLibrary] {
            roots.append(ApplicationCatalog.normalizedPath(library))
            for name in names {
                roots.append(
                    ApplicationCatalog.normalizedPath(
                        library.appendingPathComponent(name, isDirectory: true)
                    )
                )
            }
        }
        roots.append(
            ApplicationCatalog.normalizedPath(
                URL(fileURLWithPath: "/Library/LaunchDaemons", isDirectory: true)
            )
        )
        return roots
    }

    private static func namedRoots(home: URL, lab: URL) -> [String] {
        let folders = ["Application Support", "Caches"]
        var roots: [String] = []
        for library in [
            home.appendingPathComponent("Library", isDirectory: true),
            URL(fileURLWithPath: "/Library", isDirectory: true),
            lab.appendingPathComponent("Library", isDirectory: true),
        ] {
            for name in folders {
                roots.append(
                    ApplicationCatalog.normalizedPath(
                        library.appendingPathComponent(name, isDirectory: true)
                    )
                )
            }
        }
        return roots
    }

    /// File names that carry the bundle ID plus a suffix.
    private static func companionPaths(bundleID: String, libraries: [String]) -> [String] {
        var paths: [String] = []
        for root in libraries {
            if root.hasSuffix("/Preferences") || root.hasSuffix("/LaunchAgents")
                || root.hasSuffix("/LaunchDaemons") {
                paths.append(root + "/" + bundleID + ".plist")
            }
            if root.hasSuffix("/Saved Application State") {
                paths.append(root + "/" + bundleID + ".savedState")
            }
            if root.hasSuffix("/Logs") {
                paths.append(root + "/" + bundleID + ".log")
            }
        }
        return paths
    }
}

private extension Character {
    var isTeamPrefixCharacter: Bool {
        ("A"..."Z").contains(self) || ("0"..."9").contains(self)
    }
}
