// Plugins, LaunchAgents, login items, and system extensions we can name.
// Swift note: v1 lists and Trashes the file. It does not unload or disable them.

internal import Foundation

/// Kind of user-domain plugin folder.
enum PluginKind: String, CaseIterable, Sendable, Hashable {
    case launchAgent
    case quickLook
    case preferencePane
    case service
    case internetPlugin
    case loginItem
    case systemExtension

    /// List heading.
    var title: String {
        switch self {
        case .launchAgent: return "LaunchAgents"
        case .quickLook: return "Quick Look"
        case .preferencePane: return "Preference panes"
        case .service: return "Services"
        case .internetPlugin: return "Internet Plug-Ins"
        case .loginItem: return "Login items"
        case .systemExtension: return "System extensions"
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
        case .loginItem:
            return "Login item · \(installed)"
        case .systemExtension:
            return "System extension · \(installed)"
        }
    }
}

/// Collects user-domain plugins we can name. Skips Apple IDs.
enum PluginCatalog {
    /// Folders this job reads. `/Library/LaunchDaemons` stays out so v1 never
    /// offers to unload a system daemon. Login items and system extensions are
    /// listed; they are not unloaded. The trash lab copy is for live tests
    /// that must not touch the real `~/Library`.
    static func searchRoots(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> [(url: URL, kind: PluginKind)] {
        let library = home.appendingPathComponent("Library", isDirectory: true)
        let labLibrary = lab.appendingPathComponent("Library", isDirectory: true)
        let systemLibrary = URL(fileURLWithPath: "/Library", isDirectory: true)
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
            folder(library, "LoginItems", .loginItem),
            folder(systemLibrary, "LoginItems", .loginItem),
            folder(labLibrary, "LoginItems", .loginItem),
            folder(library, "SystemExtensions", .systemExtension),
            folder(systemLibrary, "SystemExtensions", .systemExtension),
            folder(labLibrary, "SystemExtensions", .systemExtension),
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
                    size: measuredSize(of: child, sizeOf: sizeOf),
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

    /// Scan-tree size, or a walk of the bundle when that size is still zero.
    private static func measuredSize(of node: FileNode, sizeOf: (URL) -> Int64) -> Int64 {
        let listed = sizeOf(node.url) > 0 ? sizeOf(node.url) : node.size
        if listed > 0 { return listed }
        return bundleTreeSize(at: node.url)
    }

    /// Allocated size of `url`, including contents of `.app` / `.systemextension`.
    private static func bundleTreeSize(at url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .fileSizeKey,
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }
        if values.isSymbolicLink == true { return 0 }
        var total = Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? values.fileSize ?? 0)
        guard values.isDirectory == true else { return total }
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: []
        ) else {
            return total
        }
        while let child = enumerator.nextObject() as? URL {
            guard let childValues = try? child.resourceValues(forKeys: keys) else { continue }
            if childValues.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            total += Int64(
                childValues.totalFileAllocatedSize
                    ?? childValues.fileAllocatedSize
                    ?? childValues.fileSize
                    ?? 0
            )
        }
        return total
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
        case .quickLook, .preferencePane, .service, .internetPlugin, .loginItem, .systemExtension:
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
