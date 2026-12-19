// Named developer caches and project folders. Not a System Data blob.
// Swift note: each row is a known name or a known path. Docker prune is
// a command on DeletionService, not a row in this list.

internal import Foundation

/// How a developer-junk row earned its place.
enum DeveloperJunkRule: String, Sendable, Hashable {
    /// Folder name is on the curated list (`node_modules`, `.venv`, …).
    case namedFolder
    /// Exact known cache path (DerivedData, pip, npm, …).
    case knownPath
}

/// One developer folder that can move to Trash.
struct DeveloperJunkHit: Identifiable, Hashable, Sendable {
    /// Path identity.
    var id: URL { url }
    /// Folder on disk.
    var url: URL
    /// On-disk size when known.
    var size: Int64
    /// Group heading in the list.
    var group: DeveloperJunkGroup
    /// Which rule fired.
    var rule: DeveloperJunkRule

    /// Short row title.
    var title: String {
        switch rule {
        case .knownPath:
            return group.knownTitle(for: url)
        case .namedFolder:
            let parent = url.deletingLastPathComponent().lastPathComponent
            if parent.isEmpty || parent == "/" {
                return url.lastPathComponent
            }
            return "\(url.lastPathComponent) · \(parent)"
        }
    }

    /// Preview line on the Trash sheet.
    var whyLine: String {
        switch rule {
        case .namedFolder:
            return "named developer folder"
        case .knownPath:
            return "known developer cache path"
        }
    }
}

/// Section heading on the Developer junk pane.
enum DeveloperJunkGroup: String, CaseIterable, Sendable, Hashable {
    case xcode
    case javascriptPython
    case other

    /// List heading.
    var title: String {
        switch self {
        case .xcode: return "Xcode"
        case .javascriptPython: return "JavaScript and Python"
        case .other: return "Other tool caches"
        }
    }

    /// Label for a known path under this group.
    func knownTitle(for url: URL) -> String {
        let name = url.lastPathComponent
        switch (self, name) {
        case (.xcode, "DerivedData"): return "DerivedData"
        case (.xcode, "Devices"): return "iOS Simulators"
        case (.xcode, "Archives"): return "Archives"
        case (.javascriptPython, ".npm"): return "npm cache"
        case (.javascriptPython, "pip"): return "pip cache"
        case (.other, "registry"): return "Cargo registry"
        case (.other, "caches") where url.path.contains(".gradle"): return "Gradle caches"
        case (.other, "CocoaPods"): return "CocoaPods cache"
        case (.other, ".colima"), (.other, "default"): return "Colima disk"
        default: return name
        }
    }
}

/// Curated names and known paths for developer caches.
enum DeveloperJunkCatalog {
    /// Folder names that count as junk wherever they sit (except protected paths).
    static let junkFolderNames: Set<String> = [
        "node_modules",
        ".venv",
        "venv",
        "DerivedData",
        "CoreSimulator",
        ".build",
        ".next",
        ".tox",
        "__pycache__",
        ".parcel-cache",
        ".turbo",
    ]

    /// How deep the lab / prods walk may go.
    static let maxDepth = 6
    /// Cap on folders listed so this job cannot become a second full scan.
    static let maxFolders = 180

