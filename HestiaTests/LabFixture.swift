// Throwaway on-disk tree for integration tests.
// Swift note: every path lives under FileManager.temporaryDirectory.
// Tests must never point this at Downloads, Documents, Library, or ~/prods.

internal import Foundation

/// One disposable home + lab pair. Call `remove()` in a defer.
struct LabFixture {
    /// Unique folder that owns `home` and `lab`.
    var root: URL
    /// Fake home. Not the current user's home.
    var home: URL
    /// Throwaway lab. The only place tests may Trash.
    var lab: URL

    /// Builds empty `home` and `lab` folders.
    static func make() throws -> LabFixture {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "hestia-lab-\(UUID().uuidString)",
            isDirectory: true
        )
        let home = root.appendingPathComponent("home", isDirectory: true)
        let lab = root.appendingPathComponent("lab", isDirectory: true)
        try fm.createDirectory(at: lab, withIntermediateDirectories: true)
        try fm.createDirectory(at: home, withIntermediateDirectories: true)
        return LabFixture(root: root, home: home, lab: lab)
    }

    /// Deletes the whole tree. Safe if it is already gone.
    func remove() {
        try? FileManager.default.removeItem(at: root)
    }

    /// Writes `text` under `url`, creating parent folders.
    @discardableResult
    func write(_ text: String, to url: URL) throws -> URL {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(text.utf8).write(to: url)
        return url
    }

    /// Creates an empty directory.
    @discardableResult
    func directory(_ url: URL) throws -> URL {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Immediate children of `url` as scan-tree nodes. Missing folders are empty.
    func children(of url: URL, includeHidden: Bool = true) -> [FileNode] {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
            return []
        }
        let urls: [URL]
        do {
            urls = try fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .totalFileAllocatedSizeKey],
                options: []
            )
        } catch {
            return []
        }
        return urls.compactMap { child -> FileNode? in
            if !includeHidden, child.lastPathComponent.hasPrefix(".") { return nil }
            let values = try? child.resourceValues(forKeys: [
                .isDirectoryKey, .fileSizeKey, .totalFileAllocatedSizeKey,
            ])
            let isDirectory = values?.isDirectory == true
            let size = Int64(values?.totalFileAllocatedSize ?? values?.fileSize ?? 0)
            return FileNode(
                url: child,
                name: child.lastPathComponent,
                size: size,
                logicalSize: size,
                usesPhysicalSize: true,
                kind: isDirectory ? .folder : .file,
                capacity: nil,
                available: nil,
                isInternal: false,
                isReadable: true,
                isRollup: false,
                children: []
            )
        }
    }

    /// `childrenOf` closure over this fixture's disk.
    ///
    /// Paths outside `root` return no children, so leftover search roots
    /// under `/Library` cannot pull in the machine's real files.
    func childrenOf(includeHidden: Bool = true) -> (URL) -> [FileNode] {
        { url in
            guard isInsideFixture(url) else { return [] }
            return children(of: url, includeHidden: includeHidden)
        }
    }

    /// True when `url` is this fixture's root, home, lab, or a file inside them.
    func isInsideFixture(_ url: URL) -> Bool {
        let path = ApplicationCatalog.normalizedPath(url)
        let rootPath = ApplicationCatalog.normalizedPath(root)
        return path == rootPath || path.hasPrefix(rootPath + "/")
    }
}
