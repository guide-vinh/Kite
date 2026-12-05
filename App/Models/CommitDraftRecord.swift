import Foundation

/// The commit message being written in one repository (`AppSettings.commitDrafts`, STATEFIX): kept across a relaunch
/// until it is committed or cleared.
struct CommitDraftRecord: Codable, Sendable, Equatable {
    /// The repository's root folder (the key of the record).
    let repository: URL
    let message: String

    /// `records` with `record` stored for its repository: moved to the front, other repositories kept, the oldest
    /// dropped beyond `limit`. An empty message only removes the repository's entry.
    static func storing(_ record: Self, in records: [Self], limit: Int) -> [Self] {
        let others = records.filter { $0.repository.standardizedFileURL != record.repository.standardizedFileURL }
        let updated = record.message.isEmpty ? others : [record] + others
        return Array(updated.prefix(limit))
    }

    /// The draft stored for `repository`, if any.
    static func message(for repository: URL, in records: [Self]) -> String? {
        records.first { $0.repository.standardizedFileURL == repository.standardizedFileURL }?.message
    }
}
