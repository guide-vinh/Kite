import Foundation
@testable import Kite

/// `FolderPicking` that returns a preset result; `nil` simulates the user cancelling.
@MainActor
final class FakeFolderPicker: FolderPicking {
    var result: URL?
    private(set) var pickCount = 0

    init(result: URL? = nil) {
        self.result = result
    }

    func pickFolder() async -> URL? {
        pickCount += 1
        return result
    }
}
