import Foundation

/// Keeps the output of terminal tabs between app runs (FR-TERM-25): one plain-text file per tab, named by a `UUID`
/// that the tab's record holds. TerminalKit's `TerminalScrollbackStore` (an actor) writes them in
/// `Application Support/<bundle id>/Scrollback`, private to the user. File contents are never logged.
public protocol TerminalScrollbackStoring: Sendable {
    /// Writes `text` as the output of the tab `id` (replacing an earlier file of that tab), with the time of the save.
    func save(_ text: String, id: UUID) async throws(TerminalScrollbackError)
    /// Reads the output of the tab `id` and the time it was saved, and deletes its file: a file is shown once. `nil`
    /// when there is none.
    func take(id: UUID) async throws(TerminalScrollbackError) -> TerminalSavedScrollback?
    /// Deletes the files of `ids`; a missing file is not an error.
    func remove(ids: Set<UUID>) async throws(TerminalScrollbackError)
    /// Deletes every file whose id is not in `ids` (files no record points to any more), once per app run: later
    /// calls do nothing.
    func removeOrphans(keeping ids: Set<UUID>) async throws(TerminalScrollbackError)
}
