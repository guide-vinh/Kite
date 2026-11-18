import Foundation

/// The line a new AI session types at the shell's first prompt, validated from the Settings value.
///
/// The Settings value is the only input here: nothing is built from a branch name or project content (brief 40
/// "Safety"). Kite's own Claude Code line adds the project folder's name and folder paths, each through `ShellWord`
/// (`ClaudeLaunchLine`, step 52). It reaches the shell as the user's own command, so it may hold arguments and shell syntax; only
/// a control character is refused, because it could end the typed line early.
public struct AISessionCommand: Sendable, Equatable {
    /// The one place the default command is defined.
    public static let defaultCommand = "claude"

    /// The separator a shell splits words on; a tab cannot occur here (it is a control character).
    private static let wordSeparator: Character = " "
    /// Characters that make a first word mean something else to the shell than the name it spells: operators, quotes,
    /// expansions, globs, comments, job and history references, and `=` (a variable assignment).
    private static let shellSyntaxScalars = Set("|&;<>()$`\\\"'*?[]{}~#=%!^".unicodeScalars)

    /// The line to type, without the final Return. Never empty.
    public let line: String

    /// - Parameter settingsValue: the raw Settings value. Surrounding spaces are removed; an empty value means
    ///   `defaultCommand`. Control characters are checked first, so a stray line break at the end is refused too.
    /// - Throws: `.containsControlCharacter`.
    public init(settingsValue: String) throws(AISessionCommandError) {
        guard !settingsValue.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) else {
            throw .containsControlCharacter
        }
        let trimmed = settingsValue.trimmingCharacters(in: .whitespaces)
        line = trimmed.isEmpty ? Self.defaultCommand : trimmed
    }

    /// The first word, when the availability check can look it up by name: a bare name, or a path when it holds a `/`.
    /// `nil` means skip the check and type the line: the word holds shell syntax (for example `FOO=1`, `~/bin/tool`,
    /// `$TOOL` or a quoted name), so only the shell knows what it will run.
    public var toolNameToCheck: String? {
        guard let word = line.split(separator: Self.wordSeparator, maxSplits: 1).first.map(String.init) else {
            return nil
        }
        return word.unicodeScalars.contains(where: Self.shellSyntaxScalars.contains) ? nil : word
    }
}
