// Installed apps taken from the existing scan tree — not a second scanner.
// Swift note: a `.app` is a package, so the map stores it as a file. This
// catalog still treats the name as an app and reads Info.plist for labels.

internal import Foundation

/// Which Applications folder an app sits in.
enum AppFolder: String, CaseIterable, Sendable {
    case computer
    case home
    case system

    /// Short list heading.
    var title: String {
        switch self {
        case .computer: return "This Mac"
        case .home: return "Home"
        case .system: return "System"
        }
    }

    /// Path shown under the app name.
    func pathLabel(home: URL) -> String {
        switch self {
        case .computer: return "/Applications"
        case .home: return home.appendingPathComponent("Applications").path
        case .system: return "/System/Applications"
        }
    }
}

/// Display name, version, and bundle ID from an app's Info.plist.
struct AppBundleMetadata: Sendable, Hashable {
    /// `CFBundleDisplayName` or `CFBundleName`.
    var name: String?
    /// `CFBundleShortVersionString`, else `CFBundleVersion`.
    var version: String?
    /// `CFBundleIdentifier`.
    var bundleIdentifier: String?

    /// Reads `Contents/Info.plist` inside `url`. Missing keys stay nil.
    static func read(at url: URL) -> AppBundleMetadata {
        let plist = url.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plist),
              let object = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let dict = object as? [String: Any]
        else {
            return AppBundleMetadata(name: nil, version: nil, bundleIdentifier: nil)
        }
        let display = string(dict["CFBundleDisplayName"])
        let bundleName = string(dict["CFBundleName"])
        let shortVersion = string(dict["CFBundleShortVersionString"])
        let build = string(dict["CFBundleVersion"])
        return AppBundleMetadata(
            name: display ?? bundleName,
            version: shortVersion ?? build,
            bundleIdentifier: string(dict["CFBundleIdentifier"])
        )
    }

    /// String value from a plist entry, ignoring empty strings.
    private static func string(_ value: Any?) -> String? {
        guard let text = value as? String else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// One installed `.app` for the Applications job.
struct InstalledApp: Identifiable, Hashable, Sendable {
    /// Path identity.
    var id: URL { url }
    /// Bundle folder.
    var url: URL
    /// Display name.
    var name: String
    /// Marketing version, when the plist has one.
    var version: String?
    /// Bundle identifier, when the plist has one.
    var bundleIdentifier: String?
    /// On-disk size from the scan cache, or zero until measured.
    var size: Int64
    /// Which Applications folder this bundle lives in.
    var location: AppFolder

    /// Line under the name: bundle ID, version, folder.
    func metaLine(home: URL) -> String {
        var parts: [String] = []
        if let bundleIdentifier, !bundleIdentifier.isEmpty {
            parts.append(bundleIdentifier)
        }
        if let version, !version.isEmpty {
            parts.append(version)
        }
        parts.append(location.pathLabel(home: home))
        return parts.joined(separator: " · ")
    }
}

/// Collects `.app` bundles from `/Applications`, `~/Applications`, and
/// `/System/Applications`, including one folder of nesting such as Utilities.
enum ApplicationCatalog {
    /// The three folders this job reads. Does not walk the rest of the disk.
    static func searchRoots(
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            home.appendingPathComponent("Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
        ]
    }

    /// Whether `url` is one of the three Application folders.
    static func isSearchRoot(
        _ url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> Bool {
        let path = normalizedPath(url)
        return searchRoots(home: home).contains { normalizedPath($0) == path }
    }

    /// Whether listing `url` should keep every child, not the map's cap of 80.
    ///
    /// Search roots and one folder under them (Utilities, Setapp) can hold
    /// more than 80 apps. The map rolls extras into "other"; this job cannot.
    static func shouldListEveryChild(
        of url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> Bool {
        let path = normalizedPath(url)
        for root in searchRoots(home: home) {
            let rootPath = normalizedPath(root)
            if path == rootPath { return true }
            guard path.hasPrefix(rootPath + "/") else { continue }
            let rest = path.dropFirst(rootPath.count + 1)
            if !rest.contains("/") { return true }
        }
        return false
    }

    /// Whether `url` is an application bundle.
    static func isApplicationBundle(_ url: URL) -> Bool {
        url.pathExtension.caseInsensitiveCompare("app") == .orderedSame
    }

    /// Whether `node` is an application bundle.
    static func isApplicationBundle(_ node: FileNode) -> Bool {
        isApplicationBundle(node.url)
    }

    /// Which search root contains `url`, if any.
    static func folder(
        containing url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> AppFolder? {
        let path = normalizedPath(url)
        let homeApps = normalizedPath(home.appendingPathComponent("Applications", isDirectory: true))
        if path == "/System/Applications" || path.hasPrefix("/System/Applications/") {
            return .system
        }
        if path == homeApps || path.hasPrefix(homeApps + "/") {
            return .home
        }
        if path == "/Applications" || path.hasPrefix("/Applications/") {
            return .computer
        }
        return nil
    }

    /// Apps under the search roots, largest first.
    ///
    /// Looks one folder deep so `/Applications/Utilities/Terminal.app` is
    /// included. Does not enter a `.app`.
    ///
    /// - Parameters:
    ///   - childrenOf: Immediate scan-tree children of a folder.
    ///   - metadataAt: Info.plist reader. Tests inject a fake.
    ///   - home: Current user's home. Tests pass a fake home.
    static func apps(
        childrenOf: (URL) -> [FileNode],
        metadataAt: (URL) -> AppBundleMetadata = AppBundleMetadata.read,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [InstalledApp] {
        var found: [InstalledApp] = []
        var seen: Set<String> = []
        for root in searchRoots(home: home) {
            guard let location = folder(containing: root, home: home) else { continue }
            for child in childrenOf(root) {
                appendApp(
                    child,
                    location: location,
                    into: &found,
                    seen: &seen,
                    metadataAt: metadataAt
                )
                if child.isDirectory, !isApplicationBundle(child) {
                    for nested in childrenOf(child.url) {
                        appendApp(
                            nested,
                            location: location,
                            into: &found,
                            seen: &seen,
                            metadataAt: metadataAt
                        )
                    }
                }
            }
        }
        return ranked(found)
    }

    /// Apps whose name, bundle ID, or version fuzzy-matches `query`, or whose
    /// path contains it. Paths stay contains-only so long folders do not spam.
    static func matching(_ apps: [InstalledApp], query: String) -> [InstalledApp] {
        let needle = QueryMatch.needle(from: query)
        if needle.isEmpty { return ranked(apps) }
        return ranked(apps.filter { app in
            if QueryMatch.fuzzy(app.name, needle: needle) { return true }
            if let bundleIdentifier = app.bundleIdentifier,
               QueryMatch.fuzzy(bundleIdentifier, needle: needle) {
                return true
            }
            if let version = app.version, QueryMatch.fuzzy(version, needle: needle) {
                return true
            }
            return QueryMatch.contains(app.url.path, needle: needle)
        })
    }

    /// Largest app first, then name.
    static func ranked(_ apps: [InstalledApp]) -> [InstalledApp] {
        apps.sorted { lhs, rhs in
            if lhs.size != rhs.size { return lhs.size > rhs.size }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    /// Adds `node` when it is a new `.app`.
    private static func appendApp(
        _ node: FileNode,
        location: AppFolder,
        into found: inout [InstalledApp],
        seen: inout Set<String>,
        metadataAt: (URL) -> AppBundleMetadata
    ) {
        guard isApplicationBundle(node) else { return }
        let path = normalizedPath(node.url)
        if seen.contains(path) { return }
        seen.insert(path)
        let meta = metadataAt(node.url)
        let fallback = node.url.deletingPathExtension().lastPathComponent
        found.append(
            InstalledApp(
                url: node.url,
                name: meta.name ?? fallback,
                version: meta.version,
                bundleIdentifier: meta.bundleIdentifier,
                size: node.size,
                location: location
            )
        )
    }

    /// Absolute path without a trailing slash (except `/`).
    static func normalizedPath(_ url: URL) -> String {
        var path = url.standardizedFileURL.path
        if path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }
}
