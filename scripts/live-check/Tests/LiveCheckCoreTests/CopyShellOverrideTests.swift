import LiveCheckCore
import Testing

struct CopyShellOverrideTests {
    private let zsh = "/bin/zsh"

    @Test func noVariableLeavesTheEnvironment() {
        #expect(CopyShellOverride.apply(to: [:], harnessEnvironment: [:], isExecutable: { _ in true }).isEmpty)
    }

    @Test func variableSetsShell() {
        let result = CopyShellOverride.apply(
            to: ["A": "1"], harnessEnvironment: [CopyShellOverride.variable: zsh], isExecutable: { _ in true }
        )
        #expect(result == ["A": "1", "SHELL": zsh])
    }

    @Test func launchShellWins() {
        let result = CopyShellOverride.apply(
            to: ["SHELL": "/wrapper"], harnessEnvironment: [CopyShellOverride.variable: zsh],
            isExecutable: { _ in true }
        )
        #expect(result == ["SHELL": "/wrapper"])
    }

    @Test func relativeOrMissingShellIsIgnored() {
        let relative = CopyShellOverride.apply(
            to: [:], harnessEnvironment: [CopyShellOverride.variable: "zsh"], isExecutable: { _ in true }
        )
        let missing = CopyShellOverride.apply(
            to: [:], harnessEnvironment: [CopyShellOverride.variable: zsh], isExecutable: { _ in false }
        )
        #expect(relative.isEmpty && missing.isEmpty)
    }
}
