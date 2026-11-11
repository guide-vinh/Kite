import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// The shell's current folder through libproc (step 43 B4: terminal tabs restore in their folder): the test process's
/// own folder, a missing process, and a real shell that changes folder after it started (no OSC 7 involved).
struct ShellWorkingDirectoryTests {
    @Test func ownProcessFolderIsRead() async throws {
        let read = try #require(await LibprocForegroundProcessInspector().workingDirectory(shellPID: getpid()))
        let expected = URL(filePath: FileManager.default.currentDirectoryPath).resolvingSymlinksInPath()
        #expect(read.resolvingSymlinksInPath().standardizedFileURL.path == expected.standardizedFileURL.path)
        #expect(read.hasDirectoryPath)
    }

    @Test(arguments: [pid_t.max, 0, -1])
    func missingProcessHasNoFolder(pid: pid_t) async {
        #expect(await LibprocForegroundProcessInspector().workingDirectory(shellPID: pid) == nil)
    }

    @Test func runningShellReportsTheFolderItMovedTo() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let target = environment.directory.appending(path: "moved here", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
        let recorder = PseudoTerminalRecorder()
        let inspector = LibprocForegroundProcessInspector()
        let terminal = try await recorder.start(environment.interactiveShell())
        defer { terminal.terminate() }
        let prompted = try await recorder.waitForOutput(PTYTestEnvironment.prompt)
        try #require(prompted, "output: \(recorder.output)")
        let start = try #require(await terminal.shellWorkingDirectory(using: inspector))
        #expect(Self.samePath(start, environment.directory))

        try terminal.write(Array("cd 'moved here'\(PTYTestBytes.returnKey)".utf8))
        let moved = try await waitForFolder(target, of: terminal, inspector: inspector)
        #expect(moved)

        try terminal.write(Array(("exit" + PTYTestBytes.returnKey).utf8))
        let exited = try await recorder.waitForExit()
        #expect(exited)
        #expect(await terminal.shellWorkingDirectory(using: inspector) == nil)
    }

    private static func samePath(_ lhs: URL, _ rhs: URL) -> Bool {
        lhs.resolvingSymlinksInPath().standardizedFileURL.path == rhs.resolvingSymlinksInPath().standardizedFileURL.path
    }

    /// Polls the shell's folder until it is `expected` or the process timeout passes.
    private func waitForFolder(
        _ expected: URL,
        of terminal: PseudoTerminal,
        inspector: LibprocForegroundProcessInspector
    ) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + PTYTestTiming.processTimeout
        while clock.now < deadline {
            if let folder = await terminal.shellWorkingDirectory(using: inspector), Self.samePath(folder, expected) {
                return true
            }
            try await Task.sleep(for: PTYTestTiming.pollInterval)
        }
        return false
    }
}
