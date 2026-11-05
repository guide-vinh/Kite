import Dispatch
import os
@testable import TerminalKit

/// A launcher seam that holds the PTY spawn (on its background queue) until `open()`, so a test can act while
/// `start()`'s spawn is still running. Then it spawns with the default launcher.
final class KiteSpawnGate: Sendable {
    private let semaphore = DispatchSemaphore(value: 0)
    private let entered = OSAllocatedUnfairLock(initialState: false)

    /// The spawn reached the gate and waits.
    var isWaiting: Bool {
        entered.withLock { $0 }
    }

    var launcher: PseudoTerminal.Launcher {
        { [self] request, windowSize, master throws(PTYError) in
            entered.withLock { $0 = true }
            semaphore.wait()
            return try PseudoTerminal.defaultLauncher(request, windowSize, master)
        }
    }

    /// Lets the held spawn continue.
    func open() {
        semaphore.signal()
    }
}
