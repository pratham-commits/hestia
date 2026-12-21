// Leftovers of apps that are gone. Strict bundle ID and known paths only.
// The same matcher also lists leftovers of an app the user is removing.
// Swift note: a hit must justify itself in one reason string. Substring
// guesses and display-name folders are not leftovers.

internal import Foundation

/// How a leftover path earned its row.
enum LeftoverRule: String, Sendable, Hashable {
    /// The file or folder name is the bundle ID (plus `.plist` / `.log` / `.savedState`).
    case bundleIDEqualsName
    /// `Preferences/ByHost/<bundleID>.<UUID>.plist`.
    case byHostFile
    /// `TEAMID.<bundleID>` container name.
    case teamPrefixedContainer
    /// LaunchAgent or LaunchDaemon `Label` is the bundle ID, and the file name is not.
    case launchAgentLabel
    /// `Library/Receipts/<bundleID>.pkg` of a gone app.
    case installerPackage
    /// `/var/db/receipts/<bundleID>.plist` of a gone app.
    case packageReceipt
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

    /// Preview line: which rule fired, the matched ID, and that the app is gone.
    var whyLine: String {
        whyLine(appStillInstalled: false)
    }

    /// Preview line when this leftover is offered with an app that is still on disk.
    var uninstallWhyLine: String {
        whyLine(appStillInstalled: true)
    }

