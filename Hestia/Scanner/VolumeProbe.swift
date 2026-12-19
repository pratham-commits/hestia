// List mounted disks. Fast. Does not walk files.
// Swift note: `FileManager` is how Swift talks to the disk. We ask it for volumes,
// then read each volume's name, capacity, and whether it is internal.

internal import Foundation

/// One mounted disk, before the file tree is walked.
struct VolumeDraft: Sendable, Hashable {
    /// Mount point.
    var url: URL
    /// Localized volume name.
    var name: String
    /// Total capacity in bytes.
    var capacity: Int64
    /// Remaining space in bytes.
    var available: Int64
    /// Capacity minus remaining space.
    var used: Int64 { max(0, capacity - available) }
    /// Whether this is the internal system disk.
    var isInternal: Bool
    /// Format description such as APFS.
    var fileSystem: String
    /// Whether the kernel treats this volume as local (not SMB/NFS).
    var isLocal: Bool
    /// Whether this looks like a Time Machine backup disk.
    var isBackup: Bool
}

/// Lists mounted disks without walking files.
enum VolumeProbe {
    /// Mounted, browsable volumes, internal first.
    static func mountedVolumes() -> [VolumeDraft] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeLocalizedNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeIsInternalKey,
            .volumeIsEjectableKey,
            .volumeIsBrowsableKey,
            .volumeUUIDStringKey,
            .volumeLocalizedFormatDescriptionKey,
            .volumeIsLocalKey,
        ]
        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else { return [] }

        var seen: Set<String> = []
        var out: [VolumeDraft] = []
        for url in urls {
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            if values.volumeIsBrowsable == false { continue }
            let uuid = values.volumeUUIDString ?? url.path
            if seen.contains(uuid) { continue }
            seen.insert(uuid)

            // `/System/Volumes/Data` is the same disk as `/` on modern macOS.
            if url.path.hasPrefix("/System/Volumes/") { continue }

            let capacity = Int64(values.volumeTotalCapacity ?? 0)
            let available: Int64
            if let important = values.volumeAvailableCapacityForImportantUsage {
                available = important
            } else {
                available = Int64(values.volumeAvailableCapacity ?? 0)
            }
            let name = values.volumeLocalizedName ?? values.volumeName ?? url.lastPathComponent
            let format = values.volumeLocalizedFormatDescription ?? "APFS"
            let pathLower = url.path.lowercased()
            let isBackup = pathLower.contains("backups.backupdb")
                || pathLower.contains(".timemachine")
                || format.localizedCaseInsensitiveContains("Time Machine")
            let isLocal = values.volumeIsLocal ?? true
            out.append(
                VolumeDraft(
                    url: url,
                    name: name,
                    capacity: capacity,
                    available: available,
                    isInternal: values.volumeIsInternal ?? (url.path == "/"),
                    fileSystem: format,
                    isLocal: isLocal,
                    isBackup: isBackup
                )
            )
        }
        // Largest disk first so the volume map matches every other tile list.
        return out.sorted { a, b in
            if a.used != b.used { return a.used > b.used }
            if a.isInternal != b.isInternal { return a.isInternal }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }
}
