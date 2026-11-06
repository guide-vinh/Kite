import CoreKit
import Foundation

/// Parses `git log -1 -z --format=<format>`: four NUL-separated fields, the record ended by `-z`'s NUL. Pure.
enum GitLastCommitParser {
    /// Object name, abbreviated name, subject, raw message.
    static let format = "%H%x00%h%x00%s%x00%B"
    private static let fieldCount = 4
    private static let separator = UInt8(ascii: "\0")

    static func parse(_ output: Data) throws(GitError) -> GitCommitSummary {
        let fields = output.split(separator: separator, omittingEmptySubsequences: false)
        // The trailing NUL makes one more, empty, field.
        guard fields.count == fieldCount + 1, fields[fieldCount].isEmpty, !fields[0].isEmpty, !fields[1].isEmpty else {
            throw .parseFailed(detail: "log record")
        }
        let text = fields.map { String(decoding: $0, as: UTF8.self) }
        return GitCommitSummary(oid: text[0], shortOID: text[1], subject: text[2], message: trimmed(text[3]))
    }

    private static func trimmed(_ message: String) -> String {
        var message = message
        while message.last?.isNewline == true {
            message.removeLast()
        }
        return message
    }
}