    /// Which rule fired, the matched ID, and whether the app is still installed.
    ///
    /// - Parameter appStillInstalled: True on the Applications Trash preview.
    ///   False on the Leftovers job, after the `.app` is already gone.
    func whyLine(appStillInstalled: Bool) -> String {
        let tail = appStillInstalled ? "leftover of this app" : "app not installed"
        switch rule {
        case .bundleIDEqualsName:
            return "Name equals bundle ID \(bundleID) · \(tail)"
        case .byHostFile:
            return "ByHost file for \(bundleID) · \(tail)"
        case .teamPrefixedContainer:
            return "Team-prefixed container for \(bundleID) · \(tail)"
        case .launchAgentLabel:
            return "LaunchAgent Label is \(bundleID) · \(tail)"
        case .installerPackage:
            return "Installer package for \(bundleID) · \(tail)"
        case .packageReceipt:
            return "Installer receipt for \(bundleID) · \(tail)"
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
    /// `~/Library/Cookies/<bundleID>.binarycookies`.
    case cookies
    /// `Internet Plug-Ins/<bundleID>.plugin`.
    case internetPlugins
    /// `PreferencePanes/<bundleID>.prefPane`.
    case preferencePanes
    /// `Services/<bundleID>.service`.
    case services
    /// `ColorPickers/<bundleID>.colorPicker`.
    case colorPickers
    /// `Screen Savers/<bundleID>.saver`.
    case screenSavers
    /// `Library/Receipts/<bundleID>.pkg`.
    case receipts
    /// `/var/db/receipts/<bundleID>.plist`.
    case packageReceipts
}

/// Collects leftovers from known Library folders using the scan tree.
enum LeftoverCatalog {
    /// Known leftover parents under the user domain, `/Library`, and the trash lab.
    /// `/Library/LaunchDaemons` and `/Library/PrivilegedHelperTools` stay out.
    /// v1 does not offer those system paths for Trash.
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
            folder(labLibrary, "Containers", .containers),
            folder(userLibrary, "Group Containers", .groupContainers),
            folder(labLibrary, "Group Containers", .groupContainers),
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
            folder(labLibrary, "Preferences/ByHost", .preferencesByHost),
            folder(userLibrary, "Logs", .logs),
            folder(systemLibrary, "Logs", .logs),
            folder(labLibrary, "Logs", .logs),
            folder(userLibrary, "Saved Application State", .savedState),
            folder(systemLibrary, "Saved Application State", .savedState),
            folder(labLibrary, "Saved Application State", .savedState),
            folder(userLibrary, "Application Scripts", .applicationScripts),
            folder(systemLibrary, "Application Scripts", .applicationScripts),
            folder(labLibrary, "Application Scripts", .applicationScripts),
            folder(userLibrary, "LaunchAgents", .launchAgents),
            folder(systemLibrary, "LaunchAgents", .launchAgents),
            folder(labLibrary, "LaunchAgents", .launchAgents),
            folder(labLibrary, "LaunchDaemons", .launchAgents),
            folder(userLibrary, "HTTPStorages", .httpStorages),
            folder(labLibrary, "HTTPStorages", .httpStorages),
            folder(userLibrary, "WebKit", .webKit),
            folder(labLibrary, "WebKit", .webKit),
            folder(labLibrary, "PrivilegedHelperTools", .privilegedHelpers),
            folder(userLibrary, "Cookies", .cookies),
            folder(labLibrary, "Cookies", .cookies),
            folder(userLibrary, "Internet Plug-Ins", .internetPlugins),
            folder(systemLibrary, "Internet Plug-Ins", .internetPlugins),
            folder(labLibrary, "Internet Plug-Ins", .internetPlugins),
            folder(userLibrary, "PreferencePanes", .preferencePanes),
            folder(systemLibrary, "PreferencePanes", .preferencePanes),
            folder(labLibrary, "PreferencePanes", .preferencePanes),
            folder(userLibrary, "Services", .services),
            folder(systemLibrary, "Services", .services),
            folder(labLibrary, "Services", .services),
            folder(userLibrary, "ColorPickers", .colorPickers),
            folder(systemLibrary, "ColorPickers", .colorPickers),
            folder(labLibrary, "ColorPickers", .colorPickers),
            folder(userLibrary, "Screen Savers", .screenSavers),
            folder(systemLibrary, "Screen Savers", .screenSavers),
            folder(labLibrary, "Screen Savers", .screenSavers),
            folder(userLibrary, "Receipts", .receipts),
            folder(systemLibrary, "Receipts", .receipts),
            folder(labLibrary, "Receipts", .receipts),
            (
                URL(fileURLWithPath: "/var/db/receipts", isDirectory: true),
                .packageReceipts
            ),
            (
                lab.appendingPathComponent("var/db/receipts", isDirectory: true),
                .packageReceipts
            ),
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
        return ranked(byID.keys.map { id in
            LeftoverGroup(
                bundleID: id,
                hits: (byID[id] ?? []).sorted { $0.size > $1.size }
            )
        })
    }

    /// Leftover paths that belong to `bundleID` of an app that is still installed.
    ///
    /// Same strict rules as `groups`: exact reverse-DNS bundle ID, or a known
    /// path for that ID (ByHost, team prefix, LaunchAgent Label, and so on).
    /// Display-name folders stay unmatched. The Leftovers job still hides
    /// these rows while the `.app` is on disk.
    ///
    /// - Parameters:
    ///   - bundleID: `CFBundleIdentifier` of the app being removed.
    ///   - childrenOf: Immediate children of a known leftover folder.
    ///   - sizeOf: On-disk size for a child URL.
    ///   - launchLabel: `Label` from a LaunchAgent plist. Tests inject a fake.
    ///   - home: Current user's home. Tests pass a fake home.
    ///   - lab: Throwaway leftover roots. Tests pass a temp folder.
    static func hits(
        matchingBundleID bundleID: String,
        childrenOf: (URL) -> [FileNode],
        sizeOf: (URL) -> Int64 = { _ in 0 },
        launchLabel: (URL) -> String? = { url in
            launchAgentLabel(at: url)
        },
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> [LeftoverHit] {
        // Apple IDs and names that are not reverse-DNS never leftover-match,
        // even while the app is still installed.
        guard looksLikeBundleID(bundleID), !isAppleBundleID(bundleID) else {
            return []
        }
        var hits: [LeftoverHit] = []
        var seen: Set<String> = []
        for root in searchRoots(home: home, lab: lab) {
            for child in childrenOf(root.url) {
                // Empty installedIDs: the app is still on disk, but we *want*
                // its leftovers on the uninstall preview. Filter to this ID.
                guard let hit = match(
                    node: child,
                    kind: root.kind,
                    installedIDs: [],
                    size: sizeOf(child.url) > 0 ? sizeOf(child.url) : child.size,
                    launchLabel: launchLabel,
                    home: home
                ) else { continue }
                guard hit.bundleID == bundleID else { continue }
                let path = ApplicationCatalog.normalizedPath(hit.url)
                if seen.contains(path) { continue }
                seen.insert(path)
                hits.append(hit)
            }
        }
        return hits.sorted { $0.size > $1.size }
    }

    /// Immediate children of `url` from disk. Missing or unreadable folders
    /// are empty. Used when the uninstall preview cannot wait for the map
    /// to list Library folders.
    static func childrenOnDisk(of url: URL) -> [FileNode] {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
            return []
        }
        let urls: [URL]
        do {
            urls = try fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [
                    .isDirectoryKey, .fileSizeKey, .totalFileAllocatedSizeKey,
                ],
                options: []
            )
        } catch {
            return []
        }
        return urls.map { child in
            let values = try? child.resourceValues(forKeys: [
                .isDirectoryKey, .fileSizeKey, .totalFileAllocatedSizeKey,
            ])
            let isDirectory = values?.isDirectory == true
            let size = Int64(values?.totalFileAllocatedSize ?? values?.fileSize ?? 0)
            return FileNode.jobItem(
                url: child,
                size: size,
                kind: isDirectory ? .folder : .file
            )
        }
    }

