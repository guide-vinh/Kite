import Foundation

/// What the failure card shows (git spec §6). `output` is git's own text: shown as it is, never parsed, logged or put
/// in an error's description.
struct CommitFailure: Sendable, Equatable {
    /// The card's title; the card words it (and `message`) in its `\.locale`'s language.
    let title: CommitFailureText
    /// A sentence under the title: the identity hint, or an error's message.
    var message: CommitFailureText?
    /// Git's stdout + stderr of a failed `git commit`, whole: Copy output copies this.
    var output: String?

    init(title: CommitFailureText, message: CommitFailureText? = nil, output: String? = nil) {
        self.title = title
        self.message = message
        self.output = output
    }

    /// `output` as the card shows it: at most `Limits.hookOutputBytes`, cut between characters.
    var displayedOutput: String? {
        output.map { Self.capped($0, maxBytes: Limits.hookOutputBytes) }
    }

    /// `displayedOutput` as text on screen: the last line's newline ends a line and shows nothing, but `Text` would
    /// draw
    /// an empty line for it. Every other byte stays.
    var visibleOutput: String? {
        displayedOutput.map { $0.hasSuffix("\n") ? String($0.dropLast()) : $0 }
    }

    static func capped(_ text: String, maxBytes: Int) -> String {
        guard text.utf8.count > maxBytes else { return text }
        var end = text.utf8.index(text.utf8.startIndex, offsetBy: maxBytes)
        while end.samePosition(in: text.unicodeScalars) == nil {
            end = text.utf8.index(before: end)
        }
        return String(text[..<end])
    }
}
