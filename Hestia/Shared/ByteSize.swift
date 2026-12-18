// Human-readable disk sizes with tabular digits.
// Swift note: `Int64` is a 64-bit integer. Disk bytes do not fit in Int on every path, so we keep bytes as Int64.

import Foundation

enum ByteSize {
    /// Prefer the on-disk (allocated) size when APFS reports one.
    static func format(_ bytes: Int64) -> String {
        let value = Double(max(0, bytes))
        let tb = 1_000_000_000_000.0
        let gb = 1_000_000_000.0
        let mb = 1_000_000.0
        let kb = 1_000.0
        if value >= tb {
            let n = value / tb
            return n >= 10 ? "\(Int(n.rounded())) TB" : trimmed(n) + " TB"
        }
        if value >= gb {
            let n = value / gb
            return n >= 10 ? "\(Int(n.rounded())) GB" : trimmed(n) + " GB"
        }
        if value >= mb {
            let n = value / mb
            return n >= 10 ? "\(Int(n.rounded())) MB" : trimmed(n) + " MB"
        }
        if value >= kb {
            return "\(Int((value / kb).rounded())) KB"
        }
        return "\(Int(value.rounded())) B"
    }

    static func formatUsed(_ used: Int64, of capacity: Int64) -> String {
        "\(format(used)) of \(format(capacity))"
    }

    private static func trimmed(_ n: Double) -> String {
        let s = String(format: "%.1f", n)
        if s.hasSuffix(".0") { return String(s.dropLast(2)) }
        return s
    }
}
