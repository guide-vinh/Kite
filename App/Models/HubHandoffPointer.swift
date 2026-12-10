import CoreKit
import Foundation

/// The line Send to Coordinator… (G9) types into the coordinator's Claude Code prompt, without Return: one sentence
/// naming the handoff file, its path as one `ShellWord` (quoted when it holds a space, a quote or a non-ASCII letter),
/// so the path reads as one piece and cannot end the line. EN and VI from the Terminal table. Pure
/// (`HubHandoffPointerTests`).
enum HubHandoffPointer {
    /// "Read the handoff file '<path>' and take over that task.", or `nil` when the path cannot be typed (a control
    /// character or a backslash, `ShellWord.quoted`).
    static func line(file: URL, bundle: Bundle = .main, locale: Locale = .current) -> String? {
        guard let word = ShellWord.quoted(file.path(percentEncoded: false)) else {
            return nil
        }
        return String(
            localized: "terminal.handoff.pointer",
            defaultValue: "Read the handoff file \(word) and take over that task.",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    /// Whether files in `hub` can be named in the line (the hub's path decides; the file's own name is plain ASCII).
    static func canName(filesIn hub: URL) -> Bool {
        ShellWord.quoted(hub.path(percentEncoded: false)) != nil
    }
}
