import Foundation

/// Tasks waiting for a folder's newest listing to settle (applied, failed, or discarded as no longer wanted).
///
/// `FileTreeViewModel` parks a superseded listing here, so an option toggle whose own listing lost to a newer one (e.g.
/// from a watcher event) returns only once that newer listing is done. Every waiter is resumed exactly once: by
/// `resumeAll(for:)` when the folder's newest listing settles, or as soon as its task is cancelled.
@MainActor
final class FolderListingWaiters {
    private var waiters: [DirectoryKey: [UUID: CheckedContinuation<Void, Never>]] = [:]

    /// Suspends until `resumeAll(for: key)` runs or the current task is cancelled (returns at once if it already is).
    func wait(for key: DirectoryKey) async {
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume()
                } else {
                    waiters[key, default: [:]][id] = continuation
                }
            }
        } onCancel: {
            Task { @MainActor in
                self.resume(id, of: key)
            }
        }
    }

    /// Resumes every task waiting for `key`.
    func resumeAll(for key: DirectoryKey) {
        guard let waiting = waiters.removeValue(forKey: key) else { return }
        for continuation in waiting.values {
            continuation.resume()
        }
    }

    /// Resumes one cancelled waiter, unless `resumeAll(for:)` already did.
    private func resume(_ id: UUID, of key: DirectoryKey) {
        guard let continuation = waiters[key]?.removeValue(forKey: id) else { return }
        if waiters[key]?.isEmpty == true {
            waiters[key] = nil
        }
        continuation.resume()
    }
}
