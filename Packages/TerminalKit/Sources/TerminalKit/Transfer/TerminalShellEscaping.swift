import Foundation

/// The text a drop or a paste of files types at the cursor (brief 50-peer-3 W2, A8): each path escaped for a POSIX
/// shell, several joined by one space, then one trailing space, so the next word or a Return can follow at once.
/// Pure; the paths are never logged. Public for the Chat composer, which types image paths the same way (CHATIMAGE).
///
/// Escaping, as Terminal and iTerm2 type a dropped file:
/// - ASCII letters, digits and `/ . _ - + , : @ %` stay as they are; every other ASCII character (space, quotes,
///   `$`, backslash, `~`, `*`, `!`, `(`, `&`, `;`, `=`, …) gets a backslash in front. A leading `-` is left as is.
/// - Characters past ASCII (Vietnamese, emoji, other scripts) stay as they are, in the form the URL gives them (a
///   file URL from Finder or a pasteboard is decomposed, NFD): the bytes find the file on any file system.
/// - A path with a control character (a newline, a tab) cannot take a backslash there (a backslash before a newline
///   joins lines), so the whole path goes in single quotes instead, each `'` written as `'\''`.
public enum TerminalShellEscaping {
    /// What follows each path and separates two paths.
    public static let separator = " "

    /// The ASCII marks that need no backslash (letters and digits need none either).
    private static let plainMarks: Set<Unicode.Scalar> = ["/", ".", "_", "-", "+", ",", ":", "@", "%"]
    private static let backslash: Character = "\\"
    private static let singleQuote: Character = "'"
    /// A single quote inside single quotes: end the quotes, an escaped quote, open them again.
    private static let quotedSingleQuote = "'\\''"
    /// The last scalar of the C0 controls, DEL, and the C1 range.
    private static let lastC0Control: UInt32 = 0x1F
    private static let deleteAndC1Controls: ClosedRange<UInt32> = 0x7F ... 0x9F

    /// The paths typed for `urls` (file URLs; others are skipped), or `nil` when none is a file URL.
    static func text(forFileURLs urls: [URL]) -> String? {
        let paths = urls.filter(\.isFileURL).map { $0.path(percentEncoded: false) }
        return text(forPaths: paths)
    }

    /// Each of `paths` escaped, joined by one space, with one trailing space; `nil` for no paths.
    static func text(forPaths paths: [String]) -> String? {
        guard !paths.isEmpty else {
            return nil
        }
        return paths.map(escaped(path:)).joined(separator: separator) + separator
    }

    /// `path` as one shell word.
    public static func escaped(path: String) -> String {
        if path.unicodeScalars.contains(where: isControl) {
            return singleQuoted(path)
        }
        var result = ""
        for character in path {
            if needsBackslash(character) {
                result.append(backslash)
            }
            result.append(character)
        }
        return result
    }

    private static func singleQuoted(_ path: String) -> String {
        String(singleQuote) + path.replacingOccurrences(of: String(singleQuote), with: quotedSingleQuote)
            + String(singleQuote)
    }

    /// An ASCII character other than a letter, a digit or a plain mark.
    private static func needsBackslash(_ character: Character) -> Bool {
        guard character.isASCII, let scalar = character.unicodeScalars.first else {
            return false
        }
        let isLetterOrDigit = ("a" ... "z").contains(scalar) || ("A" ... "Z").contains(scalar)
            || ("0" ... "9").contains(scalar)
        return !isLetterOrDigit && !plainMarks.contains(scalar)
    }

    private static func isControl(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value <= lastC0Control || deleteAndC1Controls.contains(scalar.value)
    }
}
