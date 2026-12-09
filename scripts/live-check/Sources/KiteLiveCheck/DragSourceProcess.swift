import Foundation
import LiveCheckCore
import os

/// A running `kite-drag-source` and what it printed so far.
final class DragSourceProcess: Sendable {
    let process: Process
    private let text = OSAllocatedUnfairLock(initialState: "")

    var output: String {
        text.withLock { $0 }
    }

    init(executable: URL, arguments: [String]) throws {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = pipe
        self.process = process
        pipe.fileHandleForReading.readabilityHandler = { [text] handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            text.withLock { $0 += String(decoding: data, as: UTF8.self) }
        }
        try process.run()
    }

    /// Ends the helper after a drag, not right away: macOS 27.0.1 ends a drag twice when the app on its other side goes
    /// away at the drop, and the app under test dies of a corrupted heap (ADR
    /// 2026-12-09-the-drag-helper-outlives-its-drag).
    func finish() async throws {
        defer { process.terminate() }
        try await Waiter.pause(Timing.dragHelperLinger)
    }
}
