import Foundation

/// The commands run in each project's terminals, kept across launches (FR-TERM-20). One history per project (its
/// canonical folder URL), shared by all its tabs. Implementations never log command text.
public protocol CommandHistoryStore: Sendable {
    /// The project's entries, newest first. Throws `CommandHistoryError.unreadable` when the saved history cannot be
    /// read; it is then left as it is until `clear(project:)`.
    func entries(project: URL) async throws -> [CommandHistoryEntry]
    /// Remembers a finished command. Text that starts with a space, is empty or blank, or is too long is not kept;
    /// nothing is recorded into a history that cannot be read.
    func record(_ command: ShellCommand, project: URL) async
    /// Forgets the entry with exactly this text.
    func remove(command: String, project: URL) async throws
    /// Forgets every entry of the project, an unreadable saved history included.
    func clear(project: URL) async throws
    /// Writes what is not saved yet (at app quit and project close).
    func flush() async
}
