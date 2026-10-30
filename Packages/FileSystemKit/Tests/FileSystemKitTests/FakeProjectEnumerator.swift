import CoreKit
import Foundation

/// Returns scripted entries (or an error) and records each call's directory and options.
actor FakeProjectEnumerator: ProjectFileEnumerating {
    struct Call: Equatable {
        let directory: URL
        let options: FileIndexOptions
    }

    private let outcome: Result<[IndexedEntry], SearchError>
    private(set) var calls: [Call] = []

    init(_ outcome: Result<[IndexedEntry], SearchError>) {
        self.outcome = outcome
    }

    func entries(
        under directory: URL,
        root _: URL,
        options: FileIndexOptions
    ) async throws(SearchError) -> [IndexedEntry] {
        calls.append(Call(directory: directory, options: options))
        return try outcome.get()
    }
}
