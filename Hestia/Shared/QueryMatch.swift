// Job-list filter matching. Contains plus a tight fuzzy check for skipped
// letters and one-edit typos. Not leftover discovery.
// Swift note: this is a pure string helper. Catalogs decide which fields
// may be fuzzy so a long path does not rank-spam.

internal import Foundation

/// Filter matching for job lists.
enum QueryMatch {
    /// Trimmed query text. Empty means “show everything”.
    static func needle(from query: String) -> String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Case-insensitive substring.
    static func contains(_ haystack: String, needle: String) -> Bool {
        haystack.localizedCaseInsensitiveContains(needle)
    }

    /// Contains, skipped-letter subsequence, or a single adjacent-letter typo.
    ///
    /// Splits `haystack` on punctuation so `chrme` matches `Google Chrome.app`
    /// and `gnoe` matches `com.gone.app`, without walking a full path.
    static func fuzzy(_ haystack: String, needle: String) -> Bool {
        if contains(haystack, needle: needle) { return true }
        let foldedHay = fold(haystack)
        let foldedNeedle = fold(needle)
        if matchesWord(foldedHay, needle: foldedNeedle) { return true }
        for part in foldedHay.split(whereSeparator: { !($0.isLetter || $0.isNumber) }) {
            if matchesWord(String(part), needle: foldedNeedle) { return true }
        }
        return false
    }

    /// Lowercases and strips diacritics so `Safari` and `safari` compare equal.
    private static func fold(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    /// Tight fuzzy against one token. Short needles stay contains-only.
    private static func matchesWord(_ haystack: String, needle: String) -> Bool {
        if needle.count >= 3, isCompactSubsequence(needle, of: haystack) {
            return true
        }
        if needle.count >= 4,
           haystack.count >= 4,
           haystack.count <= 64,
           abs(haystack.count - needle.count) <= 2,
           damerau(needle, haystack) <= 1 {
            return true
        }
        return false
    }

    /// Needle letters in order, with few skips, in a short window.
    ///
    /// `chrme` matches `chrome`. `cae` does not: too many letters skipped.
    private static func isCompactSubsequence(_ needle: String, of haystack: String) -> Bool {
        let n = Array(needle)
        let h = Array(haystack)
        guard n.count >= 3, n.count <= h.count else { return false }
        let maxSkips = n.count - 1
        let maxSpan = n.count * 2
        var ni = 0
        var start = -1
        var skips = 0
        for (hi, ch) in h.enumerated() {
            if ni < n.count, ch == n[ni] {
                if start < 0 { start = hi }
                ni += 1
                if ni == n.count {
                    return skips <= maxSkips && (hi - start + 1) <= maxSpan
                }
            } else if start >= 0 {
                skips += 1
                if skips > maxSkips { return false }
            }
        }
        return false
    }

    /// Damerau–Levenshtein distance, including adjacent transpositions.
    ///
    /// `chorme` is one transposition away from `chrome`.
    private static func damerau(_ a: String, _ b: String) -> Int {
        let a = Array(a)
        let b = Array(b)
        let m = a.count
        let n = b.count
        var d = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        for i in 0...m { d[i][0] = i }
        for j in 0...n { d[0][j] = j }
        guard m > 0, n > 0 else { return d[m][n] }
        for i in 1...m {
            for j in 1...n {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                d[i][j] = min(
                    d[i - 1][j] + 1,
                    d[i][j - 1] + 1,
                    d[i - 1][j - 1] + cost
                )
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] {
                    d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1)
                }
            }
        }
        return d[m][n]
    }
}
