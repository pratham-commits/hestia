// Leftovers of apps that are gone. Strict bundle ID and known paths only.
// Swift note: a hit must justify itself in one reason string. Substring
// guesses and display-name folders are not leftovers.

internal import Foundation

/// How a leftover path earned its row.
enum LeftoverRule: String, Sendable, Hashable {
    /// The file or folder name is the bundle ID (plus `.plist` / `.log` / `.savedState`).
    case bundleIDEqualsName
    /// The path sits on a known prefix for that bundle ID (ByHost, Label).
    case knownPath
}

/// One path that matched a gone app's bundle ID.
struct LeftoverHit: Identifiable, Hashable, Sendable {
    /// Path identity.
    var id: URL { url }
    /// Matched file or folder.
    var url: URL
    /// On-disk size when known.
    var size: Int64
    /// Bundle ID this path belongs to.
    var bundleID: String
    /// Which strict rule fired.
    var rule: LeftoverRule

    /// Preview line: the rule, and that the app is not installed.
    var whyLine: String {
        switch rule {
        case .bundleIDEqualsName:
            return "bundle ID equals this folder or file name · app not installed"
        case .knownPath:
            return "known path for this bundle ID · app not installed"
        }
    }
}

/// Leftover paths grouped by the gone app's bundle ID.
struct LeftoverGroup: Identifiable, Hashable, Sendable {
    /// Bundle ID identity.
    var id: String { bundleID }
    /// Bundle ID that is not in the installed-app list.
    var bundleID: String
    /// Hits for this ID, largest first.
    var hits: [LeftoverHit]

    /// Sum of hit sizes.
    var size: Int64 { hits.reduce(0) { $0 + $1.size } }

    /// Short label from the last bundle-ID segment.
    var title: String {
        bundleID.split(separator: ".").last.map(String.init) ?? bundleID
    }
}

/// Kind of known leftover folder. Immediate children are the only candidates.
enum LeftoverFolderKind: Sendable {
    case containers
    case groupContainers
    case applicationSupport
    case caches
    case preferences
    case preferencesByHost
    case logs
    case savedState
    case applicationScripts
    case launchAgents
    case httpStorages
    case webKit
    case privilegedHelpers
}

