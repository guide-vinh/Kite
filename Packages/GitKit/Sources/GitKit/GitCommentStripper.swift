import Foundation

/// Removes what `git commit` itself would remove from a prepared message before it is committed with `-F`, which keeps
/// comment lines: every line starting with the comment prefix (exactly at the line start, as git decides), then the
/// trailing blank lines. `# Conflicts:` and its file list are such lines. Pure.
struct GitCommentStripper: Sendable, Equatable {
    static let defaultCommentPrefix = "#"
    /// `core.commentChar=auto`: git picks a character while it edits a message; prepared messages use the default.
    static let automaticCommentChar = "auto"
    private static let configKeySeparator = UInt8(ascii: "\n")
    private static let configRecordSeparator = UInt8(ascii: "\0")

    let commentPrefix: String

    func strip(_ text: String) -> String {
        var lines = text.components(separatedBy: "\n").filter { !$0.hasPrefix(commentPrefix) }
        while lines.last?.allSatisfy(\.isWhitespace) == true {
            lines.removeLast()
        }
        return lines.joined(separator: "\n")
    }

    /// The prefix from `git config -z --get-regexp` records (`key\nvalue\0`): the last value, as for any git setting.
    static func commentPrefix(configOutput: Data) -> String {
        let records = configOutput.split(separator: configRecordSeparator)
        guard let record = records.last, let split = record.firstIndex(of: configKeySeparator) else {
            return defaultCommentPrefix
        }
        let value = String(decoding: record[record.index(after: split)...], as: UTF8.self)
        return value.isEmpty || value == automaticCommentChar ? defaultCommentPrefix : value
    }
}
