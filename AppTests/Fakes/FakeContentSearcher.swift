import CoreKit
import Foundation

/// A `ContentSearching` that records its queries and answers from a script (a result or an error). While `isHeld`,
/// searches wait until `release()`; a search cancelled while waiting throws `.cancelled` like the real searchers.
actor FakeContentSearcher: ContentSearching {
    private(set) var queries: [ContentSearchQuery] = []
    private(set) var roots: [URL] = []
    private(set) var limits: [Int] = []
    private(set) var cancelledCount = 0
    private var outcome: Result<ContentSearchResult, SearchError> = .success(
        ContentSearchResult(matches: [], isTruncated: false)
    )
    private var isHeld = false
    private var waiting: [UUID: CheckedContinuation<Void, Never>] = [:]

    init() {}

    func search(
        _ query: ContentSearchQuery,
        in root: URL,
        limit: Int
    ) async throws(SearchError) -> ContentSearchResult {
        queries.append(query)
        roots.append(root)
        limits.append(limit)
        if isHeld {
            let id = UUID()
            await withTaskCancellationHandler {
                await suspend(id)
            } onCancel: {
                Task { await self.resume(id) }
            }
        }
        if Task.isCancelled {
            cancelledCount += 1
            throw .cancelled
        }
        return try outcome.get()
    }

    func setOutcome(_ outcome: Result<ContentSearchResult, SearchError>) {
        self.outcome = outcome
    }

    func hold() {
        isHeld = true
    }

    func release() {
        isHeld = false
        let pending = waiting.values
        waiting.removeAll()
        for continuation in pending {
            continuation.resume()
        }
    }

    private func suspend(_ id: UUID) async {
        await withCheckedContinuation { continuation in
            waiting[id] = continuation
        }
    }

    private func resume(_ id: UUID) {
        waiting.removeValue(forKey: id)?.resume()
    }
}
