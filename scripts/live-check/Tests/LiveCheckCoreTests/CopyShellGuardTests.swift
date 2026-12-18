import Foundation
import LiveCheckCore
import Testing

/// AUDIT3 run 7: every launch of the copy uses the fixture shell, and the harness refuses to launch unless that
/// shell resolves `claude` and `codex` to the stubs.
struct CopyShellGuardTests {
    private let layout = AgentStubLayout(root: URL(filePath: "/agent/stubs"))
    private var fixture: UpdateRelaunchFixture {
        UpdateRelaunchFixture(layout: layout)
    }

    private func record(_ path: String) -> String {
        "\(AgentStubCommand.whichPrefix)\(path)\(AgentStubCommand.whichSuffix)"
    }

    @Test func everyLaunchGetsTheFixtureShell() {
        #expect(CopyShellGuard.launchEnvironment(extra: [:], fixture: fixture) == ["SHELL": "/agent/stubs/shell/zsh"])
        #expect(
            CopyShellGuard.launchEnvironment(extra: ["LANG": "vi_VN.UTF-8"], fixture: fixture)
                == ["SHELL": "/agent/stubs/shell/zsh", "LANG": "vi_VN.UTF-8"],
            "a check's own variables are kept"
        )
        #expect(
            CopyShellGuard.launchEnvironment(extra: fixture.launchEnvironment, fixture: fixture)
                == fixture.launchEnvironment,
            "the update-relaunch checks pass the same shell"
        )
    }

    @Test func aLaunchCannotChooseAnotherShell() {
        #expect(CopyShellGuard.launchEnvironment(extra: ["SHELL": "/bin/zsh"], fixture: fixture) == nil)
        #expect(CopyShellGuard.launchEnvironment(extra: ["ZDOTDIR": "/Users/person"], fixture: fixture) == nil)
        #expect(CopyShellGuard.launchEnvironment(extra: ["KITE_USER_ZDOTDIR": "/tmp/x"], fixture: fixture) == nil)
    }

    @Test func theFixtureShellPutsOnlyTheStubsFirst() {
        for name in [".zshenv", ".zshrc"] {
            let text = fixture.zshFileText(name)
            #expect(text.contains("export PATH='/agent/stubs/bin:/usr/bin:/bin:/usr/sbin:/sbin'"))
            #expect(!text.contains("$HOME"), "none of the person's startup files")
            #expect(!text.contains("source"))
        }
        #expect(CopyShellGuard.probeInvocations.allSatisfy { $0.last == AgentStubCommand.whichLine })
        #expect(CopyShellGuard.probeInvocations.contains { $0.contains("-i") }, "an interactive shell, as in a tab")
    }

    @Test func onlyTheStubsPass() {
        let stubs = record("/agent/stubs/bin/claude") + record("/agent/stubs/bin/codex")
        #expect(CopyShellGuard.problems(output: stubs + "\n", layout: layout).isEmpty)
    }

    /// Run 7's case: the person's PATH found the real tool first.
    @Test(arguments: [
        ("/opt/homebrew/bin/claude", "/agent/stubs/bin/codex", "claude resolves to /opt/homebrew/bin/claude"),
        (
            "/agent/stubs/bin/claude",
            "/Users/person/.local/bin/codex",
            "codex resolves to /Users/person/.local/bin/codex"
        ),
        ("claude", "/agent/stubs/bin/codex", "claude resolves to claude"), // A function or an alias.
        ("", "/agent/stubs/bin/codex", "claude resolves to nothing"),
        ("/agent/stubs/bin/claude-real", "/agent/stubs/bin/codex", "claude resolves to /agent/stubs/bin/claude-real"),
    ])
    func anythingElseIsRefused(claude: String, codex: String, expected: String) {
        let problems = CopyShellGuard.problems(output: record(claude) + record(codex), layout: layout)
        #expect(problems.count == 1)
        #expect(problems.first?.hasPrefix(expected) == true, "\(problems)")
    }

    @Test func aMissingAnswerIsRefused() {
        #expect(!CopyShellGuard.problems(output: record("/agent/stubs/bin/claude"), layout: layout).isEmpty)
        #expect(!CopyShellGuard.problems(output: "zsh: command not found: printf", layout: layout).isEmpty)
    }
}
