import CoreKit
import Foundation
import Testing

struct ShellEnvironmentTests {
    @Test func keepsValues() {
        let shell = FileManager.default.temporaryDirectory.appendingPathComponent("fake-shell")
        let environment = ShellEnvironment(shell: shell, variables: ["A": "1"], source: .loginShell)
        #expect(environment.shell == shell)
        #expect(environment.variables == ["A": "1"])
        #expect(environment.source == .loginShell)
    }

    @Test func fallbackReasonsAreDistinguished() {
        let missing = ShellEnvironmentSource.fallback(.markerMissing)
        #expect(missing != .fallback(.unparsableOutput))
        #expect(missing != .loginShell)
        #expect(
            ShellEnvironmentSource.fallback(.unsuccessfulExit(.exited(1)))
                != .fallback(.unsuccessfulExit(.signaled(1)))
        )
    }
}
