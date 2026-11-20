import Foundation
@testable import Kite

/// `FilePicking` that returns preset files; empty simulates the user cancelling.
@MainActor
final class FakeFilePicker: FilePicking {
    var result: [URL]
    private(set) var pickCount = 0

    init(result: [URL] = []) {
        self.result = result
    }

    func pickFiles() async -> [URL] {
        pickCount += 1
        return result
    }
}
