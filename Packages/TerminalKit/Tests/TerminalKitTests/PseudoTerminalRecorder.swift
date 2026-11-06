import CoreKit
import Darwin
import Foundation
import os
@testable import TerminalKit
import Testing

/// Records what a `PseudoTerminal` delivers: output bytes (and whether any arrived on the main thread) and every
/// `onExit` call. Thread-safe; the callbacks run on the reader thread and on background queues.
final class PseudoTerminalRecorder: Sendable {
    private struct State {
        var output: [UInt8] = []
        var outputOnMainThread = false
        var exits: [TerminalExitStatus] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    /// Fired after every recorded chunk and exit, for the event-based waits (`awaitOutput`, `awaitExit`).
    private let changed = EventSignal()
    /// Optional hook run on the reader thread before a chunk is recorded (e.g. to block delivery).
    private let beforeOutput: (@Sendable () -> Void)?

    init(beforeOutput: (@Sendable () -> Void)? = nil) {
        self.beforeOutput = beforeOutput
    }

    var onOutput: @Sendable (UnsafeRawBufferPointer) -> Void {
        { [self] bytes in
            beforeOutput?()
            let onMain = pthread_main_np() != 0
            let copy = Array(bytes)
            state.withLock { state in
                state.output.append(contentsOf: copy)
                state.outputOnMainThread = state.outputOnMainThread || onMain
            }
            changed.fire()
        }
    }

    var onExit: @Sendable (TerminalExitStatus) -> Void {
        { [self] status in
            state.withLock { $0.exits.append(status) }
            changed.fire()
        }
    }

    var outputByteCount: Int {
        state.withLock { $0.output.count }
    }

    var output: String {
        String(decoding: state.withLock { $0.output }, as: UTF8.self)
    }

    var outputOnMainThread: Bool {
        state.withLock { $0.outputOnMainThread }
    }

    var exits: [TerminalExitStatus] {
        state.withLock { $0.exits }
    }

    /// Starts `request` with this recorder's callbacks.
    func start(
        _ request: PTYSpawnRequest,
        reaper: ChildProcessReaper = ChildProcessReaper(gracePeriod: TerminalKitTiming.terminationGracePeriod),
        windowSize: PTYWindowSize = PTYTestEnvironment.windowSize,
        launcher: @escaping PseudoTerminal.Launcher = PseudoTerminal.defaultLauncher
    ) async throws -> PseudoTerminal {
        try await PseudoTerminal.start(
            request,
            windowSize: windowSize,
            reaper: reaper,
            logger: PTYTestTiming.logger,
            onOutput: onOutput,
            onExit: onExit,
            launcher: launcher
        )
    }

    /// Polls until `condition` holds or `PTYTestTiming.processTimeout` passes.
    func waitUntil(_ condition: () -> Bool) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + PTYTestTiming.processTimeout
        while !condition() {
            if clock.now >= deadline {
                return false
            }
            try await Task.sleep(for: PTYTestTiming.pollInterval)
        }
        return true
    }

    func waitForOutput(_ text: String, after offset: Int = 0) async throws -> Bool {
        try await waitUntil { output.dropFirst(offset).contains(text) }
    }

    func waitForExit() async throws -> Bool {
        try await waitUntil { !exits.isEmpty }
    }

    /// Waits, woken by each output chunk, until `text` appears after the first `offset` characters; no deadline
    /// (`false` only when the task is cancelled, e.g. by the suite's hang guard).
    func awaitOutput(_ text: String, after offset: Int = 0) async -> Bool {
        await changed.wait { output.dropFirst(offset).contains(text) }
    }

    /// Waits, woken by `onExit`, until the session has reported an exit; no deadline.
    func awaitExit() async -> Bool {
        await changed.wait { !exits.isEmpty }
    }

    /// `run` without wall-clock waits: after `body` the terminal is terminated and the cleanup waits for `onExit`,
    /// which the session calls only after it reaped the child, so the child is checked to be gone right after.
    func runAwaitingExit(_ request: PTYSpawnRequest, _ body: (PseudoTerminal) async throws -> Void) async throws {
        let terminal = try await start(request)
        let pid = terminal.pid
        do {
            try await body(terminal)
        } catch {
            terminal.terminate()
            _ = await awaitExit() // The body's error is the one to report; the cleanup result is secondary here.
            throw error
        }
        terminal.terminate()
        #expect(await awaitExit(), "no exit reported for child \(pid)")
        #expect(Self.isReaped(pid), "child \(pid) was not reaped")
    }

    /// Runs `body` with a started terminal, then always terminates it and waits until its child is gone (reaped).
    func run(
        _ request: PTYSpawnRequest,
        reaper: ChildProcessReaper = ChildProcessReaper(gracePeriod: TerminalKitTiming.terminationGracePeriod),
        _ body: (PseudoTerminal) async throws -> Void
    ) async throws {
        let terminal = try await start(request, reaper: reaper)
        let pid = terminal.pid
        do {
            try await body(terminal)
        } catch {
            terminal.terminate()
            // The body's error is the one to report; the cleanup wait is best effort here.
            _ = try? await waitUntil { Self.isReaped(pid) }
            throw error
        }
        terminal.terminate()
        let reaped = try await waitUntil { Self.isReaped(pid) }
        #expect(reaped, "child \(pid) was not reaped")
    }

    /// The child no longer exists, not even as a zombie: `waitid` reports it is not our child any more. `WNOWAIT`
    /// so this check never reaps the child itself (that is the session's job, exactly once).
    static func isReaped(_ pid: pid_t) -> Bool {
        var info = siginfo_t()
        return waitid(P_PID, id_t(pid), &info, WEXITED | WNOHANG | WNOWAIT) == -1 && errno == ECHILD
    }
}