    /// Exact cache folders that are junk even when the name is generic.
    static func knownPaths(
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [(url: URL, group: DeveloperJunkGroup)] {
        let library = home.appendingPathComponent("Library", isDirectory: true)
        let developer = library.appendingPathComponent("Developer", isDirectory: true)
        let xcode = developer.appendingPathComponent("Xcode", isDirectory: true)
        return [
            (xcode.appendingPathComponent("DerivedData", isDirectory: true), .xcode),
            (
                developer.appendingPathComponent("CoreSimulator/Devices", isDirectory: true),
                .xcode
            ),
            (xcode.appendingPathComponent("Archives", isDirectory: true), .xcode),
            (
                library.appendingPathComponent("Caches/pip", isDirectory: true),
                .javascriptPython
            ),
            (
                library.appendingPathComponent("Caches/CocoaPods", isDirectory: true),
                .other
            ),
            (home.appendingPathComponent(".npm", isDirectory: true), .javascriptPython),
            (
                home.appendingPathComponent(".cargo/registry", isDirectory: true),
                .other
            ),
            (
                home.appendingPathComponent(".gradle/caches", isDirectory: true),
                .other
            ),
            (home.appendingPathComponent(".colima", isDirectory: true), .other),
        ]
    }

    /// Folders this job lists: the lab, `~/prods`, and parents of known paths.
    static func searchRoots(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> [URL] {
        var roots = [
            lab,
            home.appendingPathComponent("prods", isDirectory: true),
        ]
        for known in knownPaths(home: home) {
            roots.append(known.url.deletingLastPathComponent())
        }
        return roots
    }

    /// Whether listing `url` should keep hidden children such as `.venv`.
    static func shouldListHidden(
        of url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> Bool {
        let path = ApplicationCatalog.normalizedPath(url)
        let labPath = ApplicationCatalog.normalizedPath(lab)
        if path == labPath || path.hasPrefix(labPath + "/") { return true }
        let prods = ApplicationCatalog.normalizedPath(
            home.appendingPathComponent("prods", isDirectory: true)
        )
        if path == prods || path.hasPrefix(prods + "/") { return true }
        return false
    }

    /// Whether listing `url` should keep every child.
    static func shouldListEveryChild(
        of url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> Bool {
        shouldListHidden(of: url, home: home, lab: lab)
    }

    /// Hits from the scan tree plus known paths that exist.
    static func hits(
        childrenOf: (URL) -> [FileNode],
        sizeOf: (URL) -> Int64,
        exists: (URL) -> Bool,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> [DeveloperJunkHit] {
        var found: [DeveloperJunkHit] = []
        var seen: Set<String> = []
        for known in knownPaths(home: home) {
            if ProtectedPaths.isProtected(known.url, home: home) { continue }
            if !exists(known.url) { continue }
            let path = ApplicationCatalog.normalizedPath(known.url)
            if seen.contains(path) { continue }
            seen.insert(path)
            found.append(
                DeveloperJunkHit(
                    url: known.url,
                    size: sizeOf(known.url),
                    group: known.group,
                    rule: .knownPath
                )
            )
        }
        for root in [lab, home.appendingPathComponent("prods", isDirectory: true)] {
            collectNamed(
                from: childrenOf(root),
                childrenOf: childrenOf,
                home: home,
                into: &found,
                seen: &seen
            )
        }
        return ranked(found)
    }

    /// Walks lab and `~/prods` on disk for curated folder names.
    static func hitsOnDisk(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab,
        exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) },
        sizeOf: (URL) -> Int64 = { url in
            folderSize(at: url)
        }
    ) -> [DeveloperJunkHit] {
        var found: [DeveloperJunkHit] = []
        var seen: Set<String> = []
        for known in knownPaths(home: home) {
            if ProtectedPaths.isProtected(known.url, home: home) { continue }
            if !exists(known.url) { continue }
            let path = ApplicationCatalog.normalizedPath(known.url)
            seen.insert(path)
            found.append(
                DeveloperJunkHit(
                    url: known.url,
                    size: sizeOf(known.url),
                    group: known.group,
                    rule: .knownPath
                )
            )
        }
        let fm = FileManager.default
        var folders = 0
        for root in [lab, home.appendingPathComponent("prods", isDirectory: true)] {
            var isDir: ObjCBool = false
            guard exists(root), fm.fileExists(atPath: root.path, isDirectory: &isDir), isDir.boolValue else {
                continue
            }
            walkNamed(
                url: root,
                depth: 0,
                home: home,
                fm: fm,
                sizeOf: sizeOf,
                folders: &folders,
                into: &found,
                seen: &seen
            )
        }
        return ranked(found)
    }

    /// Hits whose title or why-line fuzzy-matches `query`, or whose path contains it.
    static func matching(_ hits: [DeveloperJunkHit], query: String) -> [DeveloperJunkHit] {
        let needle = QueryMatch.needle(from: query)
        if needle.isEmpty { return ranked(hits) }
        return ranked(hits.filter {
            QueryMatch.fuzzy($0.title, needle: needle)
                || QueryMatch.contains($0.url.path, needle: needle)
                || QueryMatch.fuzzy($0.whyLine, needle: needle)
        })
    }

    /// Hits grouped in pane order, each group largest first.
    static func grouped(_ hits: [DeveloperJunkHit]) -> [(group: DeveloperJunkGroup, hits: [DeveloperJunkHit])] {
        DeveloperJunkGroup.allCases.compactMap { group in
            let rows = ranked(hits.filter { $0.group == group })
            if rows.isEmpty { return nil }
            return (group, rows)
        }
    }

    /// Which pane group a curated folder name belongs to.
    static func group(forFolderName name: String) -> DeveloperJunkGroup {
        switch name {
        case "DerivedData", "CoreSimulator":
            return .xcode
        case "node_modules", ".venv", "venv", ".next", ".parcel-cache", ".turbo":
            return .javascriptPython
        default:
            return .other
        }
    }

    /// On-disk size of `url` and every descendant, skipping symbolic links.
    ///
    /// `totalFileAllocatedSize` on a directory is the folder inode, not the
    /// tree. Named junk (`.next`, `node_modules`, `.venv`) must walk contents.
    static func folderSize(at url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .isPackageKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .fileSizeKey,
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }
        if values.isSymbolicLink == true { return 0 }
        let isPackage = values.isPackage == true
        let isDir = values.isDirectory == true && !isPackage
        if !isDir { return allocatedSize(values) }

        var total = allocatedSize(values)
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: []
        ) else {
            return total
        }
        while let child = enumerator.nextObject() as? URL {
            if Task.isCancelled { break }
            guard let childValues = try? child.resourceValues(forKeys: keys) else { continue }
            if childValues.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            total += allocatedSize(childValues)
        }
        return total
    }

    /// Walks any hit still at size 0 so the list never shows a blank size.
    static func withMeasuredSizes(_ hits: [DeveloperJunkHit]) -> [DeveloperJunkHit] {
        ranked(hits.map { hit in
            if hit.size > 0 { return hit }
            if Task.isCancelled { return hit }
            var next = hit
            next.size = folderSize(at: hit.url)
            return next
        })
    }

    /// Deduplicates by path, keeps the larger size, largest first.
    static func ranked(_ hits: [DeveloperJunkHit]) -> [DeveloperJunkHit] {
        var byPath: [String: DeveloperJunkHit] = [:]
        for hit in hits {
            let path = ApplicationCatalog.normalizedPath(hit.url)
            if let existing = byPath[path], existing.size >= hit.size { continue }
            byPath[path] = hit
        }
        return Array(byPath.values).sorted { lhs, rhs in
            if lhs.size != rhs.size { return lhs.size > rhs.size }
            return lhs.url.path < rhs.url.path
        }
    }

    /// Allocated bytes for one file or folder inode.
    private static func allocatedSize(_ values: URLResourceValues) -> Int64 {
        if let allocated = values.totalFileAllocatedSize { return Int64(allocated) }
        if let allocated = values.fileAllocatedSize { return Int64(allocated) }
        return Int64(values.fileSize ?? 0)
    }

    private static func collectNamed(
        from nodes: [FileNode],
        childrenOf: (URL) -> [FileNode],
        home: URL,
        into found: inout [DeveloperJunkHit],
        seen: inout Set<String>
    ) {
        for node in nodes {
            if node.isRollup { continue }
            if ProtectedPaths.isProtected(node.url, home: home) { continue }
            let path = ApplicationCatalog.normalizedPath(node.url)
            if seen.contains(path) { continue }
            if junkFolderNames.contains(node.name) {
                seen.insert(path)
                found.append(
                    DeveloperJunkHit(
                        url: node.url,
                        size: node.size,
                        group: group(forFolderName: node.name),
                        rule: .namedFolder
                    )
                )
                continue
            }
            if node.isDirectory {
                collectNamed(
                    from: childrenOf(node.url),
                    childrenOf: childrenOf,
                    home: home,
                    into: &found,
                    seen: &seen
                )
            }
        }
    }

    private static func walkNamed(
        url: URL,
        depth: Int,
        home: URL,
        fm: FileManager,
        sizeOf: (URL) -> Int64,
        folders: inout Int,
        into found: inout [DeveloperJunkHit],
        seen: inout Set<String>
    ) {
        if folders >= maxFolders { return }
        if depth > maxDepth { return }
        folders += 1
        let children: [URL]
        do {
            children = try fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey],
                options: []
            )
        } catch {
            return
        }
        for child in children {
            if ProtectedPaths.isProtected(child, home: home) { continue }
            let path = ApplicationCatalog.normalizedPath(child)
            if seen.contains(path) { continue }
            let name = child.lastPathComponent
            if junkFolderNames.contains(name) {
                seen.insert(path)
                found.append(
                    DeveloperJunkHit(
                        url: child,
                        size: sizeOf(child),
                        group: group(forFolderName: name),
                        rule: .namedFolder
                    )
                )
                continue
            }
            guard let values = try? child.resourceValues(forKeys: [
                .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey,
            ]) else { continue }
            if values.isSymbolicLink == true { continue }
            let isDir = values.isDirectory == true && values.isPackage != true
            if isDir {
                walkNamed(
                    url: child,
                    depth: depth + 1,
                    home: home,
                    fm: fm,
                    sizeOf: sizeOf,
                    folders: &folders,
                    into: &found,
                    seen: &seen
                )
            }
        }
    }
}
