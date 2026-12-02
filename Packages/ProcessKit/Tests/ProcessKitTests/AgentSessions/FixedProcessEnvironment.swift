import CoreKit
import Foundation
import os
@testable import ProcessKit

/// A process environment reader that answers one fixed folder and counts its reads.
final class FixedProcessEnvironment: ProcessEnvironmentReading {
    let folder: URL?
    private let count = OSAllocatedUnfairLock(initialState: 0)

    init(folder: URL?) {
        self.folder = folder
    }

    var reads: Int {
        count.withLock { $0 }
    }

    func claudeConfigFolder(of _: AgentProcessIdentity) -> URL? {
        count.withLock { $0 += 1 }
        return folder
    }
}