    /// Groups whose bundle ID or title fuzzy-matches `query`, or whose path
    /// or why-line contains it. Discovery (`match`) stays exact reverse-DNS.
    static func matching(_ groups: [LeftoverGroup], query: String) -> [LeftoverGroup] {
        let needle = QueryMatch.needle(from: query)
        if needle.isEmpty { return ranked(groups) }
        return ranked(groups.compactMap { group in
            if QueryMatch.fuzzy(group.bundleID, needle: needle)
                || QueryMatch.fuzzy(group.title, needle: needle) {
                return group
            }
            let hits = group.hits.filter {
                QueryMatch.fuzzy($0.url.lastPathComponent, needle: needle)
                    || QueryMatch.contains($0.url.path, needle: needle)
                    || QueryMatch.fuzzy($0.whyLine, needle: needle)
            }
            if hits.isEmpty { return nil }
            return LeftoverGroup(bundleID: group.bundleID, hits: hits)
        })
    }

    /// Largest leftover group first, then bundle ID.
    static func ranked(_ groups: [LeftoverGroup]) -> [LeftoverGroup] {
        groups.sorted { lhs, rhs in
            if lhs.size != rhs.size { return lhs.size > rhs.size }
            return lhs.bundleID < rhs.bundleID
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
        if name.hasPrefix(".") { return nil }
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
                let rule: LeftoverRule = fromName == id ? .bundleIDEqualsName : .launchAgentLabel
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
                return LeftoverHit(
                    url: node.url,
                    size: size,
                    bundleID: id,
                    rule: .teamPrefixedContainer
                )
            }
            return hit(
                fromFileName: name,
                suffixes: [],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .cookies:
            return hit(
                fromFileName: name,
                suffixes: [".binarycookies"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .internetPlugins:
            return hit(
                fromFileName: name,
                suffixes: [".plugin", ".webplugin"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .preferencePanes:
            return hit(
                fromFileName: name,
                suffixes: [".prefPane"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .services:
            return hit(
                fromFileName: name,
                suffixes: [".service"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .colorPickers:
            return hit(
                fromFileName: name,
                suffixes: [".colorPicker"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .screenSavers:
            return hit(
                fromFileName: name,
                suffixes: [".saver"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .bundleIDEqualsName
            )
        case .receipts:
            return hit(
                fromFileName: name,
                suffixes: [".pkg"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .installerPackage
            )
        case .packageReceipts:
            return hit(
                fromFileName: name,
                suffixes: [".plist", ".bom"],
                url: node.url,
                size: size,
                installedIDs: installedIDs,
                rule: .packageReceipt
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

    /// Whether `name` is a reverse-DNS bundle ID, not a file or display name.
    static func looksLikeBundleID(_ name: String) -> Bool {
        let parts = name.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        if parts.contains(where: \.isEmpty) { return false }
        guard parts.count >= 2, parts.count <= 12 else { return false }
        if parts.allSatisfy({ $0.allSatisfy(\.isNumber) }) { return false }
        for part in parts {
            if !isValidBundlePart(part) { return false }
        }
        let last = parts[parts.count - 1].lowercased()
        if parts.count == 2 {
            if fileExtensions.contains(last) { return false }
            return twoPartTLDs.contains(last)
        }
        if trailingFileExtensions.contains(last) { return false }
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
        return LeftoverHit(url: url, size: size, bundleID: accepted, rule: .byHostFile)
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
        if isHomebrewServiceID(id) { return nil }
        if belongsToInstalledApp(id, installedIDs: installedIDs) { return nil }
        return id
    }

    /// Homebrew service labels (`homebrew.mxcl.nginx`), not leftover apps.
    private static func isHomebrewServiceID(_ id: String) -> Bool {
        id.lowercased().hasPrefix("homebrew.")
    }

    /// Drops a leading `group.` used by Group Containers.
    private static func strippingGroupPrefix(_ raw: String) -> String {
        let prefix = "group."
        if raw.lowercased().hasPrefix(prefix) {
            return String(raw.dropFirst(prefix.count))
        }
        return raw
    }

    /// True when `id` is an installed app, a suffix of one (`….shared`), or a
    /// helper/agent of the same vendor as an installed app.
    private static func belongsToInstalledApp(_ id: String, installedIDs: Set<String>) -> Bool {
        if installedIDs.contains(id) { return true }
        for installed in installedIDs {
            if id.hasPrefix(installed + ".") { return true }
            if installed.hasPrefix(id + ".") { return true }
        }
        return isInstalledCompanion(id, installedIDs: installedIDs)
    }

    /// `com.docker.helper` while `com.docker.docker` is installed.
    private static func isInstalledCompanion(_ id: String, installedIDs: Set<String>) -> Bool {
        let parts = id.split(separator: ".").map(String.init)
        guard parts.count >= 3 else { return false }
        let last = parts[parts.count - 1].lowercased()
        guard installedCompanionSuffixes.contains(last) else { return false }
        let vendor = parts[0] + "." + parts[1]
        for installed in installedIDs {
            let installedParts = installed.split(separator: ".").map(String.init)
            guard installedParts.count >= 2 else { continue }
            if installedParts[0] + "." + installedParts[1] == vendor {
                return true
            }
        }
        return false
    }

    /// One reverse-DNS label: letters, digits, internal hyphens.
    private static func isValidBundlePart(_ part: String) -> Bool {
        if part.count > 63 { return false }
        guard let first = part.first, let last = part.last else { return false }
        if first == "-" || last == "-" { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-"))
        return part.unicodeScalars.allSatisfy { allowed.contains($0) }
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
        "json", "xml", "txt", "log", "plist", "db", "sqlite", "sqlite3",
        "html", "htm", "css", "js", "ts", "md", "csv", "yaml", "yml",
        "wav", "mp3", "icns", "tiff", "tif", "heic", "webp", "mkv",
        "dat", "bak", "tmp", "lock", "ini", "cfg", "conf", "toml",
    ]

    /// Last segments that are files even on a three-or-more-part name.
    ///
    /// `app`, `bundle`, and `plugin` stay allowed (`com.foo.app`).
    private static let trailingFileExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "pdf", "zip", "dmg", "pkg",
        "mov", "mp4", "pages", "numbers", "key", "docx", "xlsx", "pptx",
        "json", "xml", "txt", "log", "plist", "db", "sqlite", "sqlite3",
        "html", "htm", "css", "js", "ts", "md", "csv", "yaml", "yml",
        "wav", "mp3", "icns", "tiff", "tif", "heic", "webp", "mkv",
        "dat", "bak", "tmp", "lock", "ini", "cfg", "conf", "toml",
        "rtf", "tsv", "strings", "crash", "ips", "download", "part",
        "map", "wasm", "xib", "nib", "storyboard", "car", "network",
        "binarycookies", "savedstate", "swift", "py", "rb", "sh",
        "java", "kt", "go", "rs", "fish", "bash", "zsh",
    ]

    /// Second labels allowed on a two-part ID (`notion.id`). Not `foo.helper`.
    private static let twoPartTLDs: Set<String> = [
        "com", "org", "net", "edu", "gov", "mil", "int",
        "io", "me", "co", "id", "ai", "dev", "so", "to", "cc", "tv",
        "fm", "gg", "sh", "us", "uk", "de", "in", "is", "la", "ly",
        "vc", "ws", "info", "xyz", "biz", "pro", "name", "cloud", "tech",
    ]

    /// Last labels that mean a helper of an installed vendor, not a gone app.
    private static let installedCompanionSuffixes: Set<String> = [
        "helper", "agent", "daemon", "launcher", "service", "gpu",
        "renderer", "plugin", "loginhelper", "updater", "uninstaller",
        "crashreporter", "webcontent", "xpc", "device", "privilegedhelper",
    ]
}
