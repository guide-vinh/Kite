import Foundation
@testable import Kite

/// `CoordinatorFolderRejecting` with a preset answer; records the folders turned down.
@MainActor
final class FakeCoordinatorFolderRejecter: CoordinatorFolderRejecting {
    var choosesAnother = false
    private(set) var rejected: [URL] = []

    func chooseAnotherFolder(instead folder: URL) async -> Bool {
        rejected.append(folder)
        return choosesAnother
    }
}
