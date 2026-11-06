/// The commit an amend would replace (`GitCommitting.lastCommit(in:)`).
public struct GitCommitSummary: Sendable, Equatable {
    /// Full object name.
    public var oid: String
    /// Abbreviated object name, as git abbreviates it in this repository.
    public var shortOID: String
    /// The first paragraph of the message on one line (git's `%s`).
    public var subject: String
    /// The whole message, without trailing newlines.
    public var message: String

    public init(oid: String, shortOID: String, subject: String, message: String) {
        self.oid = oid
        self.shortOID = shortOID
        self.subject = subject
        self.message = message
    }
}
