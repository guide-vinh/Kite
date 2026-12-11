import Foundation

/// CMNAME: whether a terminal's text shows the line Kite typed to start a named Claude Code session. Since the status
/// line recorder (2026-12-07) that line is `claude --settings '<file>' --name <name>` (`ClaudeLaunchLine.adding`), or
/// `claude --name <name>` when Kite adds no settings file; the settings path makes it wrap, and the terminal's text
/// carries a newline at every wrapped row. So the rows are joined before matching, a space may sit at a row's end
/// (and be trimmed there), and the name must end the word: `cm-2` does not match `cm-20`.
public enum ClaudeLaunchReading {
    /// `true` when `text` shows Kite's launch line for the session `name` (a plain name, one `ShellWord` types
    /// without quotes).
    public static func showsLaunch(of name: String, in text: String) -> Bool {
        let joined = text.replacingOccurrences(of: "\n", with: "")
        let escaped = NSRegularExpression.escapedPattern(for: name)
        let pattern = #"(?<![\w./-])claude ?(?:--settings ?'[^']*' ?)?--name ?"# + escaped + #"(?![\w.-])"#
        return joined.range(of: pattern, options: .regularExpression) != nil
    }
}
