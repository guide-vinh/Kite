import Foundation
@testable import Kite

/// `CoordinatorHubFolderInspecting` with preset states per folder; any other folder is `fallback`.
struct FakeCoordinatorHubFolderInspector: CoordinatorHubFolderInspecting {
    var states: [URL: CoordinatorHubFolderState] = [:]
    var fallback: CoordinatorHubFolderState = .hub

    func state(of folder: URL) async -> CoordinatorHubFolderState {
        states[folder] ?? fallback
    }
}
