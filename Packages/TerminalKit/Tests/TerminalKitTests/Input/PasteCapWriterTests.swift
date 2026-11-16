import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Step 50 A13, FR-TERM-71: the PTY writer takes a paste at the cap (`TerminalLimits.maxPasteBytes`) whole, twice,
/// while the program reads nothing (`sleep`), so the cap never cuts a paste in the writer.
struct PasteCapWriterTests {
    static let lineLength = 64

    @Test func thePTYWriterTakesAPasteAtTheCapWholeTwice() async throws {
        #expect(2 * TerminalLimits.maxPasteBytes <= PTYLimits.maxPendingInput)
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        try await recorder.run(request) { terminal in
            let line = [UInt8](repeating: UInt8(ascii: "a"), count: Self.lineLength - 1) + [UInt8(ascii: "\n")]
            let paste = Array((0 ..< TerminalLimits.maxPasteBytes).lazy.map { line[$0 % line.count] })
            try terminal.write(paste)
            try terminal.write(paste)
            #expect(terminal.writer.pendingByteCount > TerminalLimits.maxPasteBytes)
            #expect(terminal.writer.pendingByteCount <= PTYLimits.maxPendingInput)
        }
    }
}
