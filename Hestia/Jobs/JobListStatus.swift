// Loading copy for job lists. One line while empty, a banner only when
// rows already exist and more may still arrive.
// Swift note: the panes used to print the same sentence twice.

/// Where the loading sentence belongs on a job list.
enum JobListStatus {
    /// Banner above existing rows while a folder is still listing.
    static func showsLoadingBanner(isListing: Bool, isEmpty: Bool) -> Bool {
        isListing && !isEmpty
    }

    /// Empty-list sentence. Loading lives here when there are no rows yet.
    static func emptyText(
        query: String,
        isListing: Bool,
        loading: String,
        noMatch: String,
        idle: String
    ) -> String {
        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return noMatch
        }
        if isListing { return loading }
        return idle
    }
}
