import Foundation

/// The name Kite gives a Claude Code session it starts (`claude --name <name>`, step 52), so a coordinator session can
/// find each project's session by name. Pure (`ClaudeSessionNameTests`).
public enum ClaudeSessionName {
    /// Between a name and its number when the name is taken ("Kite-2").
    private static let suffixSeparator = "-"
    /// The first number a taken name gets.
    private static let firstSuffix = 2
    /// Leading characters dropped, so the name never reads as an option.
    private static let optionPrefix: Character = "-"

    /// The name from a project folder's name (`lastPathComponent`): control characters dropped, surrounding
    /// whitespace trimmed, leading `-` dropped (with any whitespace between them). `nil` when nothing is left: the
    /// session starts without a name.
    public static func base(folderName: String) -> String? {
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: folderName.unicodeScalars.filter { $0.properties.generalCategory != .control })
        // Whitespace between leading dashes goes too ("- -x"), so what is left never starts with a dash.
        let name = String(String(scalars).drop { $0 == optionPrefix || $0.isWhitespace })
            .trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
    }

    /// `base` when no live session of the project has it (`taken`), else `base-N` with the lowest free `N` from 2.
    public static func distinct(_ base: String, taken: Set<String>) -> String {
        guard taken.contains(base) else {
            return base
        }
        var suffix = firstSuffix
        while taken.contains(base + suffixSeparator + String(suffix)) {
            suffix += 1
        }
        return base + suffixSeparator + String(suffix)
    }
}
