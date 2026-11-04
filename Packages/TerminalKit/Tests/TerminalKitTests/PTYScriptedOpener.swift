import os
@testable import TerminalKit

/// An open function that fails with the scripted error numbers first, then opens a real master.
final class PTYScriptedOpener: Sendable {
    private let state: OSAllocatedUnfairLock<(failures: [Int32], calls: Int)>

    init(failures: [Int32]) {
        state = OSAllocatedUnfairLock(initialState: (failures, 0))
    }

    var callCount: Int {
        state.withLock { $0.calls }
    }

    var open: PTYMasterDevice.Opener {
        { [self] flags, error in
            let failure = state.withLock { state -> Int32? in
                state.calls += 1
                return state.failures.isEmpty ? nil : state.failures.removeFirst()
            }
            if let failure {
                error.pointee = failure
                return -1
            }
            return PTYMasterDevice.systemOpener(flags, error)
        }
    }
}
