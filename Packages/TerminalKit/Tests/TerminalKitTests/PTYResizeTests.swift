import Darwin
@testable import TerminalKit
import Testing

/// TE-PTY-06: the size set before the spawn is the child's first size; a later size change reaches the running
/// shell and its foreground group gets SIGWINCH.
struct PTYResizeTests {
    private static let resized = PTYWindowSize(rows: 40, columns: 120)

    @Test func sizeSetBeforeSpawnIsSeenByChild() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        try await PTYTestChild.run(environment.shellCommand("stty size")) { child in
            let status = try await child.waitForExit()
            #expect(WaitStatus.decode(status) == .exited(0))
            let sawSize = try await child.waitForOutput("24 80")
            #expect(sawSize, "output: \(child.output)")
        }
    }

    @Test func resizeReachesShellWithSIGWINCH() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        try await PTYTestChild.run(environment.interactiveShell()) { shell in
            let prompted = try await shell.waitForPrompt(number: 1)
            try #require(prompted, "output: \(shell.output)")
            shell.type("trap 'echo WINCH_$((6*7))' WINCH" + PTYTestBytes.returnKey)
            let trapSet = try await shell.waitForPrompt(number: 2)
            try #require(trapSet, "output: \(shell.output)")
            let offset = shell.output.count

            try Self.resized.apply(to: shell.master)
            shell.type("stty size" + PTYTestBytes.returnKey)

            let sawSize = try await shell.waitForOutput("40 120", after: offset)
            #expect(sawSize, "output: \(shell.output)")
            let sawSignal = try await shell.waitForOutput("WINCH_42", after: offset)
            #expect(sawSignal, "output: \(shell.output)")
        }
    }
}
