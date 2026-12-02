import Foundation

/// One word of a shell line that Kite types for the user (step 52): a session name or a folder for
/// `claude --name … --add-dir …`. Pure (`ShellWordTests`).
///
/// A word of only safe ASCII characters is typed as is; anything else is wrapped in single quotes, each `'` written as
/// `'\''`. That reads the same in zsh, bash and fish, and nothing inside single quotes expands (`$`, backticks, `!`,
/// globs, `~`). A word holding a backslash is refused: fish reads `\'` and `\\` as escapes even inside single quotes,
/// so a folder name could end the quotes early there (review 52 #1).
public enum ShellWord {
    /// The characters a word may hold to be typed unquoted (ASCII letters, digits and `._/@%+=:,-`).
    private static let safeScalars = Set(
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._/@%+=:,-".unicodeScalars
    )
    /// Safe characters that still expand at the start of a word: zsh's `=cmd` (EQUALS: the command's path) and fish 2's
    /// `%name` (process expansion). A word starting with one is quoted. (`~` is not in `safeScalars` at all.)
    private static let unsafeLeadingScalars: Set<Unicode.Scalar> = ["=", "%"]
    private static let quote = "'"
    /// A single quote inside a single-quoted word: end the quotes, an escaped quote, open them again.
    private static let escapedQuote = "'\\''"

    /// A backslash: an escape inside fish's single quotes.
    private static let backslash: Character = "\\"

    /// `word` ready to type, or `nil` when it is empty, holds a control character (it could end the typed line
    /// early) or a backslash (see above).
    public static func quoted(_ word: String) -> String? {
        guard !word.isEmpty, !containsControlCharacter(word), !word.contains(backslash) else {
            return nil
        }
        if word.unicodeScalars.allSatisfy(safeScalars.contains),
           let first = word.unicodeScalars.first, !unsafeLeadingScalars.contains(first)
        {
            return word
        }
        return quote + word.replacingOccurrences(of: quote, with: escapedQuote) + quote
    }

    /// Whether `text` holds a control character (general category Cc), which `AISessionCommand` refuses.
    public static func containsControlCharacter(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.properties.generalCategory == .control }
    }
}
