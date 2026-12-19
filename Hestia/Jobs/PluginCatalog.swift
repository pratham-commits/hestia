// User-domain plugins, LaunchAgents, services, preference panes.
// Swift note: v1 lists and Trashes the file. It does not unload system daemons.

internal import Foundation

/// Kind of user-domain plugin folder.
enum PluginKind: String, CaseIterable, Sendable, Hashable {
    case launchAgent
    case quickLook
    case preferencePane
    case service
    case internetPlugin

    /// List heading.
    var title: String {
        switch self {
        case .launchAgent: return "LaunchAgents"
        case .quickLook: return "Quick Look"
        case .preferencePane: return "Preference panes"
        case .service: return "Services"
        case .internetPlugin: return "Internet Plug-Ins"
        }
    }
}

/// One user-domain plugin or LaunchAgent we can name by bundle ID or Label.
struct PluginItem: Identifiable, Hashable, Sendable {
    /// Path identity.
    var id: URL { url }
    /// File or bundle.
    var url: URL
    /// On-disk size.
    var size: Int64
    /// Folder this came from.
    var kind: PluginKind
    /// Label or bundle ID.
    var identifier: String
    /// True when that ID is in the installed-app list.
    var appIsInstalled: Bool

    /// Row title: identifier, else the file name.
    var title: String { identifier }

    /// Preview line on the Trash sheet.
    var whyLine: String {
        let installed = appIsInstalled ? "app is still installed" : "app is not installed"
        switch kind {
        case .launchAgent:
            return "Label equals bundle ID · \(installed)"
        case .quickLook, .preferencePane, .service, .internetPlugin:
            return "bundle ID equals this folder or file name · \(installed)"
        }
    }
}

/// Collects user-domain plugins we can name. Skips Apple IDs.
enum PluginCatalog {
    /// User-domain folders this job reads. `/Library/LaunchDaemons` stays out
    /// so v1 never offers to unload a system daemon. The trash lab copy is
    /// for live tests that must not touch the real `~/Library`.
    static func searchRoots(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> [(url: URL, kind: PluginKind)] {
        let library = home.appendingPathComponent("Library", isDirectory: true)
        let labLibrary = lab.appendingPathComponent("Library", isDirectory: true)
        func folder(_ root: URL, _ name: String, _ kind: PluginKind) -> (URL, PluginKind) {
            (root.appendingPathComponent(name, isDirectory: true), kind)
        }
        return [
            folder(library, "LaunchAgents", .launchAgent),
            folder(labLibrary, "LaunchAgents", .launchAgent),
            folder(library, "QuickLook", .quickLook),
            folder(library, "PreferencePanes", .preferencePane),
            folder(library, "Services", .service),
            folder(library, "Internet Plug-Ins", .internetPlugin),
        ]
    }

    /// Whether listing `url` should keep every child.
    static func shouldListEveryChild(
        of url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> Bool {
        let path = ApplicationCatalog.normalizedPath(url)
        return searchRoots(home: home, lab: lab).contains {
            ApplicationCatalog.normalizedPath($0.url) == path
        }
    }

    /// Named plugins from listed children.
    static func items(
        childrenOf: (URL) -> [FileNode],
        installedIDs: Set<String>,
        sizeOf: (URL) -> Int64 = { _ in 0 },
        launchLabel: (URL) -> String? = { LeftoverCatalog.launchAgentLabel(at: $0) },
        bundleIDAt: (URL) -> String? = { bundleIdentifier(at: $0) },
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> [PluginItem] {
        var found: [PluginItem] = []
        for root in searchRoots(home: home, lab: lab) {
            for child in childrenOf(root.url) {
                if child.isRollup { continue }
                if ProtectedPaths.isProtected(child.url, home: home) { continue }
                if let item = match(
                    node: child,
                    kind: root.kind,
                    installedIDs: installedIDs,
                    size: sizeOf(child.url) > 0 ? sizeOf(child.url) : child.size,
                    launchLabel: launchLabel,
                    bundleIDAt: bundleIDAt
                ) {
                    found.append(item)
                }
            }
        }
        return found.sorted { lhs, rhs in
            if lhs.kind != rhs.kind {
                return lhs.kind.rawValue < rhs.kind.rawValue
            }
            if lhs.size != rhs.size { return lhs.size > rhs.size }
            return lhs.identifier < rhs.identifier
        }
    }

    /// Items whose title or why-line fuzzy-matches `query`, or whose path contains it.
    static func matching(_ items: [PluginItem], query: String) -> [PluginItem] {
        let needle = QueryMatch.needle(from: query)
        if needle.isEmpty { return items }
        return items.filter {
            QueryMatch.fuzzy($0.title, needle: needle)
                || QueryMatch.contains($0.url.path, needle: needle)
                || QueryMatch.fuzzy($0.whyLine, needle: needle)
        }
    }

    /// Items grouped in pane order.
    static func grouped(_ items: [PluginItem]) -> [(kind: PluginKind, items: [PluginItem])] {
        PluginKind.allCases.compactMap { kind in
            let rows = items.filter { $0.kind == kind }
            if rows.isEmpty { return nil }
            return (kind, rows)
        }
    }

    /// `CFBundleIdentifier` from a bundle's Info.plist.
    static func bundleIdentifier(at url: URL) -> String? {
        let candidates = [
            url.appendingPathComponent("Contents/Info.plist"),
            url.appendingPathComponent("Info.plist"),
        ]
        for plist in candidates {
            if let data = try? Data(contentsOf: plist),
               let object = try? PropertyListSerialization.propertyList(from: data, format: nil),
               let dict = object as? [String: Any],
               let id = dict["CFBundleIdentifier"] as? String
            {
                let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        }
        return nil
    }

    /// One child of a plugin folder, or nil when we cannot name it.
    static func match(
        node: FileNode,
        kind: PluginKind,
        installedIDs: Set<String>,
        size: Int64,
        launchLabel: (URL) -> String?,
        bundleIDAt: (URL) -> String?
    ) -> PluginItem? {
        let identifier: String
        switch kind {
        case .launchAgent:
            if let label = launchLabel(node.url), LeftoverCatalog.looksLikeBundleID(label) {
                identifier = label
            } else {
                let base = node.url.deletingPathExtension().lastPathComponent
                guard LeftoverCatalog.looksLikeBundleID(base) else { return nil }
                identifier = base
            }
        case .quickLook, .preferencePane, .service, .internetPlugin:
            if let id = bundleIDAt(node.url), LeftoverCatalog.looksLikeBundleID(id) {
                identifier = id
            } else {
                let base = node.url.deletingPathExtension().lastPathComponent
                guard LeftoverCatalog.looksLikeBundleID(base) else { return nil }
                identifier = base
            }
        }
        if LeftoverCatalog.isAppleBundleID(identifier) { return nil }
        return PluginItem(
            url: node.url,
            size: size,
            kind: kind,
            identifier: identifier,
            appIsInstalled: installedIDs.contains(identifier)
        )
    }
}
