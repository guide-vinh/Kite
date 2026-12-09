import Foundation

/// The expanded folders of one project's file tree (`AppSettings.treeExpandedFolders`, STATEFIX): paths relative to
/// the project folder, shallowest first. Folders that no longer exist are dropped when the tree comes back
/// (`FileTreeViewModel+Expansion`).
struct TreeExpansionRecord: Codable, Sendable, Equatable {
    /// The project folder (the key of the record).
    let project: URL
    let folders: [String]

    /// `folders` ordered shallowest first (then by name) and cut to `limit`, so a parent is always kept before its
    /// children.
    init(project: URL, folders: [String], limit: Int = Limits.maxRememberedExpandedFolders) {
        self.project = project
        self.folders = Array(folders.sorted(by: Self.isShallower).prefix(limit))
    }

    /// `records` with `record` stored for its project: moved to the front, other projects kept, the oldest dropped
    /// beyond `limit`. A record without folders only removes the project's entry.
    static func storing(_ record: Self, in records: [Self], limit: Int) -> [Self] {
        let others = records.filter { $0.project.standardizedFileURL != record.project.standardizedFileURL }
        let updated = record.folders.isEmpty ? others : [record] + others
        return Array(updated.prefix(limit))
    }

    /// The record stored for `project`, if any.
    static func record(for project: URL, in records: [Self]) -> Self? {
        records.first { $0.project.standardizedFileURL == project.standardizedFileURL }
    }

    /// The folders grouped by depth (one path component deeper per group), shallowest group first.
    var levels: [[String]] {
        Dictionary(grouping: folders, by: Self.depth).sorted { $0.key < $1.key }.map(\.value)
    }

    private static func depth(_ path: String) -> Int {
        path.split(separator: "/").count
    }

    private static func isShallower(_ lhs: String, _ rhs: String) -> Bool {
        let (left, right) = (depth(lhs), depth(rhs))
        return left == right ? lhs < rhs : left < right
    }
}
