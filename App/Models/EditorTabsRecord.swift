import Foundation

/// The editor tabs remembered for one project (`AppSettings.editorOpenTabs`): the tabs in strip order and which one
/// was active in each pane.
struct EditorTabsRecord: Codable, Sendable, Equatable {
    /// The project folder the tabs belong to (the key of the record).
    let project: URL
    let tabs: [EditorTabRecord]
    /// Index into `tabs` of the active tab; `nil` when no tab was active.
    let activeIndex: Int?
    /// Index into `tabs` of the active tab of the pane without the keyboard (F3); `nil` unsplit, when that tab is not
    /// remembered (a terminal, a session diff), or in a record written before it existed.
    var otherActiveIndex: Int?

    /// `records` with `record` stored for its project: moved to the front (most recently written first), other
    /// projects kept, and the oldest dropped beyond `limit`. A record without tabs only removes the project's entry.
    static func storing(_ record: Self, in records: [Self], limit: Int) -> [Self] {
        let others = records.filter { $0.project.standardizedFileURL != record.project.standardizedFileURL }
        let updated = record.tabs.isEmpty ? others : [record] + others
        return Array(updated.prefix(limit))
    }

    /// The record stored for `project`, if any.
    static func record(for project: URL, in records: [Self]) -> Self? {
        records.first { $0.project.standardizedFileURL == project.standardizedFileURL }
    }
}
