import Foundation

/// The URLs an `isFile` check was asked about (the check runs synchronously on the test's thread).
final class CheckedURLs: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [URL] = []

    var urls: [URL] {
        lock.withLock { stored }
    }

    func append(_ url: URL) {
        lock.withLock { stored.append(url) }
    }
}
