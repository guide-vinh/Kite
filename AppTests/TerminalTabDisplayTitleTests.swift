@testable import Kite
import Testing

/// `TerminalTabDisplayTitle` (brief 43 A3): the pill drops a leading "<shell> — " of its own shell only.
struct TerminalTabDisplayTitleTests {
    struct Case: CustomStringConvertible, Sendable {
        let title: String
        let shell: String?
        let expected: String

        var description: String {
            "\"\(title)\" with shell \(shell ?? "nil")"
        }
    }

    static let cases: [Case] = [
        // The prefix is the tab's own shell: removed.
        Case(title: "zsh — Packages", shell: "zsh", expected: "Packages"),
        Case(title: "zsh — Kite", shell: "zsh", expected: "Kite"),
        Case(title: "bash — ~/src/meadow", shell: "bash", expected: "~/src/meadow"),
        Case(title: "zsh  —   Packages  ", shell: "zsh", expected: "Packages"),
        // Another command's title: unchanged (a running command is information).
        Case(title: "claude — Kite", shell: "zsh", expected: "claude — Kite"),
        Case(title: "npm run dev", shell: "zsh", expected: "npm run dev"),
        Case(title: "vim notes.txt — zsh", shell: "zsh", expected: "vim notes.txt — zsh"),
        // The shell's name only starts another word, or another separator follows it: unchanged.
        Case(title: "zshrc — edited", shell: "zsh", expected: "zshrc — edited"),
        Case(title: "zsh: Packages", shell: "zsh", expected: "zsh: Packages"),
        Case(title: "zsh - Packages", shell: "zsh", expected: "zsh - Packages"),
        // Nothing left after the prefix: the shell's name.
        Case(title: "zsh — ", shell: "zsh", expected: "zsh"),
        Case(title: "zsh —", shell: "zsh", expected: "zsh"),
        Case(title: "zsh", shell: "zsh", expected: "zsh"),
        // Shell names given as paths.
        Case(title: "zsh — Packages", shell: "/bin/zsh", expected: "Packages"),
        Case(title: "fish — Lantern", shell: "/usr/bin/env/fish/", expected: "Lantern"),
        Case(title: "zsh — Packages", shell: "/bin/bash", expected: "zsh — Packages"),
        // No shell known: unchanged.
        Case(title: "zsh — Packages", shell: nil, expected: "zsh — Packages"),
        Case(title: "zsh — Packages", shell: "", expected: "zsh — Packages"),
        Case(title: "zsh — Packages", shell: "/", expected: "zsh — Packages"),
        // Unicode.
        Case(title: "zsh — Thư mục dự án", shell: "zsh", expected: "Thư mục dự án"),
        Case(title: "zsh — 🪁 kite", shell: "zsh", expected: "🪁 kite"),
        Case(title: "zsh\u{301} — Packages", shell: "zsh", expected: "zsh\u{301} — Packages"),
        Case(title: "шелл — проект", shell: "/opt/шелл", expected: "проект"),
    ]

    @Test(arguments: cases)
    func displayTitle(_ sample: Case) {
        #expect(TerminalTabDisplayTitle.make(sessionTitle: sample.title, shellName: sample.shell) == sample.expected)
    }

    @Test func baseNameOfPathsAndNames() {
        #expect(TerminalTabDisplayTitle.baseName("/bin/zsh") == "zsh")
        #expect(TerminalTabDisplayTitle.baseName("zsh") == "zsh")
        #expect(TerminalTabDisplayTitle.baseName("/usr/local/bin/fish/") == "fish")
        #expect(TerminalTabDisplayTitle.baseName("") == "")
    }
}
