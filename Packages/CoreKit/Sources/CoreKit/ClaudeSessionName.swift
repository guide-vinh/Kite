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
    /// Between a name and its parent folder's when two open projects share a folder name ("Kite@work").
    private static let ancestorSeparator = "@"

    /// The folder's name, then each parent's, nearest first, each through `base(folderName:)` (names that leave
    /// nothing, like the root's, are skipped).
    private static func ancestorNames(of url: URL) -> [String] {
        url.standardizedFileURL.pathComponents.reversed().compactMap { base(folderName: $0) }
            .filter { $0 != rootComponent }
    }

    /// `pathComponents`' first element for an absolute path.
    private static let rootComponent = "/"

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

    /// The name for the project at `project` among the open `projects` (HUB-C): its folder's `base(folderName:)`, and
    /// when another open project's folder gives the same name, `<name>@<parent folder>` ("Kite@work"), with more
    /// ancestors (`Kite@work@me`) while the parents give the same name too. Every project of such a pair gets the
    /// suffix, so the names differ whichever opened first. Paths compare standardized; `project` itself may be in
    /// `projects`. `nil` when the folder's name leaves nothing (`base(folderName:)`).
    public static func base(project: URL, among projects: [URL]) -> String? {
        guard let name = base(folderName: project.lastPathComponent) else {
            return nil
        }
        let own = ancestorNames(of: project)
        let rivals = projects.map(ancestorNames(of:)).filter { $0 != own && $0.first == name }
        guard !rivals.isEmpty else {
            return name
        }
        var depth = 1
        while depth < own.count, rivals.contains(where: { Array($0.prefix(depth)) == Array(own.prefix(depth)) }) {
            depth += 1
        }
        return own.prefix(depth).joined(separator: ancestorSeparator)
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
