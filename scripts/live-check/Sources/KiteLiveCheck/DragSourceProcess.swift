import Foundation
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
}
