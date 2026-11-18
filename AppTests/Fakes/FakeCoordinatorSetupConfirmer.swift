import Foundation
@testable import Kite

/// `CoordinatorSetupConfirming` with a preset answer; records the questions.
@MainActor
final class FakeCoordinatorSetupConfirmer: CoordinatorSetupConfirming {
    var answer = true
    private(set) var asked: [URL] = []

    func confirmSetup(in hub: URL) async -> Bool {
        asked.append(hub)
        return answer
    }
}
