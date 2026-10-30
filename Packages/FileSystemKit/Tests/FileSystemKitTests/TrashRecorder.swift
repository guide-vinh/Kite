import Foundation
import os

/// A fake Trash call: records every item it is asked to trash and touches nothing on disk.
final class TrashRecorder: Sendable {
    struct Failure: Error {}

    private let items = OSAllocatedUnfairLock<[URL]>(initialState: [])
    private let error: NSError?

    /// - Parameter error: thrown by every call when set (after recording the item).
    init(error: NSError? = nil) {
        self.error = error
    }

    var trashedItems: [URL] {
        items.withLock { $0 }
    }

    @Sendable
    func trash(_ item: URL) throws -> URL? {
        items.withLock { $0.append(item) }
        if let error {
            throw error
        }
        return nil
    }
}
