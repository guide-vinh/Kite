import Foundation

/// The terminal pill's title rule as step 43 states it (A3: "zsh — Packages" shows "Packages"; a title that does not
/// start with "<shell> — " shows unchanged), and the harmless shell commands that set a title by OSC 2. Pure.
public enum T43TitleRule {
    /// The separator a shell puts between its name and its folder.
    public static let separator = " \u{2014} "

    /// "<shell> — <folder>".
    public static func shellTitle(shell: String, folder: String) -> String {
        shell + separator + folder
    }

    /// What the pill should show for `sessionTitle`: without a leading "<shell> — ", otherwise unchanged.
    public static func expectedDisplay(sessionTitle: String, shell: String) -> String {
        let prefix = shell + separator
        guard !shell.isEmpty, sessionTitle.hasPrefix(prefix) else { return sessionTitle }
        let rest = sessionTitle.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
        return rest.isEmpty ? shell : rest
    }

    /// `printf '\033]2;<title>\007'` with every non-ASCII byte as an octal escape, so only ASCII is typed.
    public static func oscCommand(title: String) -> String {
        "printf '\\033]2;\(printfEscaped(title))\\007'"
    }

    /// `title` for a single-quoted printf format: ASCII letters, digits and safe marks as they are, every other byte
    /// (UTF-8) as `\ooo`.
    public static func printfEscaped(_ title: String) -> String {
        title.utf8.map { byte in
            let scalar = Unicode.Scalar(byte)
            let safe = byte < 0x80 && (scalar.properties.isAlphabetic || (0x30 ... 0x39).contains(byte)
                || " -_.".unicodeScalars.contains(scalar))
            return safe ? String(Character(scalar)) : "\\" + octal(byte)
        }.joined()
    }

    private static func octal(_ byte: UInt8) -> String {
        let digits = String(byte, radix: 8)
        return String(repeating: "0", count: max(0, 3 - digits.count)) + digits
    }

    /// The account's login shell's name ("zsh"), from the path the user database or `$SHELL` names.
    public static func shellName(path: String?) -> String {
        URL(fileURLWithPath: path ?? "").lastPathComponent
    }
}
