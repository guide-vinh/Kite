import Foundation

/// The shell text Kite gives Claude Code as the session's status line command. The shell Claude Code runs it with
/// replaces itself by the recorder, which replaces itself by the same shell running the user's command: one process all
/// along, so output, exit status and a cancel reach the user's command as without Kite. Without a recorder at its path
/// (Kite moved, deleted), the same text runs the user's command itself.
enum StatusLineCommandText {
    private static let quote = "'"
    private static let escapedQuote = "'\\''"

    /// - Parameter userCommand: the user's command at launch; `nil` when none is configured.
    static func text(recorder: URL, records: URL, userCommand: String?) -> String {
        let path = quoted(recorder.path(percentEncoded: false))
        let folder = quoted(records.path(percentEncoded: false))
        let command = userCommand ?? ""
        let encoding = "\"${\(StatusLineHandover.textEncodingVariable)-}\""
        return "if [ -x \(path) ]; then exec \(path) \(folder) \"$0\" \(encoding) \(quoted(command)); fi\n\(command)"
    }

    /// One word for a POSIX shell: single quotes, each `'` as `'\''`. (Claude Code runs the text with `sh`, never
    /// fish.)
    static func quoted(_ word: String) -> String {
        quote + word.replacingOccurrences(of: quote, with: escapedQuote) + quote
    }
}
