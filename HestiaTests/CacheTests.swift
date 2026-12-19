// Command-line checks for the folder size cache.
// Swift note: `async` main lets us talk to the SizeCache actor.

internal import Foundation

@main
enum CacheTests {
    static func main() async {
        var failed = 0
        failed += await check("round trip folder and children", roundTrip())
        failed += await check("incomplete cache is not reusable", incompleteIsIgnored())
        failed += await check("complete cache remembers FDA and event id", completeMetadata())
        failed += await check("identity is volume plus inode", identityKeys())
        failed += check("strips FSEvents nofollow prefix", stripsNofollow())
        failed += await check("deleteTree drops a gone folder and its descendants", deleteTree())
        if failed == 0 {
            fputs("cache tests passed\n", stdout)
            exit(0)
        } else {
            fputs("cache tests failed: \(failed)\n", stderr)
            exit(1)
        }
    }

    static func check(_ name: String, _ ok: Bool) -> Int {
        fputs((ok ? "ok  " : "FAIL  ") + name + "\n", ok ? stdout : stderr)
        return ok ? 0 : 1
    }

    static func tempDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("hestia-cache-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func roundTrip() async -> Bool {
        do {
            let dir = try tempDirectory()
            defer { try? FileManager.default.removeItem(at: dir) }
            let cache = try SizeCache(directory: dir)
            let parent = FileIdentity(volumeUUID: "vol-a", inode: 1)
            let child = CachedFolder(
                volumeUUID: "vol-a",
                inode: 2,
                parentVolumeUUID: parent.volumeUUID,
                parentInode: parent.inode,
                path: "/Users/movies",
                name: "Movies",
                size: 20_000_000_000,
                logicalSize: 19_000_000_000
            )
            try cache.upsert(
                CachedFolder(
                    volumeUUID: parent.volumeUUID,
                    inode: parent.inode,
                    parentVolumeUUID: nil,
                    parentInode: nil,
                    path: "/Users",
                    name: "Users",
                    size: 50_000_000_000,
                    logicalSize: 48_000_000_000
                )
            )
            try cache.upsert(child)
            cache.flush()
            let kids = try cache.children(of: parent)
            guard kids.count == 1, kids[0].size == 20_000_000_000 else { return false }
            let loaded = try cache.folder(child.identity)
            guard loaded?.name == "Movies" else { return false }
            cache.close()

            let reopened = try SizeCache(directory: dir)
            let again = try reopened.children(of: parent)
            reopened.close()
            return again.count == 1 && again[0].inode == 2
        } catch {
            fputs("roundTrip error: \(error)\n", stderr)
            return false
        }
    }

    static func incompleteIsIgnored() async -> Bool {
        do {
            let dir = try tempDirectory()
            defer { try? FileManager.default.removeItem(at: dir) }
            let cache = try SizeCache(directory: dir)
            try cache.upsert(
                CachedFolder(
                    volumeUUID: "vol-a",
                    inode: 1,
                    parentVolumeUUID: nil,
                    parentInode: nil,
                    path: "/",
                    name: "Macintosh HD",
                    size: 1,
                    logicalSize: 1
                )
            )
            cache.flush()
            let completeBefore = cache.isComplete
            cache.close()
            let reopened = try SizeCache(directory: dir)
            let completeAfter = reopened.isComplete
            reopened.close()
            return completeBefore == false && completeAfter == false
        } catch {
            return false
        }
    }

    static func completeMetadata() async -> Bool {
        do {
            let dir = try tempDirectory()
            defer { try? FileManager.default.removeItem(at: dir) }
            let cache = try SizeCache(directory: dir)
            try cache.markComplete(finishedWithFullDiskAccess: true, lastEventID: 42)
            cache.close()
            let reopened = try SizeCache(directory: dir)
            let ok = reopened.isComplete
                && reopened.finishedWithFullDiskAccess
                && reopened.lastEventID == 42
            reopened.close()
            return ok
        } catch {
            return false
        }
    }

    static func identityKeys() async -> Bool {
        do {
            let dir = try tempDirectory()
            defer { try? FileManager.default.removeItem(at: dir) }
            let cache = try SizeCache(directory: dir)
            try cache.upsert(
                CachedFolder(
                    volumeUUID: "vol-a",
                    inode: 9,
                    parentVolumeUUID: nil,
                    parentInode: nil,
                    path: "/a",
                    name: "a",
                    size: 10,
                    logicalSize: 10
                )
            )
            try cache.upsert(
                CachedFolder(
                    volumeUUID: "vol-b",
                    inode: 9,
                    parentVolumeUUID: nil,
                    parentInode: nil,
                    path: "/b",
                    name: "b",
                    size: 20,
                    logicalSize: 20
                )
            )
            cache.flush()
            let a = try cache.folder(FileIdentity(volumeUUID: "vol-a", inode: 9))
            let b = try cache.folder(FileIdentity(volumeUUID: "vol-b", inode: 9))
            cache.close()
            return a?.size == 10 && b?.size == 20
        } catch {
            return false
        }
    }

    static func stripsNofollow() -> Bool {
        FileIdentity.path(fromFSEvents: "/.nofollow/Users/pratham/Documents")
            == "/Users/pratham/Documents"
            && FileIdentity.path(fromFSEvents: "/Users/pratham/Documents")
            == "/Users/pratham/Documents"
    }

    static func deleteTree() async -> Bool {
        do {
            let dir = try tempDirectory()
            defer { try? FileManager.default.removeItem(at: dir) }
            let cache = try SizeCache(directory: dir)
            try cache.upsert(
                CachedFolder(
                    volumeUUID: "vol-a",
                    inode: 1,
                    parentVolumeUUID: nil,
                    parentInode: nil,
                    path: "/Users/prods",
                    name: "prods",
                    size: 100,
                    logicalSize: 100
                )
            )
            try cache.upsert(
                CachedFolder(
                    volumeUUID: "vol-a",
                    inode: 2,
                    parentVolumeUUID: "vol-a",
                    parentInode: 1,
                    path: "/Users/prods/amazon-ml",
                    name: "amazon-ml",
                    size: 80,
                    logicalSize: 80
                )
            )
            try cache.upsert(
                CachedFolder(
                    volumeUUID: "vol-a",
                    inode: 3,
                    parentVolumeUUID: "vol-a",
                    parentInode: 2,
                    path: "/.nofollow/Users/prods/amazon-ml/artifacts",
                    name: "artifacts",
                    size: 70,
                    logicalSize: 70
                )
            )
            try cache.upsert(
                CachedFolder(
                    volumeUUID: "vol-a",
                    inode: 4,
                    parentVolumeUUID: "vol-a",
                    parentInode: 1,
                    path: "/Users/prods/pikd",
                    name: "pikd",
                    size: 20,
                    logicalSize: 20
                )
            )
            cache.flush()
            try cache.deleteTree(at: "/Users/prods/amazon-ml")
            cache.flush()
            let gone = try cache.folder(FileIdentity(volumeUUID: "vol-a", inode: 2))
            let nested = try cache.folder(FileIdentity(volumeUUID: "vol-a", inode: 3))
            let kept = try cache.folder(FileIdentity(volumeUUID: "vol-a", inode: 4))
            cache.close()
            return gone == nil && nested == nil && kept?.size == 20
        } catch {
            return false
        }
    }
}