/// Collects leftovers from known Library folders using the scan tree.
enum LeftoverCatalog {
    /// Known leftover parents under the user domain, `/Library`, and the trash lab.
    ///
    /// The lab copy exists so live tests can Move to Trash without touching
    /// the real `~/Library`.
    static func searchRoots(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> [(url: URL, kind: LeftoverFolderKind)] {
        let userLibrary = home.appendingPathComponent("Library", isDirectory: true)
        let systemLibrary = URL(fileURLWithPath: "/Library", isDirectory: true)
        let labLibrary = lab.appendingPathComponent("Library", isDirectory: true)
        func folder(_ root: URL, _ name: String, _ kind: LeftoverFolderKind) -> (URL, LeftoverFolderKind) {
            (root.appendingPathComponent(name, isDirectory: true), kind)
        }
        return [
            folder(userLibrary, "Containers", .containers),
            folder(userLibrary, "Group Containers", .groupContainers),
            folder(userLibrary, "Application Support", .applicationSupport),
            folder(systemLibrary, "Application Support", .applicationSupport),
            folder(labLibrary, "Application Support", .applicationSupport),
            folder(userLibrary, "Caches", .caches),
            folder(systemLibrary, "Caches", .caches),
            folder(labLibrary, "Caches", .caches),
            folder(userLibrary, "Preferences", .preferences),
            folder(systemLibrary, "Preferences", .preferences),
            folder(labLibrary, "Preferences", .preferences),
            folder(userLibrary, "Preferences/ByHost", .preferencesByHost),
            folder(userLibrary, "Logs", .logs),
            folder(systemLibrary, "Logs", .logs),
            folder(labLibrary, "Logs", .logs),
            folder(userLibrary, "Saved Application State", .savedState),
            folder(userLibrary, "Application Scripts", .applicationScripts),
            folder(systemLibrary, "Application Scripts", .applicationScripts),
            folder(userLibrary, "LaunchAgents", .launchAgents),
            folder(systemLibrary, "LaunchAgents", .launchAgents),
            folder(systemLibrary, "LaunchDaemons", .launchAgents),
            folder(labLibrary, "LaunchAgents", .launchAgents),
            folder(userLibrary, "HTTPStorages", .httpStorages),
            folder(userLibrary, "WebKit", .webKit),
            folder(systemLibrary, "PrivilegedHelperTools", .privilegedHelpers),
        ]
    }

    /// Folders whose children this job must not cap at 80.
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

    /// Groups of leftover hits, largest first.
    ///
    /// - Parameters:
    ///   - childrenOf: Immediate scan-tree children of a known folder.
    ///   - installedIDs: Bundle IDs of apps still on this Mac.
    ///   - sizeOf: On-disk size for a child URL.
    ///   - launchLabel: `Label` from a LaunchAgent plist. Tests inject a fake.
    ///   - home: Current user's home. Tests pass a fake home.
    ///   - lab: Throwaway leftover roots. Tests pass a temp folder.
    static func groups(
        childrenOf: (URL) -> [FileNode],
        installedIDs: Set<String>,
        sizeOf: (URL) -> Int64 = { _ in 0 },
        launchLabel: (URL) -> String? = { url in
            launchAgentLabel(at: url)
        },
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> [LeftoverGroup] {
        var hits: [LeftoverHit] = []
        for root in searchRoots(home: home, lab: lab) {
            for child in childrenOf(root.url) {
                if let hit = match(
                    node: child,
                    kind: root.kind,
                    installedIDs: installedIDs,
                    size: sizeOf(child.url) > 0 ? sizeOf(child.url) : child.size,
                    launchLabel: launchLabel,
                    home: home
                ) {
                    hits.append(hit)
                }
            }
        }
        var byID: [String: [LeftoverHit]] = [:]
        for hit in hits {
            byID[hit.bundleID, default: []].append(hit)
        }
        return byID.keys.sorted().map { id in
            LeftoverGroup(
                bundleID: id,
                hits: (byID[id] ?? []).sorted { $0.size > $1.size }
            )
        }
        .sorted { lhs, rhs in
            if lhs.size != rhs.size { return lhs.size > rhs.size }
            return lhs.bundleID < rhs.bundleID
        }
    }

    /// Groups whose bundle ID, title, path, or why-line contains `query`.
    static func matching(_ groups: [LeftoverGroup], query: String) -> [LeftoverGroup] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if needle.isEmpty { return groups }
        return groups.compactMap { group in
            if group.bundleID.localizedCaseInsensitiveContains(needle)
                || group.title.localizedCaseInsensitiveContains(needle) {
                return group
            }
            let hits = group.hits.filter {
                $0.url.path.localizedCaseInsensitiveContains(needle)
                    || $0.whyLine.localizedCaseInsensitiveContains(needle)
            }
            if hits.isEmpty { return nil }
            return LeftoverGroup(bundleID: group.bundleID, hits: hits)
        }
    }

    /// One child of a known folder, or nil when it is not a leftover.
    static func match(
        node: FileNode,
        kind: LeftoverFolderKind,
        installedIDs: Set<String>,
        size: Int64,
        launchLabel: (URL) -> String?,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> LeftoverHit? {
        if node.isRollup { return nil }
        if ProtectedPaths.isProtected(node.url, home: home) { return nil }
        let name = node.name
        switch kind {
        case .preferences:
            return hit(
                fromFileName: name,
                suffixes: [".plist"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .preferencesByHost:
            return byHostHit(name: name, url: node.url, size: size, installedIDs: installedIDs)
        case .savedState:
            return hit(
                fromFileName: name,
                suffixes: [".savedState"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .logs:
            return hit(
                fromFileName: name,
                suffixes: [".log", ".plist"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .launchAgents:
            if let label = launchLabel(node.url),
               let id = acceptedID(label, installedIDs: installedIDs) {
                let fromName = strippedName(name, suffixes: [".plist"])
                let rule: LeftoverRule = fromName == id ? .bundleIDEqualsName : .knownPath
                return LeftoverHit(url: node.url, size: size, bundleID: id, rule: rule)
            }
            return hit(
                fromFileName: name,
                suffixes: [".plist"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .privilegedHelpers:
            return hit(
                fromFileName: name,
                suffixes: [],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .applicationSupport:
            // Display-name folders (discord, Adobe, Chrome) stay unmatched.
            return hit(
                fromFileName: name,
                suffixes: [],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .containers, .groupContainers, .caches, .applicationScripts, .httpStorages, .webKit:
            if let team = teamPrefixedID(name) {
                guard let id = acceptedID(team, installedIDs: installedIDs) else { return nil }
                return LeftoverHit(url: node.url, size: size, bundleID: id, rule: .knownPath)
            }
            return hit(
                fromFileName: name,
                suffixes: [],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        }
    }

    /// `Label` from a LaunchAgent or LaunchDaemon plist.
    static func launchAgentLabel(at url: URL) -> String? {
        guard url.pathExtension.caseInsensitiveCompare("plist") == .orderedSame else {
            return nil
        }
        guard let data = try? Data(contentsOf: url),
              let object = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let dict = object as? [String: Any],
              let label = dict["Label"] as? String
        else {
            return nil
        }
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Whether `name` is a reverse-DNS bundle ID, not a file extension pair.
    static func looksLikeBundleID(_ name: String) -> Bool {
        let parts = name.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        if parts.contains(where: \.isEmpty) { return false }
        guard parts.count >= 2 else { return false }
        if parts.allSatisfy({ $0.allSatisfy(\.isNumber) }) { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-"))
        for part in parts {
            if part.unicodeScalars.contains(where: { !allowed.contains($0) }) { return false }
        }
        if parts.count == 2, Self.fileExtensions.contains(parts[1].lowercased()) {
            return false
        }
        return true
    }

    /// True for Apple system IDs we never leftover-match.
    static func isAppleBundleID(_ id: String) -> Bool {
        let lower = id.lowercased()
        if lower == "com.apple" || lower.hasPrefix("com.apple.") { return true }
        if lower.contains(".com.apple.") { return true }
        if lower.hasPrefix("group.com.apple.") { return true }
        if lower.hasPrefix("groups.com.apple.") { return true }
        return false
    }

    /// Bundle ID after stripping a known suffix, if it is an unused non-Apple ID.
    private static func hit(
        fromFileName name: String,
        suffixes: [String],
        url: URL,
        size: Int64,
        installedIDs: Set<String>,
        rule: LeftoverRule
    ) -> LeftoverHit? {
        let base = strippedName(name, suffixes: suffixes)
        guard let id = acceptedID(base, installedIDs: installedIDs) else { return nil }
        return LeftoverHit(url: url, size: size, bundleID: id, rule: rule)
    }

    /// `com.foo.bar.<UUID>.plist` under Preferences/ByHost.
    private static func byHostHit(
        name: String,
        url: URL,
        size: Int64,
        installedIDs: Set<String>
    ) -> LeftoverHit? {
        let base = strippedName(name, suffixes: [".plist"])
        let parts = base.split(separator: ".").map(String.init)
        guard parts.count >= 4 else { return nil }
        let uuid = parts[parts.count - 1]
        guard isUUID(uuid) else { return nil }
        let id = parts.dropLast().joined(separator: ".")
        guard let accepted = acceptedID(id, installedIDs: installedIDs) else { return nil }
        return LeftoverHit(url: url, size: size, bundleID: accepted, rule: .knownPath)
    }

    /// `TEAMID.com.foo.bar` Group Container names.
    private static func teamPrefixedID(_ name: String) -> String? {
        let parts = name.split(separator: ".", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        let team = parts[0]
        guard team.count == 10, team.allSatisfy({ $0.isLetter || $0.isNumber }) else {
            return nil
        }
        return parts[1]
    }

    /// Bundle ID that is leftover-eligible.
    private static func acceptedID(_ raw: String, installedIDs: Set<String>) -> String? {
        let id = strippingGroupPrefix(raw)
        guard looksLikeBundleID(id) else { return nil }
        if isAppleBundleID(id) || isAppleBundleID(raw) { return nil }
        if belongsToInstalledApp(id, installedIDs: installedIDs) { return nil }
        return id
    }

    /// Drops a leading `group.` used by Group Containers.
    private static func strippingGroupPrefix(_ raw: String) -> String {
        let prefix = "group."
        if raw.lowercased().hasPrefix(prefix) {
            return String(raw.dropFirst(prefix.count))
        }
        return raw
    }

    /// True when `id` is an installed app, or a suffix of one (`….shared`).
    private static func belongsToInstalledApp(_ id: String, installedIDs: Set<String>) -> Bool {
        if installedIDs.contains(id) { return true }
        for installed in installedIDs {
            if id.hasPrefix(installed + ".") { return true }
            if installed.hasPrefix(id + ".") { return true }
        }
        return false
    }

    /// Drops the first matching suffix, case-insensitive.
    private static func strippedName(_ name: String, suffixes: [String]) -> String {
        for suffix in suffixes {
            if name.lowercased().hasSuffix(suffix.lowercased()) {
                return String(name.dropLast(suffix.count))
            }
        }
        return name
    }

    private static func isUUID(_ value: String) -> Bool {
        let parts = value.split(separator: "-")
        let lengths = [8, 4, 4, 4, 12]
        guard parts.count == 5 else { return false }
        return zip(parts, lengths).allSatisfy { part, count in
            part.count == count && part.allSatisfy { $0.isHexDigit }
        }
    }

    /// Last segments that mean "this is a file", not a two-part bundle ID.
    private static let fileExtensions: Set<String> = [
        "app", "png", "jpg", "jpeg", "gif", "pdf", "zip", "dmg", "pkg",
        "mov", "mp4", "pages", "numbers", "key", "docx", "xlsx", "pptx",
        "dylib", "so", "bundle", "plugin", "mdimporter",
    ]
}
