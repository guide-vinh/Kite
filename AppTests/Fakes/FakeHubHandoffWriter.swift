import Foundation
@testable import Kite

/// `HubHandoffWriting` in memory (G9): records the writes, refuses a file it already has, and can be scripted to fail.
final class FakeHubHandoffWriter: HubHandoffWriting, @unchecked Sendable {
    private let lock = NSLock()
    private var files: [URL: String] = [:]
    private var failure: HubHandoffError?

    /// What was written, by file.
    var written: [URL: String] {
        lock.withLock { files }
    }

    /// The next writes fail with `error` (`nil`: they succeed).
    func failWrites(with error: HubHandoffError?) {
        lock.withLock { failure = error }
    }

    /// A file that exists already (written by someone else).
    func place(_ text: String, at file: URL) {
        lock.withLock { files[file] = text }
    }

    func freeFile(in hub: URL, created: Date, project: String) async throws(HubHandoffError) -> URL {
        let taken = written
        for attempt in 1 ... Limits.hubHandoffNameAttempts {
            let name = HubHandoffFileName.name(created: created, project: project, attempt: attempt)
            let file = HubHandoffFileName.folder(in: hub).appending(path: name, directoryHint: .notDirectory)
            if taken[file] == nil {
                return file
            }
        }
        throw .noFreeName(folder: HubHandoffFileName.folder(in: hub).path(percentEncoded: false))
    }

    func write(_ text: String, to file: URL) async throws(HubHandoffError) {
        let result: HubHandoffError? = lock.withLock {
            if let failure {
                return failure
            }
            guard files[file] == nil else {
                return .fileExists(path: file.path(percentEncoded: false))
            }
            files[file] = text
            return nil
        }
        if let result {
            throw result
        }
    }
}
