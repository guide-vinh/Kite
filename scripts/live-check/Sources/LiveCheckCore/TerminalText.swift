import Foundation

/// Text decisions of the terminal, window and project checks (pure, tested).
public enum TerminalText {
    /// The project window shows `project`: its title is the folder name, or "<file> — <folder>" while a file is open
    /// (`editor.window.title`).
    public static func title(_ title: String?, shows project: String) -> Bool {
        guard let title else { return false }
        return title == project || title.hasSuffix(" — \(project)")
    }

    /// The standard About panel shows "Version <short version> (<build>)" for the given app.
    public static func aboutShowsVersion(_ texts: [String], version: String, build: String) -> Bool {
        let expected = "Version \(version) (\(build))"
        return texts.contains { $0.contains(expected) }
    }

    /// Lines of a file the terminal's `cat` wrote that are not exactly `expected` (a carriage return at a line end is
    /// dropped). `count` lines are expected; a missing line is reported as "(missing line n)".
    public static func wrongLines(in text: String, expected: String, count: Int) -> [String] {
        var lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if lines.last == "" {
            lines.removeLast() // The final line break ends the last line; it starts no new one.
        }
        let filled = Array(lines.prefix(count))
        var wrong = filled.filter { $0 != expected }
        if filled.count < count {
            wrong += (filled.count + 1 ... count).map { "(missing line \($0))" }
        }
        let extra = lines.dropFirst(count).filter { !$0.isEmpty }
        return wrong + extra.map { "(extra line) \($0)" }
    }

    /// The terminal pill's combined Accessibility text has the bell mark (`terminal.tab.bell`).
    public static func pillHasBell(_ texts: [String?]) -> Bool {
        texts.contains { $0?.contains(TerminalLabels.pillBell) == true }
    }

    /// The AI-session notice names the missing command and says it was not found.
    public static func noticeNames(_ command: String, in texts: [String]) -> Bool {
        texts.contains { $0.contains(command) && $0.contains(TerminalLabels.notFoundPart) }
    }

    /// The visible terminal text shows the command `command` was typed at a prompt (the shell echoed it).
    public static func showsTyped(_ command: String, in terminalText: String) -> Bool {
        terminalText.contains(command)
    }

    /// The index of `item` right after `previous` in a menu's titles (`nil` when either is missing).
    public static func follows(_ item: String, _ previous: String, in titles: [String]) -> Bool {
        guard let first = titles.firstIndex(of: previous), first + 1 < titles.count else { return false }
        return titles[first + 1] == item
    }
}
