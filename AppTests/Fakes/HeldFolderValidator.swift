import Foundation
@testable import Kite

/// `FolderValidating` that answers only after `release()`, so a project window stays in its loading branch until then.
final class HeldFolderValidator: FolderValidating {
    private let gate = AsyncStream<Void>.makeStream()

    func release() {
        gate.continuation.finish()
    }

    func validateDirectory(_ url: URL) async throws(ProjectOpenError) -> URL {
        for await _ in gate.stream {}
        return url
    }

    func isExistingDirectory(_: URL) async -> Bool {
        true
    }
}
