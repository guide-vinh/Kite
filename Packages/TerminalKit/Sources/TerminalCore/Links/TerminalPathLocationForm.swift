import Foundation

/// How a `TerminalPathLocation` was printed (brief 49 P3; step 50 X4b, FR-TERM-55).
public enum TerminalPathLocationForm: Sendable, Equatable {
    /// `path:line` or `path:line:col`, as compilers, linters and test runners print it (step 49, FR-TERM-26).
    case lineSuffix
    /// An agent's tool line, `Verb(path)` or `Verb(path:line[:col])`, such as Claude Code's `Update(App/Foo.swift)`:
    /// only the path inside the parentheses (and its numbers) is the location.
    case agentTool
    /// A relative or absolute path printed without a line: it has a `/` and its last component has an extension
    /// (`a/b.swift`, `./x.ts`). It opens at line 1.
    case bare

    /// True for the step 50 forms: such a location opens only when it resolves to an existing file **inside the
    /// project** (never revealed in Finder), and its ⌘-hover underline waits for that check. Plain text matches them
    /// far more often than it names a file, so a candidate that leads nowhere is never shown as a link.
    public var requiresProjectFile: Bool {
        self != .lineSuffix
    }
}
