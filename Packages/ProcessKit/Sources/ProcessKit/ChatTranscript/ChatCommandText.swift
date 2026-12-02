import CoreKit

/// Claude Code's text for a local slash command and its output (`<command-name>/model</command-name>`,
/// `<local-command-stdout>…</local-command-stdout>`), turned into a system note. Pure.
enum ChatCommandText {
    /// The start of the user line Claude Code writes when the user interrupts it.
    static let interruptionPrefix = "[Request interrupted by user"

    /// Nil when `text` is not one of these.
    static func note(from text: String) -> (kind: ChatSystemNoteKind, text: String)? {
        if let name = tag("command-name", in: text) {
            let arguments = tag("command-args", in: text) ?? ""
            return (.localCommand, arguments.isEmpty ? name : name + " " + arguments)
        }
        if let output = tag("local-command-stdout", in: text) ?? tag("local-command-stderr", in: text) {
            return (.commandOutput, output)
        }
        if text.hasPrefix(interruptionPrefix) {
            return (.interruption, text)
        }
        return nil
    }

    /// The trimmed text between `<name>` and `</name>`.
    static func tag(_ name: String, in text: String) -> String? {
        guard let open = text.range(of: "<\(name)>"),
              let close = text.range(of: "</\(name)>", range: open.upperBound ..< text.endIndex)
        else {
            return nil
        }
        return text[open.upperBound ..< close.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
