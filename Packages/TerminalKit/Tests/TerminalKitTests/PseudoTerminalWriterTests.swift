import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// TE-PTY-09: writes never block, pending input is capped and refused whole beyond the cap, order is preserved.
struct PseudoTerminalWriterTests {
    /// A paste the child never reads: half the cap, so it is accepted.
    private static let largePasteSize = 512 * 1024
    /// Twice the cap: always refused.
    private static let oversizedPasteSize = 2 * PTYLimits.maxPendingInput
    /// Pastes are lines of this length (with the newline), so the line discipline queues them as complete lines.
    private static let lineLength = 64
    /// Writes per phase of the order test, of growing size (up to about 20 KiB). Each phase totals about 0.4 MiB,
    /// below the cap, so nothing can be refused however slowly `cat` drains the PTY.
    private static let orderedWriteCount = 40
    private static let orderedWriteGrowth = 512

    @Test(.tags(.timingBudget), .runsTimingBudget) func writeQueuesWithoutBlockingWhenChildDoesNotRead() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        try await recorder.run(request) { terminal in
            let paste = Self.lines(byteCount: Self.largePasteSize)
            let elapsed = try ContinuousClock().measure { try terminal.write(paste) }
            #expect(elapsed < PTYTestTiming.nonBlockingCallBound)
            #expect(terminal.writer.pendingByteCount > 0)
            #expect(terminal.writer.pendingByteCount <= Self.largePasteSize)
        }
    }

    @Test func writeBeyondCapIsRefusedWholeWithVisibleError() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        try await recorder.run(request) { terminal in
            #expect(throws: TerminalError.pendingInputLimitReached) {
                try terminal.write(Self.lines(byteCount: Self.oversizedPasteSize))
            }
            #expect(terminal.writer.pendingByteCount == 0)
            try terminal.write(Array("small\n".utf8))

            // Fill the queue close to the cap, then offer one byte more than the room left: refused whole.
            try terminal.write(Self.lines(byteCount: PTYLimits.maxPendingInput - Self.lineLength))
            let pending = terminal.writer.pendingByteCount
            try #require(pending > 0)
            let room = PTYLimits.maxPendingInput - pending
            #expect(throws: TerminalError.pendingInputLimitReached) {
                try terminal.write(Self.lines(byteCount: room + 1))
            }
            #expect(terminal.writer.pendingByteCount == pending)
            try terminal.write(Self.lines(byteCount: room))
            #expect(terminal.writer.pendingByteCount == PTYLimits.maxPendingInput)
        }
    }

    /// Phase 1 runs while the child does not read yet (it waits for a `go` file), so the PTY fills and the later
    /// writes are queued (checked). Phase 2 runs after the queue drained, so it starts with direct writes again.
    @Test func writesArriveInOrder() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let outputFile = environment.directory.appending(path: "received")
        let goFile = environment.directory.appending(path: "go")
        let script = "stty raw -echo && echo READY_$((6*7)) && while [ ! -e go ]; do sleep 0.01; done; "
            + "exec cat > received"
        try await recorder.run(environment.shellCommand(script)) { terminal in
            let ready = try await recorder.waitForOutput("READY_42")
            try #require(ready, "output: \(recorder.output)")
            let firstPhase = (0 ..< Self.orderedWriteCount).map(Self.orderedChunk)
            let secondPhase = (Self.orderedWriteCount ..< 2 * Self.orderedWriteCount).map(Self.orderedChunk)
            for chunk in firstPhase {
                try terminal.write(chunk)
            }
            #expect(terminal.writer.pendingByteCount > 0, "nothing was queued; the test did not exercise the FIFO")
            try Data().write(to: goFile)
            let drained = try await recorder.waitUntil { terminal.writer.pendingByteCount == 0 }
            #expect(drained)
            for chunk in secondPhase {
                try terminal.write(chunk)
            }
            let expected = Array((firstPhase + secondPhase).joined())
            let complete = try await recorder.waitUntil { Self.size(of: outputFile) >= expected.count }
            #expect(complete)
            let received = try [UInt8](Data(contentsOf: outputFile))
            #expect(received == expected)
        }
    }

    /// `byteCount` bytes of printable lines, each ending in a newline (the last one may be shorter).
    private static func lines(byteCount: Int) -> [UInt8] {
        let line = [UInt8](repeating: UInt8(ascii: "a"), count: lineLength - 1) + [UInt8(ascii: "\n")]
        return Array((0 ..< byteCount).lazy.map { line[$0 % line.count] })
    }

    /// Chunk `index`: a header naming the index, then `(index % orderedWriteCount) * orderedWriteGrowth`
    /// printable bytes.
    private static func orderedChunk(_ index: Int) -> [UInt8] {
        let header = Array("<\(index)>".utf8)
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz".utf8)
        let bodyLength = (index % orderedWriteCount) * orderedWriteGrowth
        let body = (0 ..< bodyLength).map { alphabet[($0 + index) % alphabet.count] }
        return header + body
    }

    private static func size(of file: URL) -> Int {
        let attributes = try? FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false))
        // A missing file (cat has not created it yet) counts as empty.
        return (attributes?[.size] as? NSNumber)?.intValue ?? 0
    }
}
