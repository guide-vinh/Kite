import Darwin
@testable import TerminalKit
import Testing

/// A child spawned by `PTYSpawner` for a test, plus non-blocking helpers around its master.
///
/// Nothing here blocks a thread: the master is read only after `poll` with a zero timeout says it is readable, and the
/// child is waited for with `waitpid(WNOHANG)`; every wait sleeps between checks and gives up at
/// `PTYTestTiming.processTimeout`. `finish()` closes the master, SIGKILLs only this child's own process group if it
/// is still running, and reaps it.
final class PTYTestChild {
    private static let readChunkSize = 4096

    let child: PTYChildProcess
    private var receivedBytes: [UInt8] = []
    /// The raw `waitpid` status, once this test has reaped the child.
    private(set) var rawExitStatus: Int32?

    init(_ request: PTYSpawnRequest, windowSize: PTYWindowSize = PTYTestEnvironment.windowSize) throws {
        child = try PTYSpawner().launch(request, windowSize: windowSize)
    }

    /// Spawns `request`, runs `body`, then always cleans up (`finish()`) and checks that the child was reaped —
    /// also when `body` throws.
    static func run(
        _ request: PTYSpawnRequest,
        windowSize: PTYWindowSize = PTYTestEnvironment.windowSize,
        _ body: (PTYTestChild) async throws -> Void
    ) async throws {
        try await run(PTYTestChild(request, windowSize: windowSize), body)
    }

    /// Runs `body` on an already spawned child, then always cleans up and checks that the child was reaped.
    static func run(_ testChild: PTYTestChild, _ body: (PTYTestChild) async throws -> Void) async throws {
        do {
            try await body(testChild)
        } catch {
            // The body's error is the one to report; cleanup still runs and its own result is secondary here.
            _ = try? await testChild.finish()
            throw error
        }
        let reaped = try await testChild.finish()
        #expect(reaped, "child \(testChild.pid) was not reaped")
    }

    var pid: pid_t {
        child.pid
    }

    var master: Int32 {
        child.master.descriptor
    }

    /// Everything read from the master so far, decoded as UTF-8.
    var output: String {
        String(decoding: receivedBytes, as: UTF8.self)
    }

    /// The terminal's foreground process group as seen from the master.
    var foregroundGroup: pid_t {
        tcgetpgrp(master)
    }

    /// Writes all of `bytes` to the master (as typed input).
    func write(_ bytes: [UInt8]) {
        var offset = 0
        while offset < bytes.count {
            let written = bytes[offset...].withUnsafeBytes { Darwin.write(master, $0.baseAddress, $0.count) }
            if written < 0, errno == EINTR {
                continue
            }
            guard written > 0 else {
                return
            }
            offset += written
        }
    }

    func type(_ text: String) {
        write(Array(text.utf8))
    }

    /// Polls (reading output each time) until `condition` holds or the deadline passes.
    func waitUntil(_ condition: () -> Bool) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + PTYTestTiming.processTimeout
        while true {
            drainOutput()
            if condition() {
                return true
            }
            if clock.now >= deadline {
                return false
            }
            try await Task.sleep(for: PTYTestTiming.pollInterval)
        }
    }

    /// Waits until `text` appears in the output after the first `offset` characters.
    func waitForOutput(_ text: String, after offset: Int = 0) async throws -> Bool {
        try await waitUntil { output.dropFirst(offset).contains(text) }
    }

    /// Waits for the `count`-th interactive prompt.
    func waitForPrompt(number count: Int) async throws -> Bool {
        try await waitUntil { output.components(separatedBy: PTYTestEnvironment.prompt).count > count }
    }

    /// Waits for the child to exit and reaps it; returns the raw `waitpid` status, `nil` on timeout.
    func waitForExit() async throws -> Int32? {
        _ = try await waitUntil { reapIfExited() }
        return rawExitStatus
    }

    /// Closes the master, SIGKILLs the child's own group if it was not reaped yet, and reaps it.
    /// Returns `true` when the child is reaped.
    func finish() async throws -> Bool {
        drainOutput()
        child.master.close()
        if rawExitStatus == nil, !reapIfExited() {
            killpg(pid, SIGKILL)
        }
        return try await waitForExit() != nil
    }

    private func reapIfExited() -> Bool {
        guard rawExitStatus == nil else {
            return true
        }
        var status: Int32 = 0
        let result = waitpid(pid, &status, WNOHANG)
        guard result == pid else {
            return false
        }
        rawExitStatus = status
        return true
    }

    /// Reads whatever the master has right now, without blocking.
    private func drainOutput() {
        guard !child.master.isClosed else {
            return
        }
        var chunk = [UInt8](repeating: 0, count: Self.readChunkSize)
        var descriptor = pollfd(fd: master, events: Int16(POLLIN), revents: 0)
        while poll(&descriptor, 1, 0) > 0, descriptor.revents & Int16(POLLIN) != 0 {
            let count = chunk.withUnsafeMutableBytes { read(master, $0.baseAddress, $0.count) }
            guard count > 0 else {
                return
            }
            receivedBytes.append(contentsOf: chunk.prefix(count))
        }
    }
}
