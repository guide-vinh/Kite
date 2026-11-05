import CoreKit
import Darwin
import Foundation
import os
@testable import TerminalKit
import Testing

/// `PseudoTerminal.start`: the spawn runs off the main thread (round-A report issue 3), and a failed spawn is mapped
/// to a localized `TerminalError` and leaves no descriptor open.
struct PseudoTerminalStartTests {
    @MainActor
    @Test func startRunsSpawnOffTheMainThread() async throws {
        #expect(pthread_main_np() != 0)
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let spawnThreads = OSAllocatedUnfairLock<[Bool]>(initialState: [])
        let launcher: PseudoTerminal.Launcher = { request, windowSize, master throws(PTYError) in
            let onMain = pthread_main_np() != 0
            spawnThreads.withLock { $0.append(onMain) }
            return try PseudoTerminal.defaultLauncher(request, windowSize, master)
        }
        let recorder = PseudoTerminalRecorder()
        let request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        let terminal = try await recorder.start(request, launcher: launcher)
        terminal.terminate()
        #expect(spawnThreads.withLock { $0 } == [false])
        let exited = try await recorder.waitForExit()
        #expect(exited)
    }

    @Test func spawnFailureIsMappedAndLeaksNothing() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let missing = environment.directory.appending(path: "missing-\(UUID().uuidString)")
        let missingExecutable = environment.request(missing, arguments: ["missing"])
        try await expectStartFailure(missingExecutable, throws: .startFailed(shell: missing))

        var missingDirectory = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        missingDirectory.workingDirectory = missing
        try await expectStartFailure(missingDirectory, throws: .workingDirectoryMissing(missing))
    }

    /// Starts `request` with a launcher that watches the master; expects `error`, no `onExit`, and the master closed.
    private func expectStartFailure(_ request: PTYSpawnRequest, throws error: TerminalError) async throws {
        let watch = try PTYDescriptorWatch()
        let launcher: PseudoTerminal.Launcher = { request, windowSize, master throws(PTYError) in
            // A failed watch registration surfaces below as "no descriptor was watched".
            try? watch.watch(master.descriptor)
            return try PseudoTerminal.defaultLauncher(request, windowSize, master)
        }
        let recorder = PseudoTerminalRecorder()
        await #expect(throws: error) {
            _ = try await recorder.start(request, launcher: launcher)
        }
        #expect(watch.watchedCount == 1)
        #expect(watch.openDescriptors().isEmpty)
        try await Task.sleep(for: PTYTestTiming.settleInterval)
        #expect(recorder.exits.isEmpty)
    }
}
