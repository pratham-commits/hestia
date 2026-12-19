// Biggest user files, 100 MB floor. Protected folders and Library stay out.
// Swift note: this job keeps a top-N list. It does not store every file inode.

internal import Foundation

/// One file at or above the Large files floor.
struct LargeFile: Identifiable, Hashable, Sendable {
    /// Path identity.
    var id: URL { url }
    /// File on disk.
    var url: URL
    /// On-disk size.
    var size: Int64

    /// Preview line on the Trash sheet.
    var whyLine: String { "100 MB or larger" }
}

/// Collects files at or above 100 MB from the scan tree and a few user roots.
enum LargeFileCatalog {
    /// Files below this size do not appear.
    static let sizeFloor: Int64 = 100_000_000
    /// Bounded list. Not every file on disk.
    static let maxCount = 200
    /// How deep the Downloads / lab walk may go.
    static let maxDepth = 8
    /// Cap on folders listed so this job cannot become a second full scan.
    static let maxFolders = 240

    /// Folders this job lists for files. Not Documents, Desktop, Pictures,
    /// Movies, Music, or Library.
    static func searchRoots(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> [URL] {
        [
            home.appendingPathComponent("Downloads", isDirectory: true),
            URL(fileURLWithPath: "/Users/Shared", isDirectory: true),
            lab,
        ]
    }

    /// Whether listing `url` should keep every child, not the map's cap of 80.
    static func shouldListEveryChild(
        of url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        lab: URL = HestiaURLs.trashLab
    ) -> Bool {
        let path = ApplicationCatalog.normalizedPath(url)
        for root in searchRoots(home: home, lab: lab) {
            let rootPath = ApplicationCatalog.normalizedPath(root)
            if path == rootPath || path.hasPrefix(rootPath + "/") {
                return true
            }
        }
        return false
    }

    /// Whether this job may look inside `url`.
    static func shouldDescend(
        _ url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> Bool {
        if ProtectedPaths.isProtected(url, home: home) { return false }
        if ApplicationCatalog.isApplicationBundle(url) { return false }
        let path = ApplicationCatalog.normalizedPath(url)
        let library = ApplicationCatalog.normalizedPath(
            home.appendingPathComponent("Library", isDirectory: true)
        )
        if path == library || path.hasPrefix(library + "/") { return false }
        let name = url.lastPathComponent
        if DeveloperJunkCatalog.junkFolderNames.contains(name) { return false }
        return true
    }

    /// Files at or above the floor, largest first, capped at `maxCount`.
    ///
    /// - Parameters:
    ///   - roots: Folders whose listed children we walk.
    ///   - childrenOf: Immediate scan-tree children of a folder.
    ///   - home: Current user's home. Tests pass a fake home.
    static func files(
        roots: [URL],
        childrenOf: (URL) -> [FileNode],
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [LargeFile] {
        var found: [LargeFile] = []
        var seen: Set<String> = []
        for root in roots {
            collect(
                from: childrenOf(root),
                childrenOf: childrenOf,
                home: home,
                into: &found,
                seen: &seen
            )
        }
        return ranked(found)
    }

    /// Walks `roots` on disk for files at or above the floor. Tests inject
    /// `childrenOf` instead of calling this.
    static func filesOnDisk(
        roots: [URL],
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) -> [LargeFile] {
        let fm = FileManager.default
        var found: [LargeFile] = []
        var seen: Set<String> = []
        var folders = 0
        for root in roots {
            var isDir: ObjCBool = false
            guard fileExists(root), fm.fileExists(atPath: root.path, isDirectory: &isDir), isDir.boolValue else {
                continue
            }
            if !shouldDescend(root, home: home) { continue }
            walkDisk(
                url: root,
                depth: 0,
                home: home,
                fm: fm,
                folders: &folders,
                into: &found,
                seen: &seen
            )
        }
        return ranked(found)
    }

    /// Files whose name fuzzy-matches `query`, or whose path contains it.
    static func matching(_ files: [LargeFile], query: String) -> [LargeFile] {
        let needle = QueryMatch.needle(from: query)
        if needle.isEmpty { return ranked(files) }
        return ranked(files.filter {
            QueryMatch.fuzzy($0.url.lastPathComponent, needle: needle)
                || QueryMatch.contains($0.url.path, needle: needle)
        })
    }

    /// Merges tree hits and disk hits, largest first.
    static func ranked(_ files: [LargeFile]) -> [LargeFile] {
        var byPath: [String: LargeFile] = [:]
        for file in files {
            let path = ApplicationCatalog.normalizedPath(file.url)
            if let existing = byPath[path], existing.size >= file.size { continue }
            byPath[path] = file
        }
        return Array(byPath.values)
            .sorted { lhs, rhs in
                if lhs.size != rhs.size { return lhs.size > rhs.size }
                return lhs.url.path < rhs.url.path
            }
            .prefix(maxCount)
            .map { $0 }
    }

    private static func collect(
        from nodes: [FileNode],
        childrenOf: (URL) -> [FileNode],
        home: URL,
        into found: inout [LargeFile],
        seen: inout Set<String>
    ) {
        for node in nodes {
            if node.isRollup { continue }
            let path = ApplicationCatalog.normalizedPath(node.url)
            if seen.contains(path) { continue }
            if ProtectedPaths.isProtected(node.url, home: home) { continue }
            if node.kind == .file, node.size >= sizeFloor {
                seen.insert(path)
                found.append(LargeFile(url: node.url, size: node.size))
                continue
            }
            if node.isDirectory, shouldDescend(node.url, home: home) {
                seen.insert(path)
                collect(
                    from: childrenOf(node.url),
                    childrenOf: childrenOf,
                    home: home,
                    into: &found,
                    seen: &seen
                )
            }
        }
    }

    private static func walkDisk(
        url: URL,
        depth: Int,
        home: URL,
        fm: FileManager,
        folders: inout Int,
        into found: inout [LargeFile],
        seen: inout Set<String>
    ) {
        if folders >= maxFolders { return }
        if depth > maxDepth { return }
        folders += 1
        let children: [URL]
        do {
            children = try fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [
                    .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey, .fileSizeKey,
                ],
                options: [.skipsHiddenFiles]
            )
        } catch {
            return
        }
        for child in children {
            if folders >= maxFolders, found.count >= maxCount { return }
            let path = ApplicationCatalog.normalizedPath(child)
            if seen.contains(path) { continue }
            if ProtectedPaths.isProtected(child, home: home) { continue }
            guard let values = try? child.resourceValues(forKeys: [
                .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey, .fileSizeKey,
            ]) else { continue }
            if values.isSymbolicLink == true { continue }
            let isPackage = values.isPackage == true
            let isDir = values.isDirectory == true && !isPackage
            if isDir {
                if shouldDescend(child, home: home) {
                    walkDisk(
                        url: child,
                        depth: depth + 1,
                        home: home,
                        fm: fm,
                        folders: &folders,
                        into: &found,
                        seen: &seen
                    )
                }
                continue
            }
            let size = Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
            if size >= sizeFloor {
                seen.insert(path)
                found.append(LargeFile(url: child, size: size))
            }
        }
    }
}
