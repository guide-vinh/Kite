import Foundation

/// A pid record that matched the process start, the config folder it was found in and, when looked up, its
/// transcript file (CHATVIEW). Internal: the facts reader needs the record's status fields too.
struct ClaudeLocatedRecord: Sendable, Equatable {
    let configFolder: URL
    let record: ClaudePidRecord
    /// `nil` when the transcript was not looked up or is not there.
    let transcript: URL?
}
