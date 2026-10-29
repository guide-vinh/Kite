/// Every count and size limit used by the app.
enum Limits {
    /// Number of entries kept in the recent projects list; the oldest is dropped beyond this.
    static let maxRecentProjects = 10
    /// Number of hex digits of a commit id shown for a detached HEAD (git's default abbreviation).
    static let shortObjectIDLength = 7
}
