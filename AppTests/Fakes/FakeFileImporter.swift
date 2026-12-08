import CoreKit
import Foundation

/// `FileImporting` that records its calls and touches no disk. A name in `taken` is refused, replaced or kept beside
/// ("a 2.txt"); a source in `failures` throws. Every copy is told to `onCopy`, which can add it to a fake lister.
actor FakeFileImporter: FileImporting {
    struct Call: Equatable {
        let name: String
        let folder: URL
        let policy: FileImportPolicy
    }

    private(set) var calls: [Call] = []
    private var taken: Set<String> = []
    private var failures: [String: FileSystemError] = [:]
    private var onCopy: (@Sendable (URL) async -> Void)?

    func setTaken(_ names: Set<String>) {
        taken = names
    }

    func setFailure(_ error: FileSystemError, for name: String) {
        failures[name] = error
    }

    func setOnCopy(_ onCopy: @escaping @Sendable (URL) async -> Void) {
        self.onCopy = onCopy
    }

    func copy(
        _ source: URL,
        into folder: URL,
        root _: URL,
        policy: FileImportPolicy
    ) async throws(FileSystemError) -> URL {
        let name = source.lastPathComponent
        calls.append(Call(name: name, folder: folder, policy: policy))
        if let failure = failures[name] {
            throw failure
        }
        let isTaken = taken.contains(name)
        if isTaken, policy == .refuse {
            throw .nameTaken(folder.appending(path: name))
        }
        let copyName = isTaken && policy == .keepBoth ? "\(name) 2" : name
        let copy = folder.appending(path: copyName, directoryHint: .notDirectory)
        await onCopy?(copy)
        return copy
    }
}
