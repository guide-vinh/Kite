import Foundation
@testable import Kite

/// `FolderPicking` that returns a preset result; `nil` simulates the user cancelling. `queued` results, when set, are
/// returned first, one per pick.
@MainActor
final class FakeFolderPicker: FolderPicking {
    var result: URL?
    var queued: [URL?] = []
    private(set) var pickCount = 0

    init(result: URL? = nil) {
        self.result = result
    }

    func pickFolder() async -> URL? {
        pickCount += 1
        return queued.isEmpty ? result : queued.removeFirst()
    }
}
