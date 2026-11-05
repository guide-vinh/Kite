import CoreKit
import Darwin
import Dispatch
import Foundation
@testable import TerminalKit
import Testing

/// TE-PTY-07 / TE-PTY-08: output arrives on the reader thread (not main), and a blocked consumer stalls the child.
struct PseudoTerminalReaderTests {
    /// The child writes `streamBlockCount` blocks of `streamBlockSize` bytes: 8 MiB, far more than the PTY buffers.
    private static let streamBlockSize = 64 * 1024
    private static let streamBlockCount = 128
    private static var streamByteCount: Int {
        streamBlockSize * streamBlockCount
    }

    @Test func readerDeliversOutputOffTheMainThread() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        try await recorder.run(environment.shellCommand("echo MARKER_$((6*7)); sleep 100")) { _ in
            let arrived = try await recorder.waitForOutput("MARKER_42")
            #expect(arrived, "output: \(recorder.output)")
            #expect(!recorder.outputOnMainThread)
        }
    }

    @Test func readerAppliesBackpressure() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let gate = PTYDeliveryGate()
        let recorder = PseudoTerminalRecorder(beforeOutput: gate.pass)
        defer { gate.open() }
        let request = try environment.request(
            environment.executable("dd"),
            arguments: ["dd", "if=/dev/zero", "bs=\(Self.streamBlockSize)", "count=\(Self.streamBlockCount)"]
        )
        try await recorder.run(request) { terminal in
            let blocked = try await recorder.waitUntil { gate.isHoldingDelivery }
            try #require(blocked)
            let deliveredWhileBlocked = recorder.outputByteCount
            try await Task.sleep(for: PTYTestTiming.settleInterval)
            // The reader waits in `onOutput`, so the PTY fills and `dd` blocks in `write`: nothing more is delivered
            // and the child is still running.
            #expect(recorder.outputByteCount == deliveredWhileBlocked)
            #expect(recorder.exits.isEmpty)
            #expect(terminal.isRunning)

            gate.open()
            let exited = try await recorder.waitForExit()
            #expect(exited)
            #expect(recorder.exits == [.exited(0)])
            #expect(recorder.outputByteCount >= Self.streamByteCount)
        }
    }
}
